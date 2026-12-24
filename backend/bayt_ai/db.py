"""
Relational SQLite + FTS5 RAG database for BAYT AI research sessions,
sources, citations, ingested document chunks, rate limiting, and usage metrics.
"""

from __future__ import annotations

import datetime
import json
import sqlite3
import threading
import time
from pathlib import Path
from typing import Any

from .config import BACKEND_DB_PATH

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
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS research_messages (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    session_id TEXT NOT NULL,
                    role TEXT NOT NULL,
                    query TEXT NOT NULL,
                    report_json TEXT,
                    created_at TEXT NOT NULL,
                    FOREIGN KEY(session_id) REFERENCES research_sessions(id)
                );
                CREATE TABLE IF NOT EXISTS sources (
                    id TEXT PRIMARY KEY,
                    session_id TEXT NOT NULL,
                    source_type TEXT NOT NULL,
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
                CREATE TABLE IF NOT EXISTS usage_metrics (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    endpoint TEXT NOT NULL,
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
                """
            )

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

    def save_session(self, session_id: str, title: str, initial_query: str, depth: str) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                """
                INSERT INTO research_sessions(id, title, initial_query, depth, created_at, updated_at)
                VALUES(?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET updated_at=excluded.updated_at
                """,
                (session_id, title[:180], initial_query, depth, now, now),
            )

    def save_sources(self, session_id: str, sources: list[dict[str, Any]]) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            for s in sources:
                conn.execute(
                    """
                    INSERT OR REPLACE INTO sources(
                        id, session_id, source_type, connector, title, author, year,
                        reference, url, license_note, verification_status, excerpt, is_primary, retrieved_at
                    ) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        s["id"],
                        session_id,
                        s.get("sourceType", ""),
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

    def save_message(self, session_id: str, role: str, query: str, report: dict | None = None) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                "INSERT INTO research_messages(session_id, role, query, report_json, created_at) VALUES(?, ?, ?, ?, ?)",
                (session_id, role, query, json.dumps(report, ensure_ascii=False) if report else None, now),
            )
            conn.execute("UPDATE research_sessions SET updated_at=? WHERE id=?", (now, session_id))

    def list_sessions(self, limit: int = 30) -> list[dict]:
        with _lock, self._connect() as conn:
            rows = conn.execute("SELECT * FROM research_sessions ORDER BY updated_at DESC LIMIT ?", (limit,)).fetchall()
        return [dict(r) for r in rows]

    def get_session_detail(self, session_id: str) -> dict | None:
        with _lock, self._connect() as conn:
            s = conn.execute("SELECT * FROM research_sessions WHERE id=?", (session_id,)).fetchone()
            if not s:
                return None
            msgs = conn.execute("SELECT role, query, report_json, created_at FROM research_messages WHERE session_id=? ORDER BY id ASC", (session_id,)).fetchall()
        return {
            **dict(s),
            "messages": [
                {"role": m["role"], "query": m["query"], "report": json.loads(m["report_json"]) if m["report_json"] else None, "createdAt": m["created_at"]}
                for m in msgs
            ],
            "sources": self.get_session_sources(session_id),
        }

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

    def record_metric(self, endpoint: str, connector_calls: int, sources_retrieved: int, llm_tokens_est: int, duration_ms: int) -> None:
        now = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with _lock, self._connect() as conn:
            conn.execute(
                "INSERT INTO usage_metrics(endpoint, connector_calls, sources_retrieved, llm_tokens_est, duration_ms, created_at) VALUES(?, ?, ?, ?, ?, ?)",
                (endpoint, connector_calls, sources_retrieved, llm_tokens_est, duration_ms, now),
            )

    def get_metrics(self) -> dict:
        with _lock, self._connect() as conn:
            row = conn.execute(
                "SELECT COUNT(*) AS calls, COALESCE(SUM(connector_calls),0) AS conn_calls, "
                "COALESCE(SUM(sources_retrieved),0) AS sources, COALESCE(SUM(llm_tokens_est),0) AS tokens, "
                "COALESCE(AVG(duration_ms),0) AS avg_ms FROM usage_metrics"
            ).fetchone()
        return {
            "totalResearchCalls": row["calls"],
            "totalConnectorCalls": row["conn_calls"],
            "totalSourcesRetrieved": row["sources"],
            "estimatedLlmTokens": row["tokens"],
            "avgDurationMs": round(row["avg_ms"], 1),
        }
