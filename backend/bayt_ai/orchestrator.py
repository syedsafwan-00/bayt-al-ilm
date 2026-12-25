"""
BAYT AL-ILM Conversational AI & Deep Research Orchestrator.
Unifies:
  - Multilingual language detection (AR, EN, UR, HI, Roman UR)
  - Coreference resolution & Knowledge Graph entity tracking across turns
  - Hybrid RAG (Canonical Store + SQLite FTS5 + TF-IDF Cosine Vector Index)
  - Retrieval TTL caching to conserve free-tier API quota
  - Controlled external Islamic sources (Quran.com v4, Tafsir Ibn Kathir, filtered Archive/Crossref)
  - Zero Wikipedia as Islamic authority; zero Bible outside explicit comparative queries
  - Live streaming tokens to the Flutter client
"""

from __future__ import annotations

import concurrent.futures
import time
import uuid
from typing import Any, Iterator

from .connectors import (
    LABEL_HISTORICAL,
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
from .conversation import detect_language, resolve_followup
from .db import ResearchDB
from .knowledge_graph import IslamicKnowledgeGraph
from .llm_provider import stream_answer
from .vector_index import HybridVectorIndex
from .verifier import verify_and_compare

_local_store: LocalCanonicalStore | None = None
_vector_index: HybridVectorIndex | None = None
_knowledge_graph: IslamicKnowledgeGraph | None = None


def get_local_store() -> LocalCanonicalStore:
    global _local_store
    if _local_store is None:
        _local_store = LocalCanonicalStore()
    return _local_store


def build_rag_indices(db: ResearchDB | None = None) -> tuple[HybridVectorIndex, IslamicKnowledgeGraph]:
    global _vector_index, _knowledge_graph
    store = get_local_store()
    graph = IslamicKnowledgeGraph()
    graph.build(
        scholars=store.scholars,
        personalities=store.personalities,
        events=store.events,
        books=store.books,
        qa_topics=store.qa_topics,
    )
    docs: list[dict[str, Any]] = []
    for t in store.qa_topics:
        docs.append({
            "id": f"vec_qa_{t['id']}", "sourceType": "Classical Tafsir Summary",
            "sourceCategory": t.get("category", "Tafsir"), "sourceLabel": t.get("sourceLabel", "CLASSICAL TAFSIR"),
            "priorityRank": 3, "connector": "hybrid_vector_rag",
            "title": t.get("title", ""), "aliases": " ".join(t.get("aliases", [])),
            "author": "Verified Dossier", "reference": t.get("title", ""),
            "verificationStatus": t.get("verificationStatus", "verified"),
            "content": f"{t.get('summary','')} {t.get('tafsirNotes','')}", "excerpt": f"{t.get('summary','')}\n\n{t.get('tafsirNotes','')}",
            "isPrimary": False,
        })
    for p in store.personalities:
        docs.append({
            "id": f"vec_per_{p['id']}", "sourceType": "Islamic Biography",
            "sourceCategory": "Biographies", "sourceLabel": LABEL_HISTORICAL,
            "priorityRank": 4, "connector": "hybrid_vector_rag",
            "title": p.get("name", ""), "aliases": f"{p.get('fullName','')} {p.get('nameAr','')} {' '.join(p.get('titles',[]))}",
            "author": "Personalities Catalogue", "reference": f"Biography: {p['id']}",
            "verificationStatus": p.get("status", "reviewed"),
            "content": f"{p.get('significance','')} {p.get('contributions','')} {p.get('controversies','')}",
            "excerpt": f"{p.get('significance','')} {p.get('contributions','')}",
            "isPrimary": False,
        })
    for s in store.scholars:
        docs.append({
            "id": f"vec_sch_{s['id']}", "sourceType": "Classical Biography",
            "sourceCategory": "Biographies", "sourceLabel": LABEL_HISTORICAL,
            "priorityRank": 4, "connector": "hybrid_vector_rag",
            "title": s.get("nameEn", ""), "aliases": f"{s.get('nameAr','')} {s.get('school','')}",
            "author": "Scholars Catalogue", "reference": f"Scholar: {s['id']}",
            "verificationStatus": s.get("verificationStatus", "reviewed"),
            "content": f"{s.get('bio','')} Teachers: {', '.join(s.get('teachers',[]))} Students: {', '.join(s.get('students',[]))}",
            "excerpt": f"{s.get('bio','')}\nTeachers: {', '.join(s.get('teachers',[]))}\nStudents: {', '.join(s.get('students',[]))}",
            "isPrimary": False,
        })
    for ev in store.events:
        docs.append({
            "id": f"vec_ev_{ev['id']}", "sourceType": "Islamic History Event",
            "sourceCategory": "Islamic history", "sourceLabel": LABEL_HISTORICAL,
            "priorityRank": 5, "connector": "hybrid_vector_rag",
            "title": ev.get("title", ""), "aliases": ev.get("location", ""),
            "author": "Historical Events Catalogue", "reference": f"Event: {ev['id']}",
            "verificationStatus": ev.get("status", "reviewed"),
            "content": f"{ev.get('summary','')} {ev.get('background','')} {ev.get('consequences','')}",
            "excerpt": f"{ev.get('summary','')}\n{ev.get('consequences','')}",
            "isPrimary": False,
        })
    if db is not None:
        for rec in db.list_knowledge_records():
            docs.append({
                "id": f"vec_adm_{rec['id']}", "sourceType": rec["category"],
                "sourceCategory": rec["category"], "sourceLabel": LABEL_HISTORICAL,
                "priorityRank": 4, "connector": "admin_knowledge_db",
                "title": rec["title"], "aliases": rec.get("title_ar", ""),
                "author": rec.get("author", ""), "reference": rec.get("reference", ""),
                "url": rec.get("source_url", ""), "licenseNote": rec.get("license_note", ""),
                "verificationStatus": rec.get("verification_status", "pending"),
                "content": rec["content"], "excerpt": rec["content"][:800],
                "isPrimary": False,
            })
    vec = HybridVectorIndex()
    vec.build(docs)
    _vector_index = vec
    _knowledge_graph = graph
    return vec, graph


def get_rag_indices(db: ResearchDB) -> tuple[HybridVectorIndex, IslamicKnowledgeGraph]:
    if _vector_index is None or _knowledge_graph is None:
        return build_rag_indices(db)
    return _vector_index, _knowledge_graph


def _dedupe_and_sort(items: list[dict[str, Any]], query_type: str) -> list[dict[str, Any]]:
    seen_ids, seen_refs, out = set(), set(), []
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


def _suggested_followups(entity: dict[str, Any] | None, query_type: str, language: str) -> list[str]:
    if entity and entity.get("kind") in ("scholar", "personality"):
        name = entity.get("name", "")
        if language == "ur_Latn":
            return ["Unke ustad kaun thay?", "Unke shagird kaun thay?", "Unki khidmat kya thin?", "Asan lafzon mein samjhao"]
        if language == "ur":
            return ["ان کے اساتذہ کون تھے؟", "ان کے شاگرد کون تھے؟", "ان کی خدمات کیا تھیں؟", "آسان الفاظ میں سمجھائیں"]
        if language == "ar":
            return ["من هم شيوخه؟", "من هم تلاميذه؟", "ما أبرز مؤلفاته وإسهاماته؟", "اشرح بأسلوب أبسط"]
        return [
            f"Who were {name}'s teachers?",
            f"Who were {name}'s students?",
            "What were his major contributions?",
            "Explain this in simpler language",
        ]
    if query_type == "historical":
        return [
            "What happened before this event?",
            "What were the consequences afterwards?",
            "Who were the key personalities involved?",
            "Which historical details are disputed?",
        ]
    return [
        "Explain this in simpler language",
        "Give me more historical context",
        "What do recognised Islamic scholars say?",
        "Show supporting Qur'an and Hadith references",
    ]


def run_deep_research_stream(
    db: ResearchDB,
    *,
    query: str,
    depth: str = "detailed",
    session_id: str | None = None,
    followup_context: str = "",
    preferred_language: str = "auto",
) -> Iterator[dict[str, Any]]:
    t0 = time.time()
    sid = session_id or f"chat_{uuid.uuid4().hex[:10]}"
    depth = depth if depth in ("quick", "detailed", "deep") else "detailed"
    store = get_local_store()
    vec_idx, graph = get_rag_indices(db)
    connector_calls = 0

    def emit(stage: str, message: str, **extra: Any) -> dict[str, Any]:
        return {"event": "progress", "sessionId": sid, "stage": stage, "message": message, **extra}

    # STAGE 1: Detect language, classify query, resolve conversational memory & coreference
    lang = detect_language(query, preferred_language)
    active_ent_id = db.get_session_active_entity(sid) if session_id else None
    history = db.get_recent_messages(sid, limit=8) if session_id else []
    conv = resolve_followup(query, active_entity_id=active_ent_id, graph=graph, recent_messages=history)
    effective_query = conv["resolvedQuery"]
    eff_entity = conv["effectiveEntity"]
    intent = conv["intent"]
    qtype = classify_query(effective_query)

    yield emit(
        "understanding_query",
        f"[{lang.upper()} • {qtype.upper()} • {intent.upper()}]" + (f" Linked context: {eff_entity['name']}" if eff_entity else ""),
        language=lang,
        queryType=qtype,
        activeEntity=eff_entity.get("name") if eff_entity else None,
    )

    sub_qs = [
        f"Primary Qur'an & authentic Hadith on {eff_entity['name'] if eff_entity else query}",
        "Classical Tafsir & scholarly consensus/differences",
    ]
    if depth in ("detailed", "deep"):
        sub_qs.append("Biographical & historical context from recognised classical works")
    if depth == "deep":
        sub_qs.append("Cross-check historical accounts & distinguish disputed / Isra'iliyyat reports")
    yield emit("planning_research", f"Planned {len(sub_qs)} verified Islamic retrieval step(s).", subQuestions=sub_qs)

    # Check TTL retrieval cache to save free-tier & external API quota!
    cache_key = f"{effective_query.lower()}|{depth}|{qtype}"
    cached = db.get_cache(cache_key)
    connector_outcomes: dict[str, str] = {"wikipedia_rest": "disabled_by_policy (not an Islamic authority)"}
    all_sources: list[dict[str, Any]] = []

    if cached is not None:
        all_sources = list(cached)
        connector_outcomes["retrieval_cache"] = f"hit ({len(all_sources)})"
        yield emit("searching_sources", f"Loaded {len(all_sources)} cached verified Islamic source(s).", sourcesFound=len(all_sources))
    else:
        yield emit("searching_sources", "Searching canonical Qur'an, Hadith, Tafsir, Vector RAG, Knowledge Graph & live Islamic sources...")
        # Local canonical + entity lookup
        search_target = eff_entity["name"] if eff_entity else effective_query
        local_hits = store.search(search_target)
        if search_target != query:
            local_hits.extend(store.search(query))
        all_sources.extend(local_hits)
        connector_outcomes["local_canonical"] = f"ok ({len(local_hits)})"

        # Hybrid TF-IDF Cosine Vector Search
        vec_hits = vec_idx.search(effective_query, top_k=5 if depth == "quick" else 8)
        for score, doc in vec_hits:
            all_sources.append({**doc, "licenseNote": f"Hybrid vector score={score:.2f}"})
        connector_outcomes["hybrid_vector_rag"] = f"ok ({len(vec_hits)})"

        # SQLite FTS5 Admin / Ingested documents
        fts_hits = db.search_chunks(effective_query, limit=4)
        for ch in fts_hits:
            all_sources.append({
                "id": f"rag_{ch['id']}", "sourceType": "Ingested Islamic Document",
                "sourceCategory": "Islamic history", "sourceLabel": LABEL_HISTORICAL,
                "priorityRank": 4, "connector": "local_rag_fts",
                "title": ch["doc_title"], "author": ch.get("author") or "Uploaded source",
                "year": "", "reference": f"Chunk #{ch['chunk_index']}",
                "url": ch.get("source_url") or "", "licenseNote": ch.get("license_note") or "",
                "verificationStatus": "reviewed", "excerpt": ch["content"], "isPrimary": False,
            })
        connector_outcomes["local_rag_fts"] = f"ok ({len(fts_hits)})"

        # External controlled Islamic search (skip unnecessary calls for pure follow-up teacher/student queries already answered by KG!)
        skip_external = bool(eff_entity and intent in ("teachers", "students", "works") and len(local_hits) >= 1)
        if not skip_external:
            with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
                tasks = {"quran_com_v4": pool.submit(search_quran_com, search_target, store, 3 if depth == "quick" else 5)}
                if depth in ("detailed", "deep"):
                    tasks["internet_archive"] = pool.submit(search_internet_archive, search_target, qtype, 3)
                    tasks["crossref"] = pool.submit(search_crossref, search_target, qtype, 3)
                    tasks["openlibrary"] = pool.submit(search_openlibrary, search_target, qtype, 2)
                if depth == "deep" and len(all_sources) < 6:
                    tasks["tavily_web"] = pool.submit(search_tavily_web, search_target, qtype, 3)
                    tasks["brave_web"] = pool.submit(search_brave_web, search_target, qtype, 3)
                    tasks["google_books"] = pool.submit(search_google_books, search_target, qtype, 2)
                for name, fut in tasks.items():
                    connector_calls += 1
                    try:
                        res = fut.result(timeout=15)
                        if isinstance(res, tuple):
                            items, st = res
                            connector_outcomes[name] = st
                            all_sources.extend(items)
                        else:
                            connector_outcomes[name] = f"ok ({len(res)})"
                            all_sources.extend(res)
                    except Exception as exc:
                        connector_outcomes[name] = f"error: {exc}"

        all_sources = _dedupe_and_sort(all_sources, qtype)
        # Fetch live Tafsir Ibn Kathir for top matched Qur'an ayahs
        q_keys = [
            str(s.get("reference", "")).split(" ", 1)[1].strip()
            for s in all_sources
            if str(s.get("reference", "")).startswith(("Qur'an ", "Quran "))
            and str(s.get("reference", "")).split(" ", 1)[1].strip() in store.ayahs
        ]
        if q_keys and not skip_external:
            tafsir_hits = fetch_live_tafsir(list(dict.fromkeys(q_keys)), "en-tafisr-ibn-kathir", limit=1 if depth == "quick" else 2)
            connector_outcomes["tafsir_api_ibn_kathir"] = f"ok ({len(tafsir_hits)})"
            all_sources.extend(tafsir_hits)
            all_sources = _dedupe_and_sort(all_sources, qtype)

        if all_sources:
            db.set_cache(cache_key, all_sources)

    yield emit("reading_documents", f"Collected {len(all_sources)} unique Islamic source(s).", sourcesFound=len(all_sources), connectorOutcomes=connector_outcomes)
    yield emit("comparing_accounts", "Verifying references against Tanzil v1.1 & checking source priority...", sourcesFound=len(all_sources))
    verification = verify_and_compare(effective_query, all_sources, store)
    verification["queryType"] = qtype

    indexed_sources = [{**s, "citationIndex": i + 1} for i, s in enumerate(all_sources)]
    yield emit("verifying_references", f"Verified {len(verification['verifiedQuranRefs'])} Qur'an ref(s); Wikipedia & Bible excluded.", sourcesFound=len(indexed_sources))
    yield emit("preparing_report", "Generating contextual Islamic explanation...", sourcesFound=len(indexed_sources))

    answer_md = ""
    synthesis_mode = "evidence_only"
    provider_used = "none"
    est_tokens = 0

    for ev in stream_answer(
        query=query,
        resolved_query=effective_query,
        depth=depth,
        language=lang,
        query_type=qtype,
        intent=intent,
        entity=eff_entity,
        sources=all_sources,
        verification=verification,
        history=history,
        today_llm_calls=db.today_llm_calls(),
    ):
        if ev["type"] == "meta":
            synthesis_mode = ev["synthesisMode"]
            provider_used = ev["provider"]
            yield {"event": "meta", "sessionId": sid, "provider": provider_used, "model": ev.get("model"), "synthesisMode": synthesis_mode}
        elif ev["type"] == "stage":
            yield emit("preparing_report", ev["message"], sourcesFound=len(indexed_sources))
        elif ev["type"] == "delta":
            yield {"event": "delta", "sessionId": sid, "text": ev["text"]}
        elif ev["type"] == "done":
            answer_md = ev["answerMd"]
            est_tokens = ev["estimatedTokens"]

    duration_ms = int((time.time() - t0) * 1000)
    followups = _suggested_followups(eff_entity, qtype, lang)

    report = {
        "sessionId": sid,
        "query": query,
        "resolvedQuery": effective_query,
        "language": lang,
        "queryType": qtype,
        "intent": intent,
        "activeEntity": eff_entity.get("name") if eff_entity else None,
        "depth": depth,
        "synthesisMode": synthesis_mode,
        "provider": provider_used,
        "subQuestions": sub_qs,
        "answerMd": answer_md,
        "sections": {"answer": answer_md},
        "verification": verification,
        "bibliography": indexed_sources,
        "suggestedFollowups": followups,
        "connectorOutcomes": connector_outcomes,
        "durationMs": duration_ms,
        "disclaimer": "Grounded strictly in verified Islamic sources. Wikipedia is not used as authority. Not a personal fatwa or substitute for qualified scholars.",
    }

    db.save_session(
        sid,
        (eff_entity["name"] if eff_entity and not session_id else query),
        query,
        depth,
        language=lang,
        active_entity=conv["effectiveEntityId"],
    )
    db.save_sources(sid, all_sources)
    db.save_message(sid, "user", query, language=lang)
    db.save_message(sid, "assistant", query, report, answer_md=answer_md, language=lang)
    db.record_metric("chat_stream", connector_calls, len(all_sources), est_tokens, duration_ms, provider=provider_used)

    yield {"event": "complete", "sessionId": sid, "report": report}
