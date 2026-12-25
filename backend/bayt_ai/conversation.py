"""
Conversational Memory, Language Detection & Coreference Resolution Engine.
Supports Arabic, English, Urdu, Hindi & Roman Urdu across multi-turn conversations.
Example:
  Turn 1 (EN): "Tell me about Imam Abu Hanifa." -> sets active_entity='abu_hanifa'
  Turn 2 (EN): "Who were his teachers?"         -> resolves 'his' -> 'Imam Abu Hanifa (teachers)'
  Turn 3 (UR): "ان کے شاگرد کون تھے؟"           -> resolves 'ان کے' -> 'Imam Abu Hanifa (students)'
  Turn 4 (Roman UR): "unke khidmat kya thay?"   -> resolves 'unke' -> 'Imam Abu Hanifa (contributions)'
"""

from __future__ import annotations

import re
from typing import Any

from .knowledge_graph import IslamicKnowledgeGraph

_PRONOUN_PATTERNS = (
    r"\b(he|him|his|she|her|they|them|their|this person|this imam|this prophet|this event|this battle|this surah|that event|it)\b",
    r"\b(unke|unka|unki|uske|uska|uski|unhon|inhon|wo|woh|iska|iski|iske)\b",
    r"(ان کے|ان کا|ان کی|اس کے|اس کا|اس کی|انہوں|وہ|عنه|له|عليه|تلاميذه|شيوخه|أعماله|مساهماته)",
    r"(उनके|उनका|उनकी|उसके|उसका|उसकी)",
)

_ROMAN_URDU_MARKERS = {
    "kya", "kaun", "kon", "tha", "thay", "the", "hai", "hain", "unke", "unka", "unki",
    "uske", "uska", "uski", "batao", "bataiye", "batayein", "ustad", "shagird", "kitab",
    "khidmat", "mukammal", "waqia", "jang", "farq", "mazahib", "aur", "mein", "ke", "ki",
    "ka", "se", "ko", "kuch", "aur", "mazeed", "asan", "samjhao", "tareekh", "hazrat",
}

_INTENT_PATTERNS: list[tuple[str, tuple[str, ...]]] = [
    ("teachers", ("teacher", "teachers", "ustad", "ustaad", "shuyukh", "sheikh", "studied under", "اساتذہ", "استاد", "شيوخ", "शिक्षक", "उस्ताद")),
    ("students", ("student", "students", "shagird", "disciple", "pupils", "talamidh", "شاگرد", "تلاميذ", "تلامذة", "शिष्य", "शागिर्द")),
    ("works", ("book", "books", "works", "writings", "kitab", "kitabein", "authored", "wrote", "کتاب", "كتب", "مؤلفات", "किताब")),
    ("contributions", ("contribute", "contribution", "contributions", "achievement", "legacy", "impact", "khidmat", "services", "خدمات", "مساهمات", "योगदान")),
    ("continue", ("continue", "go on", "keep going", "more detail", "elaborate", "aage batao", "mazeed", "جاری", "مزید", "आगे")),
    ("simplify", ("simple language", "simpler", "easy words", "eli5", "asan lafzon", "آسان", "आसान")),
    ("before_after", ("what happened before", "what happened afterwards", "afterwards", "consequence", "before this", "after this", "پہلے کیا", "بعد میں")),
    ("difference", ("difference between", "differences between", "compare", "farq", "فرق", "अंतर", "مقارنة")),
]


def detect_language(text: str, preferred: str = "auto") -> str:
    """Detects language among: 'ar', 'ur', 'hi', 'ur_Latn', 'en'."""
    if preferred and preferred in ("ar", "en", "ur", "hi", "ur_Latn"):
        return preferred
    if re.search(r"[\u0900-\u097F]", text):
        return "hi"
    if re.search(r"[\u0600-\u06FF]", text):
        # Distinguish Urdu-specific letters (ٹ ڈ ڑ ے ہ پ چ ژ گ ں ۃ) from Arabic
        if re.search(r"[ٹڈڑےپچژگںہ]", text):
            return "ur"
        return "ar"
    words = set(re.findall(r"[a-z']+", text.lower()))
    if len(words & _ROMAN_URDU_MARKERS) >= 2:
        return "ur_Latn"
    return "en"


def detect_intent(query: str) -> str:
    ql = query.lower()
    for intent, cues in _INTENT_PATTERNS:
        if any(c in ql for c in cues):
            return intent
    if any(k in ql for k in ("who was", "who is", "tell me about", "biography", "کون تھے", "कौन थे")):
        return "biography"
    return "explain"


def has_coreference_pronoun(query: str) -> bool:
    ql = query.lower()
    return any(re.search(pat, ql) for pat in _PRONOUN_PATTERNS)


def resolve_followup(
    query: str,
    *,
    active_entity_id: str | None,
    graph: IslamicKnowledgeGraph,
    recent_messages: list[dict[str, Any]],
) -> dict[str, Any]:
    """
    Resolves conversational follow-ups and sets/updates active_entity_id.
    Returns {resolvedQuery, effectiveEntityId, effectiveEntity, intent, isFollowUp}.
    """
    direct_entity = graph.resolve_entity(query)
    intent = detect_intent(query)
    uses_pronoun = has_coreference_pronoun(query)

    if direct_entity is not None:
        return {
            "resolvedQuery": query,
            "effectiveEntityId": direct_entity["id"],
            "effectiveEntity": direct_entity,
            "intent": intent,
            "isFollowUp": False,
        }

    # Inherit active entity from conversation memory when pronoun or follow-up intent is detected
    fallback_entity = graph.get_entity(active_entity_id)
    if not fallback_entity and recent_messages:
        for msg in reversed(recent_messages):
            ent = graph.resolve_entity(msg.get("query", ""))
            if ent:
                fallback_entity = ent
                break

    if fallback_entity and (uses_pronoun or intent in ("teachers", "students", "works", "contributions", "continue", "simplify", "before_after")):
        name = fallback_entity.get("name", "")
        resolved = f"{name} — {intent}: {query}" if intent in ("teachers", "students", "works", "contributions", "continue", "simplify", "before_after") else f"{name}: {query}"
        return {
            "resolvedQuery": resolved,
            "effectiveEntityId": fallback_entity["id"],
            "effectiveEntity": fallback_entity,
            "intent": intent,
            "isFollowUp": True,
        }

    return {
        "resolvedQuery": query,
        "effectiveEntityId": active_entity_id,
        "effectiveEntity": None,
        "intent": intent,
        "isFollowUp": False,
    }
