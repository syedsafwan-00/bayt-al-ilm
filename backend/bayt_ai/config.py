"""
Server-side configuration for BAYT AI — Autonomous Deep Research Engine.
All provider API keys MUST live strictly in server environment variables.
NEVER embed or transmit private API keys to the Android/Web/iOS client.
"""

from __future__ import annotations

import os
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT_DIR / "assets" / "data"
BACKEND_DB_PATH = Path(os.environ.get("BAYT_AI_DB_PATH", str(ROOT_DIR / "backend" / "bayt_ai" / "bayt_ai.db")))

USER_AGENT = os.environ.get(
    "BAYT_AI_USER_AGENT",
    "BaytAlIlm-DeepResearch/1.2 (https://github.com/syedsafwan-00/bayt-al-ilm)",
)

# Optional Server-Side LLM Credentials (leave unset for honest Evidence-Only mode)
OPENAI_API_KEY = os.environ.get("OPENAI_API_KEY", "").strip()
GEMINI_API_KEY = os.environ.get("GEMINI_API_KEY", "").strip()
ANTHROPIC_API_KEY = os.environ.get("ANTHROPIC_API_KEY", "").strip()
CUSTOM_LLM_BASE_URL = os.environ.get("BAYT_AI_BASE_URL", "").strip()
CUSTOM_LLM_API_KEY = os.environ.get("BAYT_AI_LLM_KEY", "").strip()
LLM_MODEL = os.environ.get("BAYT_AI_MODEL", "").strip()

# Optional Server-Side Web / Books Search Credentials
TAVILY_API_KEY = os.environ.get("TAVILY_API_KEY", "").strip()
BRAVE_SEARCH_API_KEY = os.environ.get("BRAVE_SEARCH_API_KEY", "").strip()
GOOGLE_BOOKS_API_KEY = os.environ.get("GOOGLE_BOOKS_API_KEY", "").strip()

# Optional API Auth token protecting the backend itself (recommended in production)
SERVER_AUTH_TOKEN = os.environ.get("BAYT_AI_SERVER_TOKEN", "").strip()
RATE_LIMIT_PER_MIN = int(os.environ.get("BAYT_AI_RATE_LIMIT_PER_MIN", "20"))


def llm_status() -> dict:
    if OPENAI_API_KEY:
        return {"configured": True, "provider": "openai", "model": LLM_MODEL or "gpt-4o-mini"}
    if GEMINI_API_KEY:
        return {"configured": True, "provider": "gemini", "model": LLM_MODEL or "gemini-2.5-flash"}
    if ANTHROPIC_API_KEY:
        return {"configured": True, "provider": "anthropic", "model": LLM_MODEL or "claude-3-5-sonnet-latest"}
    if CUSTOM_LLM_BASE_URL:
        return {"configured": True, "provider": "openai_compatible", "model": LLM_MODEL or "default"}
    return {
        "configured": False,
        "provider": "none",
        "model": None,
        "note": "Evidence-Only Synthesis Mode active. Configure OPENAI_API_KEY, GEMINI_API_KEY, ANTHROPIC_API_KEY, or BAYT_AI_BASE_URL on the server to enable grounded LLM synthesis.",
    }


def connector_registry_status() -> list[dict]:
    return [
        {"id": "local_canonical", "name": "Local Verified Core (Tanzil v1.1 + 12 Trans + Hadith + Dossiers)", "status": "active", "requiresKey": False, "license": "CC BY 3.0 / Open mirrors"},
        {"id": "quran_com_v4", "name": "Quran Foundation API v4 (api.quran.com)", "status": "active", "requiresKey": False, "license": "Open API attribution"},
        {"id": "hadith_cdn", "name": "Hadith CDN Mirror (fawazahmed0/hadith-api)", "status": "active", "requiresKey": False, "license": "Open mirror / Sunnah.com refs"},
        {"id": "internet_archive", "name": "Internet Archive (archive.org)", "status": "active", "requiresKey": False, "license": "Check per-item licenseurl; never assume redistributable"},
        {"id": "openlibrary", "name": "Open Library (openlibrary.org)", "status": "active", "requiresKey": False, "license": "Open bibliographic metadata (CC0)"},
        {"id": "crossref", "name": "Crossref Academic Papers (api.crossref.org)", "status": "active", "requiresKey": False, "license": "DOI metadata only; papers may be paywalled"},
        {"id": "wikidata", "name": "Wikidata Entity Disambiguation", "status": "active", "requiresKey": False, "license": "CC0 structured data"},
        {"id": "wikipedia_rest", "name": "Wikipedia EN/AR REST Summaries (Secondary)", "status": "active", "requiresKey": False, "license": "CC BY-SA 4.0 (secondary encyclopedia, not primary scripture)"},
        {"id": "tavily_web", "name": "Tavily Web Search API", "status": "active" if TAVILY_API_KEY else "missing_credentials", "requiresKey": True, "envVar": "TAVILY_API_KEY"},
        {"id": "brave_web", "name": "Brave Web Search API", "status": "active" if BRAVE_SEARCH_API_KEY else "missing_credentials", "requiresKey": True, "envVar": "BRAVE_SEARCH_API_KEY"},
        {"id": "google_books", "name": "Google Books API", "status": "active" if GOOGLE_BOOKS_API_KEY else "missing_credentials", "requiresKey": True, "envVar": "GOOGLE_BOOKS_API_KEY"},
    ]
