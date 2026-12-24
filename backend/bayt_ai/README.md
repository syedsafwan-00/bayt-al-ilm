# BAYT AI — Autonomous Deep Research Engine Backend

Server-side FastAPI orchestration engine connecting BAYT AL-ILM to real primary scripture, Hadith, classical archives, academic papers, bibliographic databases, entity disambiguation, and an optional server-side LLM.

## Security Policy
- **ZERO private API keys in Android/Web/iOS client code.**
- Open connectors (`Local Canonical`, `Quran.com v4`, `Internet Archive`, `Open Library`, `Crossref`, `Wikidata`, `Wikipedia EN/AR REST`) work **out of the box with zero keys**.
- Paid/key-gated connectors (`Tavily`, `Brave Search`, `Google Books`) and LLM providers (`OpenAI`, `Gemini`, `Anthropic`, or local `Ollama`/vLLM via `BAYT_AI_BASE_URL`) report honest `missing_credentials` / `evidence_only` status until configured in server env vars.

## Quick Start
```bash
cp backend/bayt_ai/.env.example .env
# Export desired server-side keys (optional)
uvicorn backend.bayt_ai.server:app --host 0.0.0.0 --port 8000
```

## Endpoints
- `GET /api/health` — Server & LLM configuration status
- `GET /api/connectors` — Transparent connector status & license registry
- `POST /api/research` — Run full multi-stage research (JSON response)
- `POST /api/research/stream` — Live NDJSON stage progress stream (`understanding_query → planning_research → searching_sources → reading_documents → comparing_accounts → verifying_references → preparing_report`)
- `POST /api/research/followup` — Follow-up query reusing stored session sources
- `GET /api/sessions` / `GET /api/sessions/{id}` — Persisted research history
- `POST /api/ingest` — Chunk & FTS5-index legal open-access text/HTML documents
- `GET /api/metrics` — Connector calls, sources retrieved, token estimates & latency
