"""
FastAPI backend server for BAYT AI — Autonomous Deep Research Engine.
Features:
  - /api/health & /api/connectors (transparent credential status)
  - /api/research (JSON response) & /api/research/stream (real NDJSON live stage streaming)
  - /api/research/followup (preserves session context & reuses previously retrieved sources)
  - /api/sessions & /api/sessions/{id}
  - /api/ingest (legal text/HTML ingestion into SQLite FTS5 RAG index)
  - /api/metrics (usage & latency tracking)
  - Server-side sliding-window rate limiting & optional Bearer token auth.
"""

from __future__ import annotations

import json
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field

from .config import RATE_LIMIT_PER_MIN, SERVER_AUTH_TOKEN, connector_registry_status, llm_status
from .db import ResearchDB
from .ingestion import ingest_document
from .orchestrator import run_deep_research_stream

app = FastAPI(title="BAYT AI — Autonomous Deep Research Engine", version="1.2.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)

db = ResearchDB()


def _verify_auth(authorization: str | None = Header(default=None)) -> None:
    if not SERVER_AUTH_TOKEN:
        return
    if authorization != f"Bearer {SERVER_AUTH_TOKEN}":
        raise HTTPException(status_code=401, detail="Invalid or missing BAYT AI server token.")


def _check_rl(request: Request) -> None:
    ip = request.client.host if request.client else "unknown"
    if not db.check_rate_limit(ip, RATE_LIMIT_PER_MIN):
        raise HTTPException(status_code=429, detail=f"Rate limit exceeded ({RATE_LIMIT_PER_MIN} req/min).")


class ResearchRequest(BaseModel):
    query: str = Field(..., min_length=2, max_length=400)
    depth: str = Field(default="detailed", pattern="^(quick|detailed|deep)$")
    sessionId: str | None = None
    followupContext: str = ""


class IngestRequest(BaseModel):
    docTitle: str = Field(..., min_length=2, max_length=200)
    text: str = Field(..., min_length=20, max_length=250000)
    author: str = ""
    licenseNote: str = "Verify redistribution rights"
    sourceUrl: str = ""


@app.get("/api/health")
def health() -> dict[str, Any]:
    return {"status": "ok", "service": "BAYT AI Deep Research", "version": "1.2.0", "llm": llm_status()}


@app.get("/api/connectors")
def connectors(_: None = Depends(_verify_auth)) -> dict[str, Any]:
    return {"llm": llm_status(), "connectors": connector_registry_status()}


@app.post("/api/research")
def research(req: ResearchRequest, request: Request, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    _check_rl(request)
    final_report = None
    for ev in run_deep_research_stream(
        db,
        query=req.query,
        depth=req.depth,
        session_id=req.sessionId,
        followup_context=req.followupContext,
    ):
        if ev.get("event") == "complete":
            final_report = ev["report"]
    return final_report or {"error": "No report generated"}


@app.post("/api/research/stream")
def research_stream(req: ResearchRequest, request: Request, _: None = Depends(_verify_auth)) -> StreamingResponse:
    _check_rl(request)

    def gen():
        for ev in run_deep_research_stream(
            db,
            query=req.query,
            depth=req.depth,
            session_id=req.sessionId,
            followup_context=req.followupContext,
        ):
            yield json.dumps(ev, ensure_ascii=False) + "\n"

    return StreamingResponse(gen(), media_type="application/x-ndjson")


@app.post("/api/research/followup")
def research_followup(req: ResearchRequest, request: Request, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    if not req.sessionId:
        raise HTTPException(status_code=400, detail="sessionId is required for follow-up research.")
    return research(req, request)


@app.get("/api/sessions")
def list_sessions(_: None = Depends(_verify_auth)) -> dict[str, Any]:
    return {"sessions": db.list_sessions()}


@app.get("/api/sessions/{session_id}")
def get_session(session_id: str, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    detail = db.get_session_detail(session_id)
    if not detail:
        raise HTTPException(status_code=404, detail="Research session not found.")
    return detail


@app.post("/api/ingest")
def ingest(req: IngestRequest, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    return ingest_document(
        db,
        doc_title=req.docTitle,
        text=req.text,
        author=req.author,
        license_note=req.licenseNote,
        source_url=req.sourceUrl,
    )


@app.get("/api/metrics")
def metrics(_: None = Depends(_verify_auth)) -> dict[str, Any]:
    return db.get_metrics()
