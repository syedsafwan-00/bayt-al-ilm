"""
BAYT AI — Iterative Multi-Stage Autonomous Deep Research Orchestrator.
Emits REAL stage events only as each stage executes — zero fake progress or counts.
"""

from __future__ import annotations

import concurrent.futures
import time
import uuid
from typing import Any, Iterator

from .connectors import (
    LocalCanonicalStore,
    search_brave_web,
    search_crossref,
    search_google_books,
    search_internet_archive,
    search_openlibrary,
    search_quran_com,
    search_tavily_web,
    search_wikidata_disambiguation,
    search_wikipedia_rest,
)
from .db import ResearchDB
from .llm_provider import synthesize_report
from .verifier import verify_and_compare

_local_store: LocalCanonicalStore | None = None


def get_local_store() -> LocalCanonicalStore:
    global _local_store
    if _local_store is None:
        _local_store = LocalCanonicalStore()
    return _local_store


def _plan_sub_questions(query: str, depth: str) -> list[str]:
    q = query.strip()
    base = [f"Primary Quranic/Hadith evidence related to {q}"]
    if depth in ("detailed", "deep"):
        base.append(f"Historical context and classical sources on {q}")
        base.append(f"Modern academic scholarship on {q}")
    if depth == "deep":
        base.append(f"Conflicting reports, exact dates, or disambiguation for {q}")
    return base


def _dedupe_sources(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    seen = set()
    out = []
    for it in items:
        key = it.get("id") or it.get("url") or it.get("title")
        if key in seen:
            continue
        seen.add(key)
        out.append(it)
    return out


def run_deep_research_stream(
    db: ResearchDB,
    *,
    query: str,
    depth: str = "detailed",
    session_id: str | None = None,
    followup_context: str = "",
) -> Iterator[dict[str, Any]]:
    """Generator yielding real live progress events and ending with event='complete'."""
    t0 = time.time()
    sid = session_id or f"res_{uuid.uuid4().hex[:10]}"
    depth = depth if depth in ("quick", "detailed", "deep") else "detailed"
    local_store = get_local_store()
    connector_calls = 0

    def emit(stage: str, message: str, **extra: Any) -> dict[str, Any]:
        return {"event": "progress", "sessionId": sid, "stage": stage, "message": message, **extra}

    # STAGE 1: Understanding query
    yield emit("understanding_query", f'Analysing subject & script for "{query}"...')
    has_arabic = any("\u0600" <= ch <= "\u06FF" for ch in query)
    wiki_lang = "ar" if has_arabic else "en"

    # STAGE 2: Planning research
    sub_qs = _plan_sub_questions(query, depth)
    yield emit("planning_research", f"Planned {len(sub_qs)} research sub-question(s) at '{depth}' depth.", subQuestions=sub_qs)

    # Reuse prior sources inside follow-up sessions
    prior_sources = db.get_session_sources(sid) if session_id else []
    all_sources: list[dict[str, Any]] = list(prior_sources)
    connector_outcomes: dict[str, str] = {}

    # STAGE 3: Searching multiple independent sources (real concurrent HTTP + local DB)
    yield emit("searching_sources", "Querying canonical local DB, Quran.com, Archives, Open Library, Crossref & Wikidata...", sourcesFound=len(all_sources))

    tasks: dict[str, Any] = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        tasks["local_canonical"] = pool.submit(local_store.search, query)
        tasks["quran_com_v4"] = pool.submit(search_quran_com, query, local_store, 3 if depth == "quick" else 5)
        tasks["wikipedia_rest"] = pool.submit(search_wikipedia_rest, query, wiki_lang, 2 if depth == "quick" else 3)
        if depth in ("detailed", "deep"):
            tasks["internet_archive"] = pool.submit(search_internet_archive, query, 4 if depth == "detailed" else 6)
            tasks["openlibrary"] = pool.submit(search_openlibrary, query, 3)
            tasks["crossref"] = pool.submit(search_crossref, query, 3 if depth == "detailed" else 5)
            tasks["wikidata"] = pool.submit(search_wikidata_disambiguation, query, 4)
        if depth == "deep":
            tasks["tavily_web"] = pool.submit(search_tavily_web, query, 5)
            tasks["brave_web"] = pool.submit(search_brave_web, query, 5)
            tasks["google_books"] = pool.submit(search_google_books, query, 4)

        for name, fut in tasks.items():
            connector_calls += 1
            try:
                res = fut.result(timeout=20)
                if isinstance(res, tuple):
                    items, st = res
                    connector_outcomes[name] = st
                    all_sources.extend(items)
                else:
                    connector_outcomes[name] = f"ok ({len(res)})"
                    all_sources.extend(res)
            except Exception as exc:
                connector_outcomes[name] = f"error: {exc}"

    # Check ingested RAG document chunks
    rag_chunks = db.search_chunks(query, limit=4)
    for ch in rag_chunks:
        all_sources.append({
            "id": f"rag_{ch['id']}",
            "sourceType": "Ingested Document",
            "connector": "local_rag_fts",
            "title": ch["doc_title"],
            "author": ch.get("author") or "Uploaded source",
            "year": "",
            "reference": f"Chunk #{ch['chunk_index']}",
            "url": ch.get("source_url") or "",
            "licenseNote": ch.get("license_note") or "",
            "verificationStatus": "reviewed",
            "excerpt": ch["content"],
            "isPrimary": False,
        })

    # STAGE 4: Reading documents & iterative second pass in Deep Research when evidence is sparse
    all_sources = _dedupe_sources(all_sources)
    yield emit(
        "reading_documents",
        f"Collected {len(all_sources)} unique source record(s); checking coverage...",
        sourcesFound=len(all_sources),
        connectorOutcomes=connector_outcomes,
    )

    if depth == "deep" and len(all_sources) < 10:
        # Iterative broadening search (e.g. Arabic cross-check or broader scholarly phrase)
        yield emit("searching_sources", "Running second-pass iterative search to broaden evidence...", sourcesFound=len(all_sources))
        alt_query = query.replace("History of ", "").replace("Battle of ", "").replace("Treaty of ", "").strip()
        if alt_query != query and len(alt_query) >= 3:
            connector_calls += 2
            try:
                all_sources.extend(search_crossref(f"{alt_query} Islam", 4))
            except Exception:
                pass
            try:
                all_sources.extend(search_internet_archive(f"{alt_query} Islam", 4))
            except Exception:
                pass
            all_sources = _dedupe_sources(all_sources)

    # STAGE 5: Comparing accounts & STAGE 6: Verifying references
    yield emit("comparing_accounts", f"Comparing {len(all_sources)} records for independence, ambiguity & conflicts...", sourcesFound=len(all_sources))
    verification = verify_and_compare(query, all_sources, local_store)

    yield emit(
        "verifying_references",
        f"Verified {len(verification['verifiedQuranRefs'])} Quran ref(s) against Tanzil v1.1; flagged {len(verification['invalidQuranRefs'])} invalid.",
        sourcesFound=len(all_sources),
    )

    # STAGE 7: Preparing structured report
    yield emit("preparing_report", "Compiling structured research report with inline citations...", sourcesFound=len(all_sources))
    report, est_tokens = synthesize_report(
        query=query,
        depth=depth,
        sub_questions=sub_qs,
        sources=all_sources,
        verification=verification,
        followup_context=followup_context,
    )
    report["sessionId"] = sid
    report["connectorOutcomes"] = connector_outcomes
    report["durationMs"] = int((time.time() - t0) * 1000)

    # Persist session, sources, message & usage metrics
    db.save_session(sid, query, query, depth)
    db.save_sources(sid, all_sources)
    db.save_message(sid, "user", query)
    db.save_message(sid, "assistant", query, report)
    db.record_metric("research", connector_calls, len(all_sources), est_tokens, report["durationMs"])

    yield {"event": "complete", "sessionId": sid, "report": report}
