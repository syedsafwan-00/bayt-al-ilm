"""
FastAPI backend server for BAYT AL-ILM Conversational AI & Islamic Research Platform (v1.5.0).
Features:
  - /api/health & /api/connectors (transparent free-tier LLM & connector status)
  - /api/chat/stream & /api/research/stream (real NDJSON token streaming + live stage events)
  - /api/research & /api/research/followup
  - /api/conversations & /api/conversations/{id} (list, get, rename, delete)
  - /api/admin/* (role-protected CRUD, ingest, reindex, missing refs, allowlist, metrics)
"""

from __future__ import annotations

import json
import uuid
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field

from .config import (
    ADMIN_AUTH_TOKEN,
    APPROVED_ISLAMIC_DOMAINS,
    RATE_LIMIT_PER_MIN,
    SERVER_AUTH_TOKEN,
    connector_registry_status,
    llm_status,
)
from .db import ResearchDB
from .ingestion import ingest_document
from .orchestrator import build_rag_indices, run_deep_research_stream

app = FastAPI(title="BAYT AL-ILM Conversational AI & Islamic Knowledge Engine", version="1.5.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET", "POST", "PATCH", "PUT", "DELETE"],
    allow_headers=["*"],
)

db = ResearchDB()


def _verify_auth(authorization: str | None = Header(default=None)) -> None:
    if not SERVER_AUTH_TOKEN:
        return
    if authorization != f"Bearer {SERVER_AUTH_TOKEN}":
        raise HTTPException(status_code=401, detail="Invalid or missing BAYT AI server token.")


def _verify_admin(authorization: str | None = Header(default=None)) -> None:
    if not ADMIN_AUTH_TOKEN:
        # In unconfigured local dev, fall back to SERVER_AUTH_TOKEN if present
        _verify_auth(authorization)
        return
    if authorization != f"Bearer {ADMIN_AUTH_TOKEN}":
        raise HTTPException(status_code=403, detail="Admin token required to modify verified knowledge records.")


def _check_rl(request: Request) -> None:
    ip = request.client.host if request.client else "unknown"
    if not db.check_rate_limit(ip, RATE_LIMIT_PER_MIN):
        raise HTTPException(status_code=429, detail=f"Rate limit exceeded ({RATE_LIMIT_PER_MIN} req/min). Please pause briefly.")


class ResearchRequest(BaseModel):
    query: str = Field(..., min_length=1, max_length=800)
    depth: str = Field(default="detailed", pattern="^(quick|detailed|deep)$")
    sessionId: str | None = None
    followupContext: str = ""
    language: str = Field(default="auto", pattern="^(auto|en|ar|ur|hi|ur_Latn)$")


class RenameRequest(BaseModel):
    title: str = Field(..., min_length=1, max_length=180)


class IngestRequest(BaseModel):
    docTitle: str = Field(..., min_length=2, max_length=200)
    text: str = Field(..., min_length=20, max_length=300000)
    author: str = ""
    licenseNote: str = "Verify redistribution rights"
    sourceUrl: str = ""


class KnowledgeRecordRequest(BaseModel):
    id: str | None = None
    category: str = Field(..., min_length=2, max_length=80)
    title: str = Field(..., min_length=2, max_length=200)
    titleAr: str = ""
    author: str = ""
    reference: str = ""
    licenseNote: str = Field(..., min_length=2, max_length=200)
    sourceUrl: str = ""
    verificationStatus: str = Field(default="pending", pattern="^(verified|reviewed|pending|disputed|unavailable|corrected)$")
    content: str = Field(..., min_length=10, max_length=50000)


@app.get("/api/health")
def health() -> dict[str, Any]:
    return {"status": "ok", "service": "BAYT AL-ILM Conversational AI", "version": "1.5.0", "llm": llm_status()}


@app.get("/api/connectors")
def connectors(_: None = Depends(_verify_auth)) -> dict[str, Any]:
    return {"llm": llm_status(), "connectors": connector_registry_status(), "approvedDomains": APPROVED_ISLAMIC_DOMAINS}


@app.post("/api/chat/stream")
@app.post("/api/research/stream")
def chat_stream(req: ResearchRequest, request: Request, _: None = Depends(_verify_auth)) -> StreamingResponse:
    _check_rl(request)

    def gen():
        for ev in run_deep_research_stream(
            db,
            query=req.query,
            depth=req.depth,
            session_id=req.sessionId,
            followup_context=req.followupContext,
            preferred_language=req.language,
        ):
            yield json.dumps(ev, ensure_ascii=False) + "\n"

    return StreamingResponse(gen(), media_type="application/x-ndjson")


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
        preferred_language=req.language,
    ):
        if ev.get("event") == "complete":
            final_report = ev["report"]
    return final_report or {"error": "No report generated"}


@app.post("/api/research/followup")
def research_followup(req: ResearchRequest, request: Request, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    if not req.sessionId:
        raise HTTPException(status_code=400, detail="sessionId is required for follow-up research.")
    return research(req, request)


# ---- Conversation History CRUD ----
@app.get("/api/sessions")
@app.get("/api/conversations")
def list_sessions(_: None = Depends(_verify_auth)) -> dict[str, Any]:
    return {"conversations": db.list_sessions(), "sessions": db.list_sessions()}


@app.get("/api/sessions/{session_id}")
@app.get("/api/conversations/{session_id}")
def get_session(session_id: str, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    detail = db.get_session_detail(session_id)
    if not detail:
        raise HTTPException(status_code=404, detail="Conversation not found.")
    return detail


@app.patch("/api/conversations/{session_id}")
def rename_conversation(session_id: str, req: RenameRequest, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    if not db.rename_session(session_id, req.title):
        raise HTTPException(status_code=404, detail="Conversation not found.")
    return {"status": "renamed", "sessionId": session_id, "title": req.title}


@app.delete("/api/conversations/{session_id}")
def delete_conversation(session_id: str, _: None = Depends(_verify_auth)) -> dict[str, Any]:
    if not db.delete_session(session_id):
        raise HTTPException(status_code=404, detail="Conversation not found.")
    return {"status": "deleted", "sessionId": session_id}


# ---- Protected Knowledge Base Administration APIs ----
@app.post("/api/ingest")
@app.post("/api/admin/ingest")
def ingest(req: IngestRequest, _: None = Depends(_verify_admin)) -> dict[str, Any]:
    out = ingest_document(
        db,
        doc_title=req.docTitle,
        text=req.text,
        author=req.author,
        license_note=req.licenseNote,
        source_url=req.sourceUrl,
    )
    build_rag_indices(db)
    return out


@app.get("/api/admin/records")
def admin_list_records(_: None = Depends(_verify_admin)) -> dict[str, Any]:
    return {"records": db.list_knowledge_records()}


@app.post("/api/admin/records")
def admin_create_record(req: KnowledgeRecordRequest, _: None = Depends(_verify_admin)) -> dict[str, Any]:
    rec = req.model_dump()
    rec["id"] = rec["id"] or f"rec_{uuid.uuid4().hex[:10]}"
    saved = db.upsert_knowledge_record(rec)
    build_rag_indices(db)
    return saved


@app.put("/api/admin/records/{rec_id}")
def admin_update_record(rec_id: str, req: KnowledgeRecordRequest, _: None = Depends(_verify_admin)) -> dict[str, Any]:
    rec = req.model_dump()
    rec["id"] = rec_id
    saved = db.upsert_knowledge_record(rec)
    build_rag_indices(db)
    return saved


@app.delete("/api/admin/records/{rec_id}")
def admin_delete_record(rec_id: str, _: None = Depends(_verify_admin)) -> dict[str, Any]:
    if not db.delete_knowledge_record(rec_id):
        raise HTTPException(status_code=404, detail="Record not found.")
    build_rag_indices(db)
    return {"status": "deleted", "id": rec_id}


@app.post("/api/admin/reindex")
def admin_reindex(_: None = Depends(_verify_admin)) -> dict[str, Any]:
    vec, graph = build_rag_indices(db)
    return {"status": "reindexed", "vectorDocs": len(vec.docs), "graphEntities": len(graph.entities), "graphEdges": len(graph.edges), "ftsChunks": db.count_chunks()}


@app.get("/api/admin/status")
def admin_status(_: None = Depends(_verify_admin)) -> dict[str, Any]:
    return {"llm": llm_status(), "metrics": db.get_metrics(), "approvedDomains": APPROVED_ISLAMIC_DOMAINS, "missingReferences": db.find_missing_references()}


@app.get("/api/metrics")
def metrics(_: None = Depends(_verify_auth)) -> dict[str, Any]:
    return db.get_metrics()
