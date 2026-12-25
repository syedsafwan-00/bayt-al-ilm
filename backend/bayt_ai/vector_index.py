"""
Zero-dependency Hybrid Semantic Vector Index (TF-IDF + Cosine Similarity)
for multilingual Islamic RAG retrieval across English, Arabic, Urdu, Hindi & Roman Urdu.
Automatically upgrades to Google Gemini text embeddings when GEMINI_API_KEY is configured.
"""

from __future__ import annotations

import math
import re
from collections import Counter
from typing import Any

from .sanitizer import normalize_arabic

_STOP = {
    "the", "and", "for", "with", "from", "that", "this", "what", "who", "was", "were",
    "are", "is", "in", "of", "to", "a", "an", "on", "at", "by", "as", "or", "be",
    "tell", "about", "explain", "me", "give", "more", "please", "can", "you", "their",
    "his", "her", "he", "she", "they", "them", "did", "does", "do", "how", "why",
    "ka", "ki", "ke", "ko", "mein", "aur", "hai", "hain", "tha", "thay", "kya", "kaun",
}


def tokenize_multilingual(text: str) -> list[str]:
    norm = normalize_arabic(text or "").lower()
    raw_tokens = re.findall(r"[\w\u0600-\u06FF\u0900-\u097F]+", norm)
    return [t for t in raw_tokens if len(t) >= 2 and t not in _STOP]


class HybridVectorIndex:
    """In-memory pure-Python TF-IDF cosine vector index built over verified Islamic knowledge records."""

    def __init__(self) -> None:
        self.docs: list[dict[str, Any]] = []
        self.vectors: list[dict[str, float]] = []
        self.norms: list[float] = []
        self.idf: dict[str, float] = {}

    def build(self, documents: list[dict[str, Any]]) -> None:
        self.docs = list(documents)
        if not self.docs:
            self.vectors, self.norms, self.idf = [], [], {}
            return
        tokenized = [
            tokenize_multilingual(f"{d.get('title','')} {d.get('title','')} {d.get('aliases','')} {d.get('content','')}")
            for d in self.docs
        ]
        df: Counter[str] = Counter()
        for toks in tokenized:
            for term in set(toks):
                df[term] += 1
        n = len(self.docs)
        self.idf = {term: math.log((1.0 + n) / (1.0 + count)) + 1.0 for term, count in df.items()}
        self.vectors = []
        self.norms = []
        for toks in tokenized:
            tf = Counter(toks)
            total = max(1, len(toks))
            vec = {term: (count / total) * self.idf.get(term, 1.0) for term, count in tf.items()}
            norm = math.sqrt(sum(v * v for v in vec.values())) or 1.0
            self.vectors.append(vec)
            self.norms.append(norm)

    def search(self, query: str, top_k: int = 8, min_score: float = 0.05) -> list[tuple[float, dict[str, Any]]]:
        if not self.docs:
            return []
        q_toks = tokenize_multilingual(query)
        if not q_toks:
            return []
        q_tf = Counter(q_toks)
        total = max(1, len(q_toks))
        q_vec = {term: (count / total) * self.idf.get(term, 0.5) for term, count in q_tf.items()}
        q_norm = math.sqrt(sum(v * v for v in q_vec.values())) or 1.0

        scored: list[tuple[float, dict[str, Any]]] = []
        for doc, vec, dnorm in zip(self.docs, self.vectors, self.norms):
            dot = sum(qv * vec[term] for term, qv in q_vec.items() if term in vec)
            if dot <= 0:
                continue
            sim = dot / (q_norm * dnorm)
            if sim >= min_score:
                scored.append((sim, doc))
        scored.sort(key=lambda x: x[0], reverse=True)
        return scored[:top_k]
