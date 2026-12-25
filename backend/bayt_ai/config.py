"""
Server-side configuration for BAYT AL-ILM Conversational AI & Islamic Research Backend.
SECURITY: All API keys MUST live strictly in server environment variables.
NEVER embed or transmit private API keys to the Android/Web/iOS client APK.
NOTE: Paid OpenAI API is intentionally excluded; only free-tier / open / self-hosted providers are configured.
"""

from __future__ import annotations

import os
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT_DIR / "assets" / "data"
BACKEND_DB_PATH = Path(os.environ.get("BAYT_AI_DB_PATH", str(ROOT_DIR / "backend" / "bayt_ai" / "bayt_ai.db")))

USER_AGENT = os.environ.get(
    "BAYT_AI_USER_AGENT",
    "BaytAlIlm-Intelligence/1.5 (https://github.com/syedsafwan-00/bayt-al-ilm)",
)

# ---- Free-Tier / Self-Hosted LLM Provider Keys (server-side ONLY) ----
GEMINI_API_KEY = os.environ.get("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.environ.get("GEMINI_MODEL", "gemini-3.5-flash-lite").strip()

GROQ_API_KEY = os.environ.get("GROQ_API_KEY", "").strip()
GROQ_MODEL = os.environ.get("GROQ_MODEL", "openai/gpt-oss-120b").strip()

CEREBRAS_API_KEY = os.environ.get("CEREBRAS_API_KEY", "").strip()
CEREBRAS_MODEL = os.environ.get("CEREBRAS_MODEL", "llama3.1-8b").strip()

CLOUDFLARE_ACCOUNT_ID = os.environ.get("CLOUDFLARE_ACCOUNT_ID", "").strip()
CLOUDFLARE_AI_TOKEN = os.environ.get("CLOUDFLARE_AI_TOKEN", "").strip()
CLOUDFLARE_MODEL = os.environ.get("CLOUDFLARE_MODEL", "@cf/meta/llama-3.1-8b-instruct").strip()

CUSTOM_LLM_BASE_URL = os.environ.get("BAYT_AI_BASE_URL", "").strip()
CUSTOM_LLM_API_KEY = os.environ.get("BAYT_AI_LLM_KEY", "").strip()
CUSTOM_LLM_MODEL = os.environ.get("BAYT_AI_MODEL", "default").strip()

# Optional preferred primary provider ('auto' | 'gemini' | 'groq' | 'cerebras' | 'cloudflare' | 'custom')
PRIMARY_PROVIDER = os.environ.get("BAYT_AI_PRIMARY_PROVIDER", "auto").strip().lower()

# Optional Server-Side Web / Books Search Credentials
TAVILY_API_KEY = os.environ.get("TAVILY_API_KEY", "").strip()
BRAVE_SEARCH_API_KEY = os.environ.get("BRAVE_SEARCH_API_KEY", "").strip()
GOOGLE_BOOKS_API_KEY = os.environ.get("GOOGLE_BOOKS_API_KEY", "").strip()

# Role-based Auth & Rate/Quota Management
SERVER_AUTH_TOKEN = os.environ.get("BAYT_AI_SERVER_TOKEN", "").strip()
ADMIN_AUTH_TOKEN = os.environ.get("BAYT_AI_ADMIN_TOKEN", "").strip()
RATE_LIMIT_PER_MIN = int(os.environ.get("BAYT_AI_RATE_LIMIT_PER_MIN", "15"))
DAILY_LLM_REQUEST_CAP = int(os.environ.get("BAYT_AI_DAILY_CAP", "250"))
CACHE_TTL_SECONDS = int(os.environ.get("BAYT_AI_CACHE_TTL_SECONDS", "3600"))

# Approved external source domains for controlled web research
# NOTE: A domain allowlist is a discovery filter, NOT automatic proof of authenticity!
APPROVED_ISLAMIC_DOMAINS = [
    "tanzil.net",
    "quran.com",
    "api.quran.com",
    "corpus.quran.com",
    "sunnah.com",
    "openiti.org",
    "archive.org",
    "openlibrary.org",
    "api.crossref.org",
    "doi.org",
    "islamqa.org",
    "seekersguidance.org",
    "yaqeeninstitute.org",
]


def available_providers() -> list[dict]:
    """Returns ordered list of configured free-tier / self-hosted LLM providers (paid OpenAI excluded)."""
    configured: list[dict] = []
    if GEMINI_API_KEY:
        configured.append({
            "id": "gemini",
            "model": GEMINI_MODEL,
            "tier": "free_tier",
            "contextWindow": 1048576,
            "streaming": True,
            "note": "Google AI Studio free tier (no credit card; 350 tok/s, 1M context).",
        })
    if GROQ_API_KEY:
        configured.append({
            "id": "groq",
            "model": GROQ_MODEL,
            "tier": "free_tier",
            "contextWindow": 131072,
            "streaming": True,
            "note": "Groq free tier (10 RPM / 100 RPD cap effective Dec 14, 2026; fast fallback).",
        })
    if CEREBRAS_API_KEY:
        configured.append({
            "id": "cerebras",
            "model": CEREBRAS_MODEL,
            "tier": "free_tier",
            "contextWindow": 65536,
            "streaming": True,
            "note": "Cerebras free tier (~1M tokens/day).",
        })
    if CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_AI_TOKEN:
        configured.append({
            "id": "cloudflare",
            "model": CLOUDFLARE_MODEL,
            "tier": "free_tier",
            "contextWindow": 32768,
            "streaming": True,
            "note": "Cloudflare Workers AI (10,000 Neurons/day free).",
        })
    if CUSTOM_LLM_BASE_URL:
        configured.append({
            "id": "custom",
            "model": CUSTOM_LLM_MODEL,
            "tier": "self_hosted_or_custom",
            "contextWindow": 32768,
            "streaming": True,
            "note": "Custom OpenAI-compatible / Ollama local endpoint.",
        })
    if PRIMARY_PROVIDER != "auto":
        configured.sort(key=lambda p: 0 if p["id"] == PRIMARY_PROVIDER else 1)
    return configured


def llm_status() -> dict:
    provs = available_providers()
    if provs:
        primary = provs[0]
        return {
            "configured": True,
            "provider": primary["id"],
            "model": primary["model"],
            "fallbacks": [p["id"] for p in provs[1:]],
            "availableProviders": provs,
            "paidOpenAIExcluded": True,
        }
    return {
        "configured": False,
        "provider": "none",
        "model": None,
        "fallbacks": [],
        "availableProviders": [],
        "paidOpenAIExcluded": True,
        "note": (
            "No free-tier LLM API key configured on server. Running in Structured Islamic Evidence Mode "
            "(real RAG + knowledge graph + contextual synthesis with zero fake AI output). "
            "Set GEMINI_API_KEY (recommended free Google AI Studio key) or GROQ_API_KEY in backend/bayt_ai/.env."
        ),
    }


def connector_registry_status() -> list[dict]:
    return [
        {"id": "local_canonical", "name": "Local Verified Islamic Core (Tanzil v1.1 + Hadith + Tafsir + Scholars + Personalities + Fiqh + Events + Books)", "status": "active", "requiresKey": False, "license": "CC BY 3.0 / Open mirrors"},
        {"id": "hybrid_vector_rag", "name": "Hybrid BM25/FTS5 + TF-IDF Cosine Vector Index (auto-upgrades with Gemini embeddings)", "status": "active", "requiresKey": False, "license": "Local server index"},
        {"id": "knowledge_graph", "name": "Structured Islamic Entity & Relationship Graph (teachers, students, events, books, eras)", "status": "active", "requiresKey": False, "license": "Reviewed local metadata"},
        {"id": "quran_com_v4", "name": "Quran Foundation API v4 (api.quran.com)", "status": "active", "requiresKey": False, "license": "Open API attribution"},
        {"id": "tafsir_api_ibn_kathir", "name": "Classical Tafsir API (Ibn Kathir / Al-Jalalayn)", "status": "active", "requiresKey": False, "license": "Open mirror"},
        {"id": "internet_archive", "name": "Internet Archive (filtered Islamic texts)", "status": "active", "requiresKey": False, "license": "Verify per-item licenseurl"},
        {"id": "openlibrary", "name": "Open Library (filtered bibliographic metadata)", "status": "active", "requiresKey": False, "license": "CC0 metadata"},
        {"id": "crossref", "name": "Crossref Academic Papers (filtered Islamic studies)", "status": "active", "requiresKey": False, "license": "DOI metadata"},
        {"id": "wikipedia_rest", "name": "Wikipedia EN/AR (Disabled as Islamic Authority)", "status": "disabled_by_policy", "requiresKey": False, "license": "Not used for Islamic religious proof"},
        {"id": "tavily_web", "name": "Tavily Web Search API (domain-filtered)", "status": "active" if TAVILY_API_KEY else "missing_credentials", "requiresKey": True, "envVar": "TAVILY_API_KEY"},
        {"id": "brave_web", "name": "Brave Web Search API (domain-filtered)", "status": "active" if BRAVE_SEARCH_API_KEY else "missing_credentials", "requiresKey": True, "envVar": "BRAVE_SEARCH_API_KEY"},
        {"id": "google_books", "name": "Google Books API", "status": "active" if GOOGLE_BOOKS_API_KEY else "missing_credentials", "requiresKey": True, "envVar": "GOOGLE_BOOKS_API_KEY"},
    ]
