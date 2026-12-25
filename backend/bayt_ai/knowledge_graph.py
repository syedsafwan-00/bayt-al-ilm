"""
Structured Islamic Knowledge Graph & Multilingual Entity Resolver.
Connects Prophets, Sahabah, Scholars, Teachers, Students, Events, Books, Eras & Qur'an refs.
Supports alternate spellings across Arabic, English, Urdu, Hindi & Roman Urdu.
"""

from __future__ import annotations

from typing import Any

from .sanitizer import normalize_arabic

# Multilingual entity aliases -> canonical graph entity ID
_MULTILINGUAL_ALIASES: dict[str, str] = {
    "abu hanifa": "abu_hanifa",
    "abu hanifah": "abu_hanifa",
    "imam abu hanifa": "abu_hanifa",
    "imam azam": "abu_hanifa",
    "numan ibn thabit": "abu_hanifa",
    "ابو حنیفہ": "abu_hanifa",
    "أبو حنيفة": "abu_hanifa",
    "امام ابو حنیفہ": "abu_hanifa",
    "इमाम अबू हनीफा": "abu_hanifa",
    "malik ibn anas": "imam_malik",
    "imam malik": "imam_malik",
    "امام مالک": "imam_malik",
    "مَالِك": "imam_malik",
    "shafii": "imam_shafii",
    "shafi'i": "imam_shafii",
    "imam shafi": "imam_shafii",
    "imam shafii": "imam_shafii",
    "امام شافعی": "imam_shafii",
    "الشافعي": "imam_shafii",
    "ahmad ibn hanbal": "ahmad_hanbal",
    "imam ahmad": "ahmad_hanbal",
    "امام احمد": "ahmad_hanbal",
    "bukhari": "al_bukhari",
    "imam bukhari": "al_bukhari",
    "al-bukhari": "al_bukhari",
    "امام بخاری": "al_bukhari",
    "البخاري": "al_bukhari",
    "ghazali": "al_ghazali",
    "imam ghazali": "al_ghazali",
    "امام غزالی": "al_ghazali",
    "adam": "prophet_adam",
    "prophet adam": "prophet_adam",
    "hazrat adam": "prophet_adam",
    "آدم": "prophet_adam",
    "حضرت آدم": "prophet_adam",
    "आदम": "prophet_adam",
    "ibrahim": "prophet_ibrahim",
    "prophet ibrahim": "prophet_ibrahim",
    "hazrat ibrahim": "prophet_ibrahim",
    "abraham": "prophet_ibrahim",
    "إبراهيم": "prophet_ibrahim",
    "ابراہیم": "prophet_ibrahim",
    "khalid ibn al-walid": "khalid_walid",
    "khalid bin waleed": "khalid_walid",
    "خالد بن الوليد": "khalid_walid",
    "خالد بن ولید": "khalid_walid",
    "salahuddin": "salahuddin_ayyubi",
    "saladin": "salahuddin_ayyubi",
    "صلاح الدين": "salahuddin_ayyubi",
    "umar": "umar_khattab",
    "hazrat umar": "umar_khattab",
    "umar ibn al-khattab": "umar_khattab",
    "عمر": "umar_khattab",
    "battle of badr": "badr",
    "ghazwa badr": "badr",
    "badr": "badr",
    "بدر": "badr",
    "غزوہ بدر": "badr",
    "surah al-kahf": "surah_al_kahf_tafsir",
    "surah kahf": "surah_al_kahf_tafsir",
    "al-kahf": "surah_al_kahf_tafsir",
    "الكهف": "surah_al_kahf_tafsir",
    "سورة الكهف": "surah_al_kahf_tafsir",
    "सूरह कहफ़": "surah_al_kahf_tafsir",
}


class IslamicKnowledgeGraph:
    def __init__(self) -> None:
        self.entities: dict[str, dict[str, Any]] = {}
        self.edges: list[dict[str, str]] = []

    def build(
        self,
        *,
        scholars: list[dict[str, Any]],
        personalities: list[dict[str, Any]],
        events: list[dict[str, Any]],
        books: list[dict[str, Any]],
        qa_topics: list[dict[str, Any]],
    ) -> None:
        self.entities.clear()
        self.edges.clear()

        for s in scholars:
            eid = s["id"]
            self.entities[eid] = {
                "id": eid,
                "kind": "scholar",
                "name": s.get("nameEn", eid),
                "nameAr": s.get("nameAr", ""),
                "dates": f"{s.get('birthHijri','')} – {s.get('deathHijri','')} ({s.get('birthCe','')} – {s.get('deathCe','')})",
                "region": s.get("region", ""),
                "period": s.get("period", ""),
                "school": s.get("school", ""),
                "bio": s.get("bio", ""),
                "teachers": s.get("teachers", []),
                "students": s.get("students", []),
                "works": s.get("works", []),
                "disciplines": s.get("disciplines", []),
                "status": s.get("verificationStatus", "reviewed"),
            }
            for t in s.get("teachers", []):
                self.edges.append({"from": eid, "relation": "student_of", "to": t, "source": f"Scholars Catalogue ({eid})"})
            for st in s.get("students", []):
                self.edges.append({"from": eid, "relation": "teacher_of", "to": st, "source": f"Scholars Catalogue ({eid})"})
            for w in s.get("works", []):
                self.edges.append({"from": eid, "relation": "authored_or_attributed", "to": w.get("title", ""), "source": w.get("attribution", "Scholars Catalogue")})

        for p in personalities:
            eid = p["id"]
            self.entities[eid] = {
                "id": eid,
                "kind": "personality",
                "name": p.get("name", eid),
                "nameAr": p.get("nameAr", ""),
                "fullName": p.get("fullName", ""),
                "category": p.get("category", ""),
                "dates": p.get("birthDeath", ""),
                "family": p.get("family", ""),
                "birthplace": p.get("birthplace", ""),
                "teachers": p.get("teachers", []),
                "students": p.get("students", []),
                "achievements": p.get("achievements", []),
                "contributions": p.get("contributions", ""),
                "significance": p.get("significance", ""),
                "controversies": p.get("controversies", ""),
                "references": p.get("references", []),
                "quranRefs": p.get("quranRefs", []),
                "status": p.get("status", "reviewed"),
            }
            for ev in p.get("events", []):
                self.edges.append({"from": eid, "relation": "involved_in_event", "to": ev, "source": "Personalities Catalogue"})
            for qr in p.get("quranRefs", []):
                self.edges.append({"from": eid, "relation": "referenced_in_quran", "to": f"Qur'an {qr}", "source": "Tanzil v1.1"})

        for ev in events:
            eid = ev["id"]
            self.entities[eid] = {
                "id": eid,
                "kind": "event",
                "name": ev.get("title", eid),
                "dates": ev.get("date", ""),
                "location": ev.get("location", ""),
                "summary": ev.get("summary", ""),
                "background": ev.get("background", ""),
                "consequences": ev.get("consequences", ""),
                "quranRefs": ev.get("quranRefs", []),
                "status": ev.get("status", "reviewed"),
            }

        for b in books:
            bid = b.get("id", b.get("title", ""))
            self.entities[f"book_{bid}"] = {
                "id": f"book_{bid}",
                "kind": "book",
                "name": b.get("title", bid),
                "author": b.get("author", ""),
                "subject": b.get("subject", ""),
                "status": b.get("status", "reviewed"),
            }

        for qt in qa_topics:
            self.entities[qt["id"]] = {
                "id": qt["id"],
                "kind": "dossier",
                "name": qt.get("title", qt["id"]),
                "nameAr": qt.get("titleAr", ""),
                "aliases": qt.get("aliases", []),
                "status": qt.get("verificationStatus", "verified"),
            }

    def resolve_entity(self, text: str) -> dict[str, Any] | None:
        """Resolves a multilingual mention (Arabic/Urdu/Hindi/Roman Urdu/English) to a graph entity."""
        if not text:
            return None
        tl = text.lower().strip()
        ta = normalize_arabic(text)
        # 1. Explicit multilingual alias table (longest match first)
        for alias, eid in sorted(_MULTILINGUAL_ALIASES.items(), key=lambda kv: -len(kv[0])):
            if alias in tl or (any("\u0600" <= c <= "\u06FF" for c in alias) and normalize_arabic(alias) in ta):
                if eid in self.entities:
                    return self.entities[eid]
        # 2. Match against entity names
        best = None
        best_len = 0
        for ent in self.entities.values():
            name = (ent.get("name") or "").lower()
            name_ar = normalize_arabic(ent.get("nameAr") or "")
            if len(name) >= 5 and name in tl and len(name) > best_len:
                best = ent
                best_len = len(name)
            elif len(name_ar) >= 3 and name_ar in ta and len(name_ar) > best_len:
                best = ent
                best_len = len(name_ar)
            else:
                for al in ent.get("aliases", []) or []:
                    al_l = al.lower()
                    if len(al_l) >= 4 and al_l in tl and len(al_l) > best_len:
                        best = ent
                        best_len = len(al_l)
        return best

    def get_entity(self, entity_id: str | None) -> dict[str, Any] | None:
        if not entity_id:
            return None
        return self.entities.get(entity_id)

    def relations_for(self, entity_id: str) -> list[dict[str, str]]:
        return [e for e in self.edges if e["from"] == entity_id]
