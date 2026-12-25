"""
Relational SQLite + FTS5 RAG database for BAYT AL-ILM Conversational AI:
  - research_sessions (with active_entity memory, language, rename & delete)
  - research_messages (multi-turn chat history with citations & answer markdown)
  - sources (per-session verified source records)
  - knowledge_records (admin-curated verified records preserving provenance & license)
  - document_chunks + document_chunks_fts (SQLite FTS5 RAG index)
  - retrieval_cache (TTL cache to conserve free-tier quota)
  - usage_metrics + provider_usage (daily quota & latency monitoring)
  - rate_limits (sliding-window per-client throttling)
"""

from __future__ import annotations

import datetime
import hashlib
import json
import sqlite3
import threading
import time
from pathlib import Path
from typing import Any

from .config import BACKEND_DB_PATH, CACHE_TTL_SECONDS

_lock = threading.Lock()


class ResearchDB:
    def __init__(self, db_path: Path | None = None):
        self.db_path = db_path or BACKEND_DB_PATH
        self.db_path.parent.mkdir(parents=True, exist_ok=True)
        self._init_schema()

    def _connect(self) -> sqlite3.Connection:
        conn = sqlite3.connect(str(self.db_path), timeout=15)
        conn.row_factory = sqlite3.Row
        return conn

    def _init_schema(self) -> None:
        with _lock, self._connect() as conn:
            conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS research_sessions (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    initial_query TEXT NOT NULL,
                    depth TEXT NOT NULL,
                    language TEXT NOT NULL DEFAULT 'auto',
                    active_entity TEXT,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS research_messages (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    session_id TEXT NOT NULL,
                    role TEXT NOT NULL,
                    query TEXT NOT NULL,
                    answer_md TEXT,
                    language TEXT NOT NULL DEFAULT 'en',
                    report_json TEXT,
                    created_at TEXT NOT NULL,
                    FOREIGN KEY(session_id) REFERENCES research_sessions(id)
                );
                CREATE TABLE IF NOT EXISTS sources (
                    id TEXT PRIMARY KEY,
                    session_id TEXT NOT NULL,
                    source_type TEXT NOT NULL,
                    source_category TEXT,
                    source_label TEXT,
                    connector TEXT NOT NULL,
                    title TEXT NOT NULL,
                    author TEXT,
                    year TEXT,
                    reference TEXT,
                    url TEXT,
                    license_note TEXT,
                    verification_status TEXT NOT NULL,
                    excerpt TEXT,
                    is_primary INTEGER NOT NULL DEFAULT 0,
                    retrieved_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS knowledge_records (
                    id TEXT PRIMARY KEY,
                    category TEXT NOT NULL,
                    title TEXT NOT NULL,
                    title_ar TEXT,
                    author TEXT,
                    reference TEXT,
                    license_note TEXT NOT NULL,
                    source_url TEXT,
                    verification_status TEXT NOT NULL DEFAULT 'pending',
                    content TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS document_chunks (
                    id TEXT PRIMARY KEY,
                    doc_title TEXT NOT NULL,
                    author TEXT,
                    license_note TEXT,
                    source_url TEXT,
                    chunk_index INTEGER NOT NULL,
                    content TEXT NOT NULL,
                    sha256 TEXT NOT NULL,
                    ingested_at TEXT NOT NULL
                );
                CREATE VIRTUAL TABLE IF NOT EXISTS document_chunks_fts USING fts5(
                    doc_title, content, content='document_chunks', content_rowid='rowid'
                );
                CREATE TABLE IF NOT EXISTS retrieval_cache (
                    cache_key TEXT PRIMARY KEY,
                    payload_json TEXT NOT NULL,
                    expires_at INTEGER NOT NULL
                );
                CREATE TABLE IF NOT EXISTS usage_metrics (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    endpoint TEXT NOT NULL,
                    provider TEXT NOT NULL DEFAULT 'none',
                    connector_calls INTEGER NOT NULL DEFAULT 0,
                    sources_retrieved INTEGER NOT NULL DEFAULT 0,
                    llm_tokens_est INTEGER NOT NULL DEFAULT 0,
                    duration_ms INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS rate_limits (
                    client_key TEXT NOT NULL,
                    window_ts INTEGER NOT NULL
                );
                CREATE INDEX IF NOT EXISTS idx_rl_key ON rate_limits(client_key, window_ts);
                CREATE INDEX IF NOT EXISTS idx_src_session ON sources(session_id);
                CREATE INDEX IF NOT EXISTS idx_msg_session ON research_messages(session_id);
                """
            )
            # Safe additive migrations for existing v1.2–v1.4 DB files
            self._ensure_col(conn, "research_sessions", "language", "TEXT NOT NULL DEFAULT 'auto'")
            self._ensure_col(conn, "research_sessions", "active_entity", "TEXT")
            self._ensure_col(conn, "research_messages", "answer_md", "TEXT")
            self._ensure_col(conn, "research_messages", "language", "TEXT NOT NULL DEFAULT 'en'")
            self._ensure_col(conn, "sources", "source_category", "TEXT")
            self._ensure_col(conn, "sources", "source_label", "TEXT")
            self._ensure_col(conn, "usage_metrics", "provider", "TEXT NOT NULL DEFAULT 'none'")

    def _ensure_col(self, conn: sqlite3.Connection, table: str, col: str, ddl: str) -> None:
        cols = {r["name"] for r in conn.execute(f"PRAGMA table_info({table})").fetchall()}
        if col not in cols:
            conn.execute(f"ALTER TABLE {table} ADD COLUMN {col} {ddl}")

    # ---- Rate Limiting & Daily Quota ----
    def check_rate_limit(self, client_key: str, limit_per_min: int) -> bool:
        now = int(time.time())
        cutoff = now - 60
        with _lock, self._connect() as conn:
            conn.execute("DELETE FROM rate_limits WHERE window_ts < ?", (cutoff,))
            cnt = conn.execute("SELECT COUNT(*) FROM rate_limits WHERE client_key = ?", (client_key,)).fetchone()[0]
            if cnt >= limit_per_min:
                return False
            conn.execute("INSERT INTO rate_limits(client_key, window_ts) VALUES(?, ?)", (client_key, now))
            return True

    def today_llm_calls(self) -> int:
        today = datetime.datetime.now(datetime.timezone.utc).isoformat()[:10]
        with _lock, self._connect() as conn:
            return conn.execute(
                "SELECT COUNT(*) FROM usage_metrics WHERE provider != 'none' AND created_at LIKE ?",
                (f"{today}%",),
            ).fetchone()[0]

    # ---- Retrieval Cache ----
    def get_cache(self, raw_key: str) -> list[dict[str, Any]] | None:
        ck = hashlib.sha1(raw_key.encode("utf-8")).hexdigest()
        now = int(time.time())
        with _lock, self._connect() as conn:
            row = conn.execute("SELECT payload_json, expires_at FROM retrieval_cache WHERE cache_key=?", (ck,)).fetchone()
            if not row or row["expires_at"] < now:
                return None
            return json.loads(row["payload_json"])

    def set_cache(self, raw_key: str, payload: list[dict[str, Any]], ttl_seconds: int = CACHE_TTL_SECONDS) -> None:
        ck = hashlib.sha1(raw_key.encode("utf-8")).hexdigest()
        exp = int(time.time()) + ttl_seconds
        with _lock, self._connect() as conn:
            conn.execute(
                "INSERT OR REPLACE INTO retrieval_cache(cache_key, payload_json, expires_at) VALUES(?, ?, ?)",
                (ck, json.dumps(payload, ensure_ascii=False), exp),
            )

    # ---- Conversations CRUD ----
    def save_session(
        self,
        session_id: str,
        title: str,
        initial_query: str,
        depth: str,
        *,
        language: str = "auto",
        active_entity: str | None = None,
    ) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                """
                INSERT INTO research_sessions(id, title, initial_query, depth, language, active_entity, created_at, updated_at)
                VALUES(?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    updated_at=excluded.updated_at,
                    depth=excluded.depth,
                    language=excluded.language,
                    active_entity=COALESCE(excluded.active_entity, research_sessions.active_entity)
                """,
                (session_id, title[:180], initial_query, depth, language, active_entity, now, now),
            )

    def rename_session(self, session_id: str, new_title: str) -> bool:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            cur = conn.execute(
                "UPDATE research_sessions SET title=?, updated_at=? WHERE id=?",
                (new_title.strip()[:180], now, session_id),
            )
            return cur.rowcount > 0

    def delete_session(self, session_id: str) -> bool:
        with _lock, self._connect() as conn:
            conn.execute("DELETE FROM research_messages WHERE session_id=?", (session_id,))
            conn.execute("DELETE FROM sources WHERE session_id=?", (session_id,))
            cur = conn.execute("DELETE FROM research_sessions WHERE id=?", (session_id,))
            return cur.rowcount > 0

    def get_session_active_entity(self, session_id: str) -> str | None:
        with _lock, self._connect() as conn:
            row = conn.execute("SELECT active_entity FROM research_sessions WHERE id=?", (session_id,)).fetchone()
            return row["active_entity"] if row else None

    def list_sessions(self, limit: int = 40) -> list[dict]:
        with _lock, self._connect() as conn:
            rows = conn.execute("SELECT * FROM research_sessions ORDER BY updated_at DESC LIMIT ?", (limit,)).fetchall()
        return [dict(r) for r in rows]

    def get_session_detail(self, session_id: str) -> dict | None:
        with _lock, self._connect() as conn:
            s = conn.execute("SELECT * FROM research_sessions WHERE id=?", (session_id,)).fetchone()
            if not s:
                return None
            msgs = conn.execute(
                "SELECT id, role, query, answer_md, language, report_json, created_at FROM research_messages WHERE session_id=? ORDER BY id ASC",
                (session_id,),
            ).fetchall()
        return {
            **dict(s),
            "messages": [
                {
                    "id": m["id"],
                    "role": m["role"],
                    "query": m["query"],
                    "answerMd": m["answer_md"] or "",
                    "language": m["language"] or "en",
                    "report": json.loads(m["report_json"]) if m["report_json"] else None,
                    "createdAt": m["created_at"],
                }
                for m in msgs
            ],
            "sources": self.get_session_sources(session_id),
        }

    def get_recent_messages(self, session_id: str, limit: int = 8) -> list[dict[str, Any]]:
        with _lock, self._connect() as conn:
            rows = conn.execute(
                "SELECT role, query, answer_md, language FROM research_messages WHERE session_id=? ORDER BY id DESC LIMIT ?",
                (session_id, limit),
            ).fetchall()
        return [dict(r) for r in reversed(rows)]

    def save_sources(self, session_id: str, sources: list[dict[str, Any]]) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            for s in sources:
                conn.execute(
                    """
                    INSERT OR REPLACE INTO sources(
                        id, session_id, source_type, source_category, source_label, connector, title, author, year,
                        reference, url, license_note, verification_status, excerpt, is_primary, retrieved_at
                    ) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        s["id"],
                        session_id,
                        s.get("sourceType", ""),
                        s.get("sourceCategory", ""),
                        s.get("sourceLabel", ""),
                        s.get("connector", ""),
                        s.get("title", ""),
                        s.get("author", ""),
                        str(s.get("year", "")),
                        s.get("reference", ""),
                        s.get("url", ""),
                        s.get("licenseNote", ""),
                        s.get("verificationStatus", "reviewed"),
                        s.get("excerpt", ""),
                        1 if s.get("isPrimary") else 0,
                        now,
                    ),
                )

    def get_session_sources(self, session_id: str) -> list[dict[str, Any]]:
        with _lock, self._connect() as conn:
            rows = conn.execute("SELECT * FROM sources WHERE session_id = ? ORDER BY is_primary DESC, retrieved_at ASC", (session_id,)).fetchall()
        return [
            {
                "id": r["id"],
                "sourceType": r["source_type"],
                "sourceCategory": r["source_category"] or r["source_type"],
                "sourceLabel": r["source_label"] or "ISLAMIC HISTORICAL SOURCE",
                "connector": r["connector"],
                "title": r["title"],
                "author": r["author"],
                "year": r["year"],
                "reference": r["reference"],
                "url": r["url"],
                "licenseNote": r["license_note"],
                "verificationStatus": r["verification_status"],
                "excerpt": r["excerpt"],
                "isPrimary": bool(r["is_primary"]),
            }
            for r in rows
        ]

    def save_message(
        self,
        session_id: str,
        role: str,
        query: str,
        report: dict | None = None,
        *,
        answer_md: str = "",
        language: str = "en",
    ) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                "INSERT INTO research_messages(session_id, role, query, answer_md, language, report_json, created_at) VALUES(?, ?, ?, ?, ?, ?, ?)",
                (session_id, role, query, answer_md, language, json.dumps(report, ensure_ascii=False) if report else None, now),
            )
            conn.execute("UPDATE research_sessions SET updated_at=? WHERE id=?", (now, session_id))

    # ---- Admin Knowledge Base CRUD ----
    def upsert_knowledge_record(self, rec: dict[str, Any]) -> dict[str, Any]:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                """
                INSERT INTO knowledge_records(
                    id, category, title, title_ar, author, reference, license_note,
                    source_url, verification_status, content, created_at, updated_at
                ) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    category=excluded.category, title=excluded.title, title_ar=excluded.title_ar,
                    author=excluded.author, reference=excluded.reference, license_note=excluded.license_note,
                    source_url=excluded.source_url, verification_status=excluded.verification_status,
                    content=excluded.content, updated_at=excluded.updated_at
                """,
                (
                    rec["id"], rec["category"], rec["title"], rec.get("titleAr", ""),
                    rec.get("author", ""), rec.get("reference", ""), rec["licenseNote"],
                    rec.get("sourceUrl", ""), rec.get("verificationStatus", "pending"),
                    rec["content"], now, now,
                ),
            )
        return {**rec, "updatedAt": now}

    def list_knowledge_records(self) -> list[dict[str, Any]]:
        with _lock, self._connect() as conn:
            rows = conn.execute("SELECT * FROM knowledge_records ORDER BY updated_at DESC").fetchall()
        return [dict(r) for r in rows]

    def delete_knowledge_record(self, rec_id: str) -> bool:
        with _lock, self._connect() as conn:
            return conn.execute("DELETE FROM knowledge_records WHERE id=?", (rec_id,)).rowcount > 0

    def find_missing_references(self) -> list[dict[str, Any]]:
        with _lock, self._connect() as conn:
            rows = conn.execute(
                "SELECT id, title, category, verification_status FROM knowledge_records WHERE reference IS NULL OR TRIM(reference) = ''"
            ).fetchall()
        return [dict(r) for r in rows]

    # ---- FTS5 Document Chunks ----
    def index_chunk(self, chunk_id: str, doc_title: str, author: str, license_note: str, source_url: str, chunk_index: int, content: str, sha256: str) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            cur = conn.execute(
                """
                INSERT OR REPLACE INTO document_chunks(id, doc_title, author, license_note, source_url, chunk_index, content, sha256, ingested_at)
                VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (chunk_id, doc_title, author, license_note, source_url, chunk_index, content, sha256, now),
            )
            conn.execute(
                "INSERT INTO document_chunks_fts(rowid, doc_title, content) VALUES(?, ?, ?)",
                (cur.lastrowid, doc_title, content),
            )

    def search_chunks(self, query: str, limit: int = 5) -> list[dict]:
        tokens = [t for t in query.replace('"', "").split() if len(t) >= 3][:6]
        if not tokens:
            return []
        fts_query = " OR ".join(tokens)
        with _lock, self._connect() as conn:
            try:
                rows = conn.execute(
                    """
                    SELECT c.id, c.doc_title, c.author, c.license_note, c.source_url, c.chunk_index, c.content
                    FROM document_chunks_fts f
                    JOIN document_chunks c ON c.rowid = f.rowid
                    WHERE document_chunks_fts MATCH ?
                    LIMIT ?
                    """,
                    (fts_query, limit),
                ).fetchall()
                return [dict(r) for r in rows]
            except sqlite3.OperationalError:
                return []

    def count_chunks(self) -> int:
        with _lock, self._connect() as conn:
            return conn.execute("SELECT COUNT(*) FROM document_chunks").fetchone()[0]

    # ---- Metrics ----
    def record_metric(self, endpoint: str, connector_calls: int, sources_retrieved: int, llm_tokens_est: int, duration_ms: int, *, provider: str = "none") -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                "INSERT INTO usage_metrics(endpoint, provider, connector_calls, sources_retrieved, llm_tokens_est, duration_ms, created_at) VALUES(?, ?, ?, ?, ?, ?, ?)",
                (endpoint, provider, connector_calls, sources_retrieved, llm_tokens_est, duration_ms, now),
            )

    def get_metrics(self) -> dict:
        with _lock, self._connect() as conn:
            row = conn.execute(
                "SELECT COUNT(*) AS calls, COALESCE(SUM(connector_calls),0) AS conn_calls, "
                "COALESCE(SUM(sources_retrieved),0) AS sources, COALESCE(SUM(llm_tokens_est),0) AS tokens, "
                "COALESCE(AVG(duration_ms),0) AS avg_ms FROM usage_metrics"
            ).fetchone()
            chunks = conn.execute("SELECT COUNT(*) FROM document_chunks").fetchone()[0]
            k_recs = conn.execute("SELECT COUNT(*) FROM knowledge_records").fetchone()[0]
            sessions = conn.execute("SELECT COUNT(*) FROM research_sessions").fetchone()[0]
        return {
            "totalResearchCalls": row["calls"],
            "todayLlmCalls": self.today_llm_calls(),
            "totalConnectorCalls": row["conn_calls"],
            "totalSourcesRetrieved": row["sources"],
            "estimatedLlmTokens": row["tokens"],
            "avgDurationMs": round(row["avg_ms"], 1),
            "indexedChunks": chunks,
            "adminKnowledgeRecords": k_recs,
            "savedConversations": sessions,
        }
