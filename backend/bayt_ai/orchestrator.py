"""
BAYT AI — Verified Islamic Knowledge Research Orchestrator (RAG).
- Classifies query: religious | biographical | historical | comparative.
- Prioritises Qur'an -> Hadith -> Classical Tafsir -> Classical Scholarship -> Islamic History -> Academic Research.
- Excludes Wikipedia & Biblical sources from Islamic answers (only comparative mode permits explicit comparison).
- Fetches live Tafsir Ibn Kathir for verified matched ayahs.
"""

from __future__ import annotations

import concurrent.futures
import time
import uuid
from typing import Any, Iterator

from .connectors import (
    LocalCanonicalStore,
    classify_query,
    fetch_live_tafsir,
    is_blocked_for_islamic_mode,
    search_brave_web,
    search_crossref,
    search_google_books,
    search_internet_archive,
    search_openlibrary,
    search_quran_com,
    search_tavily_web,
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


def _plan_sub_questions(query: str, depth: str, query_type: str) -> list[str]:
    q = query.strip()
    if query_type == "comparative":
        return [
            f"Primary Islamic textual position (Qur'an & authentic Hadith) on {q}",
            f"Recognised classical Tafsir & scholarly views on {q}",
            f"Clearly separated comparative religious texts & academic context on {q}",
        ]
    base = [
        f"Primary Qur'anic verses & authentic Hadith references regarding {q}",
        f"Recognised classical Tafsir (Ibn Kathir, al-Tabari, al-Qurtubi) on {q}",
    ]
    if depth in ("detailed", "deep"):
        base.append(f"Classical Islamic scholarship, biographies & historical chronicles on {q}")
    if depth == "deep":
        base.append(f"Distinguish established Islamic facts from Isra'iliyyat, weak narrations, or disputed reports on {q}")
    return base


def _dedupe_and_sort_sources(items: list[dict[str, Any]], query_type: str) -> list[dict[str, Any]]:
    seen_ids = set()
    seen_refs = set()
    out = []
    for it in items:
        if is_blocked_for_islamic_mode(it.get("title", ""), it.get("url", ""), it.get("excerpt", ""), query_type):
            continue
        key = it.get("id") or it.get("url") or it.get("title")
        ref_norm = (it.get("reference") or "").strip().lower()
        if key in seen_ids or (ref_norm and ref_norm.startswith(("qur'an ", "quran ")) and ref_norm in seen_refs):
            continue
        seen_ids.add(key)
        if ref_norm:
            seen_refs.add(ref_norm)
        out.append(it)
    out.sort(key=lambda x: x.get("priorityRank", 9))
    return out


def run_deep_research_stream(
    db: ResearchDB,
    *,
    query: str,
    depth: str = "detailed",
    session_id: str | None = None,
    followup_context: str = "",
) -> Iterator[dict[str, Any]]:
    t0 = time.time()
    sid = session_id or f"res_{uuid.uuid4().hex[:10]}"
    depth = depth if depth in ("quick", "detailed", "deep") else "detailed"
    local_store = get_local_store()
    connector_calls = 0

    def emit(stage: str, message: str, **extra: Any) -> dict[str, Any]:
        return {"event": "progress", "sessionId": sid, "stage": stage, "message": message, **extra}

    # STAGE 1: Classify query
    query_type = classify_query(query)
    yield emit("understanding_query", f'Classified "{query}" as [{query_type.upper()}] query (Wikipedia excluded; Biblical sources {"allowed for comparison" if query_type == "comparative" else "blocked"}).')

    # STAGE 2: Plan Islamic source retrieval
    sub_qs = _plan_sub_questions(query, depth, query_type)
    yield emit("planning_research", f"Planned {len(sub_qs)} Islamic source-priority research step(s).", subQuestions=sub_qs)

    prior_sources = db.get_session_sources(sid) if session_id else []
    all_sources: list[dict[str, Any]] = list(prior_sources)
    connector_outcomes: dict[str, str] = {
        "wikipedia_rest": "disabled_by_policy (not an Islamic authority)",
    }

    # STAGE 3: Search Islamic primary sources first, then filtered scholarly/academic archives
    yield emit("searching_sources", "Searching local canonical Qur'an, Hadith, Tafsir, Dossiers, Personalities & Quran.com v4...", sourcesFound=len(all_sources))

    tasks: dict[str, Any] = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        tasks["local_canonical"] = pool.submit(local_store.search, query)
        tasks["quran_com_v4"] = pool.submit(search_quran_com, query, local_store, 3 if depth == "quick" else 5)
        if depth in ("detailed", "deep"):
            tasks["internet_archive"] = pool.submit(search_internet_archive, query, query_type, 3 if depth == "detailed" else 4)
            tasks["openlibrary"] = pool.submit(search_openlibrary, query, query_type, 2)
            tasks["crossref"] = pool.submit(search_crossref, query, query_type, 3 if depth == "detailed" else 4)
        if depth == "deep":
            tasks["tavily_web"] = pool.submit(search_tavily_web, query, query_type, 4)
            tasks["brave_web"] = pool.submit(search_brave_web, query, query_type, 4)
            tasks["google_books"] = pool.submit(search_google_books, query, query_type, 3)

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
    for ch in db.search_chunks(query, limit=4):
        all_sources.append({
            "id": f"rag_{ch['id']}",
            "sourceType": "Ingested Islamic Document",
            "sourceCategory": "Islamic history",
            "sourceLabel": "ISLAMIC HISTORICAL SOURCE",
            "priorityRank": 4,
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

    # STAGE 4: Filter strictly + fetch live Tafsir Ibn Kathir for top verified Qur'anic verses!
    all_sources = _dedupe_and_sort_sources(all_sources, query_type)
    q_keys = []
    for s in all_sources:
        ref = str(s.get("reference", ""))
        if ref.startswith("Qur'an ") or ref.startswith("Quran "):
            vk = ref.split(" ", 1)[1].strip()
            if vk in local_store.ayahs and vk not in q_keys:
                q_keys.append(vk)
    if q_keys:
        tafsir_hits = fetch_live_tafsir(q_keys, "en-tafisr-ibn-kathir", limit=2 if depth == "quick" else 3)
        connector_outcomes["tafsir_api_ibn_kathir"] = f"ok ({len(tafsir_hits)})"
        all_sources.extend(tafsir_hits)
        all_sources = _dedupe_and_sort_sources(all_sources, query_type)

    yield emit(
        "reading_documents",
        f"Collected {len(all_sources)} verified/filtered Islamic source record(s).",
        sourcesFound=len(all_sources),
        connectorOutcomes=connector_outcomes,
    )

    # STAGE 5 & 6: Compare & Verify references
    yield emit("comparing_accounts", f"Checking source priority, conflicts & Isra'iliyyat cautions across {len(all_sources)} records...", sourcesFound=len(all_sources))
    verification = verify_and_compare(query, all_sources, local_store)
    verification["queryType"] = query_type

    yield emit(
        "verifying_references",
        f"Verified {len(verification['verifiedQuranRefs'])} Qur'an ref(s) against verbatim Tanzil v1.1; blocked non-Islamic/Wikipedia sources.",
        sourcesFound=len(all_sources),
    )

    # STAGE 7: Compile structured report
    yield emit("preparing_report", "Preparing Islamic source-grounded research report with Source Transparency Panel...", sourcesFound=len(all_sources))
    report, est_tokens = synthesize_report(
        query=query,
        depth=depth,
        sub_questions=sub_qs,
        sources=all_sources,
        verification=verification,
        followup_context=followup_context,
    )
    report["sessionId"] = sid
    report["queryType"] = query_type
    report["connectorOutcomes"] = connector_outcomes
    report["durationMs"] = int((time.time() - t0) * 1000)

    db.save_session(sid, query, query, depth)
    db.save_sources(sid, all_sources)
    db.save_message(sid, "user", query)
    db.save_message(sid, "assistant", query, report)
    db.record_metric("research", connector_calls, len(all_sources), est_tokens, report["durationMs"])

    yield {"event": "complete", "sessionId": sid, "report": report}
