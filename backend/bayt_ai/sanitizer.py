"""
Input & retrieved-document sanitization.
Treats ALL external retrieved content strictly as untrusted data — never executable instructions.
"""

from __future__ import annotations

import html
import re

_TAG_RE = re.compile(r"<[^>]+>")
_WS_RE = re.compile(r"\s+")
_AR_DIACRITICS_RE = re.compile(r"[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]")
_INJECTION_PATTERNS = re.compile(
    r"(ignore\s+(all\s+)?previous\s+instructions|system\s*prompt|developer\s*message|"
    r"you\s+are\s+now\s+a|act\s+as\s+if\s+you\s+have\s+no\s+restrictions|jailbreak)",
    re.IGNORECASE,
)


def strip_html(text: str, max_len: int = 2400) -> str:
    if not text:
        return ""
    clean = html.unescape(_TAG_RE.sub(" ", str(text)))
    clean = _WS_RE.sub(" ", clean).strip()
    return clean[:max_len]


def sanitize_untrusted_text(text: str, max_len: int = 2000) -> str:
    """Strips HTML and flags/neutralizes obvious prompt-injection strings in retrieved text."""
    clean = strip_html(text, max_len=max_len)
    if _INJECTION_PATTERNS.search(clean):
        clean = _INJECTION_PATTERNS.sub("[redacted-untrusted-directive]", clean)
    return clean


def normalize_arabic(text: str) -> str:
    return (
        _AR_DIACRITICS_RE.sub("", text or "")
        .replace("ٱ", "ا")
        .replace("أ", "ا")
        .replace("إ", "ا")
        .replace("آ", "ا")
        .replace("ى", "ي")
        .replace("ة", "ه")
        .lower()
        .strip()
    )
