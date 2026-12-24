"""
Document ingestion & chunking pipeline for legal open-access texts, Markdown, HTML,
and optional PDF extraction (when pypdf is installed). Preserves license metadata & SHA-256.
"""

from __future__ import annotations

import hashlib
from pathlib import Path

from .db import ResearchDB
from .sanitizer import strip_html


def chunk_text(text: str, chunk_size: int = 900, overlap: int = 120) -> list[str]:
    clean = text.strip()
    if not clean:
        return []
    chunks = []
    start = 0
    while start < len(clean):
        end = min(len(clean), start + chunk_size)
        chunks.append(clean[start:end].strip())
        if end >= len(clean):
            break
        start = max(0, end - overlap)
    return chunks


def extract_text_from_file(path: Path) -> str:
    suffix = path.suffix.lower()
    if suffix == ".pdf":
        try:
            from pypdf import PdfReader  # type: ignore
        except ImportError as exc:
            raise RuntimeError("PDF ingestion requires optional dependency 'pypdf'. Install with: pip install pypdf") from exc
        reader = PdfReader(str(path))
        return "\n".join((page.extract_text() or "") for page in reader.pages)
    raw = path.read_text(encoding="utf-8", errors="replace")
    if suffix in (".html", ".htm"):
        return strip_html(raw, max_len=250000)
    return raw


def ingest_document(
    db: ResearchDB,
    *,
    doc_title: str,
    text: str,
    author: str = "",
    license_note: str = "Verify redistribution rights before serving externally",
    source_url: str = "",
) -> dict:
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    chunks = chunk_text(text)
    for idx, ch in enumerate(chunks):
        db.index_chunk(
            chunk_id=f"{digest[:12]}:{idx}",
            doc_title=doc_title,
            author=author,
            license_note=license_note,
            source_url=source_url,
            chunk_index=idx,
            content=ch,
            sha256=digest,
        )
    return {"docTitle": doc_title, "sha256": digest, "chunksIndexed": len(chunks), "licenseNote": license_note}
