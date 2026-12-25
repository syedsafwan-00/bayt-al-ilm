"""
Verified Islamic Knowledge & Multi-Source Research Connectors.
Enforces strict Islamic source priority:
  1. The Holy Qur'an (verbatim Tanzil Uthmani v1.1)
  2. Authentic Hadith collections (with grading authority preserved)
  3. Recognised Classical Tafsir (Ibn Kathir, al-Tabari, al-Qurtubi, al-Jalalayn, as-Sa'di)
  4. Established classical Islamic scholarship (Fiqh, Aqeedah, Mustalah)
  5. Reliable Islamic historical literature & biographies
  6. Reputable modern Islamic academic research (Crossref / Archive, filtered)

RULES:
- Wikipedia is NOT an authoritative Islamic source and is NOT cited for Islamic answers.
- Bible, Torah, and other scriptures are EXCLUDED unless the user explicitly asks a comparative religion question.
- Missing API credentials return explicit status='missing_credentials'.
"""

from __future__ import annotations

import gzip
import hashlib
import json
import re
import time
import urllib.parse
import urllib.request
from typing import Any

from .config import (
    BRAVE_SEARCH_API_KEY,
    DATA_DIR,
    GOOGLE_BOOKS_API_KEY,
    TAVILY_API_KEY,
    USER_AGENT,
)
from .sanitizer import normalize_arabic, sanitize_untrusted_text, strip_html

# Exact user-specified source label taxonomy
LABEL_PRIMARY = "PRIMARY ISLAMIC SOURCE"
LABEL_HADITH = "HADITH REFERENCE"
LABEL_TAFSIR = "CLASSICAL TAFSIR"
LABEL_HISTORICAL = "ISLAMIC HISTORICAL SOURCE"
LABEL_ACADEMIC = "ACADEMIC RESEARCH"
LABEL_DISPUTED = "DISPUTED REPORT"

# Keywords identifying explicit comparative religion intent
_COMPARATIVE_KEYWORDS = (
    "compare", "comparison", "comparative", "bible", "biblical", "genesis", "exodus",
    "old testament", "new testament", "torah", "tanakh", "talmud", "gospel", "christianity",
    "christian view", "judaism", "jewish view", "hindu", "hinduism", "buddhism", "buddhist",
    "vedas", "gita", "sikh", "jain", "zoroastrian", "other religion", "abrahamic comparison",
)

# Non-Islamic / Biblical / Wikipedia terms excluded from non-comparative Islamic searches
_NON_ISLAMIC_BLOCKLIST = (
    "wikipedia.org", "wikimedia.org", "genesis", "king james", "new testament",
    "old testament", "holy bible", "the bible", "book of genesis", "torah", "talmud",
    "mormon", "book of mormon", "jehovah", "catholic", "baptist", "protestant",
    "lutheran", "evangelical", "adam and eve in the bible", "original sin doctrine",
    "hebrew bible", "gospel of ", "epistle to", "corinthians", "romans ", "galatians",
    "deuteronomy", "leviticus", "numbers ", "midrash", "kabbalah", "adam smith",
    "adam sandler", "adam driver", "adam levine", "madam", "academy", "macadam",
)

_STOPWORDS = {
    "the", "and", "for", "with", "from", "that", "this", "what", "who", "was", "were",
    "are", "how", "why", "when", "where", "tell", "about", "explain", "give", "show",
    "difference", "differences", "between", "prophet", "hazrat", "history", "historical",
    "event", "events", "life", "story", "islam", "islamic", "muslim", "quran", "qur",
    "hadith", "tafsir", "surah", "battle", "treaty", "prayer", "does", "say",
    "according", "into", "their", "its", "complete", "religious", "summary",
}


def classify_query(query: str) -> str:
    """Classifies query into: comparative | biographical | historical | religious."""
    ql = query.lower()
    if any(k in ql for k in _COMPARATIVE_KEYWORDS):
        return "comparative"
    if any(k in ql for k in ("difference between", "differences between", "asr prayer", "salah", "namaz", "fasting", "zakat", "hajj", "wudu", "sahih and hasan", "hadith grade", "surah ", "tafsir")):
        return "religious"
    if any(k in ql for k in ("who was", "who is", "biography", "prophet ", "imam ", "ibn ", "khalid", "salahuddin", "umar", "abu bakr", "uthman", "ali ", "aisha", "fatima", "khadeeja", "khadijah", "bilal", "salman", "bukhari", "muslim", "ghazali", "taymiyyah", "kathir", "tabari", "hanifa", "malik", "shafi", "hanbal")):
        return "biographical"
    if any(k in ql for k in ("battle", "ghazwa", "treaty", "caliphate", "dynasty", "empire", "conquest", "fall of", "hijrah", "compilation", "history", "century", "ramadan 2", "yarmouk", "badr", "uhud", "trench", "hattin", "constantinople", "baghdad", "kashmir")):
        return "historical"
    return "religious"


def is_blocked_for_islamic_mode(title: str, url: str, excerpt: str, query_type: str) -> bool:
    """Strictly rejects Wikipedia and Biblical/non-Islamic primary claims unless comparative mode."""
    ul = (url or "").lower()
    # Wikipedia is NEVER an authoritative source for Islamic queries
    if "wikipedia.org" in ul or "wikimedia.org" in ul:
        return True
    if query_type == "comparative":
        return False
    combined = f"{title} {url} {excerpt}".lower()
    return any(term in combined for term in _NON_ISLAMIC_BLOCKLIST)


def _islamic_search_phrase(query: str, query_type: str) -> str:
    """Adds an Islamic scholarly qualifier for external archives when query is ambiguous/short."""
    ql = query.lower()
    if query_type == "comparative":
        return query
    if any(k in ql for k in ("islam", "quran", "qur'an", "hadith", "tafsir", "surah", "fiqh", "caliphate", "badr", "uhud", "hudaybiyyah", "bukhari", "hanafi", "shafi", "khalid ibn")):
        return query
    cleaned = re.sub(r"\b(who was|who is|explain|tell me about|what is the|what are the|\(as\)|\(ra\)|\(pbuh\)|ﷺ)\b", "", query, flags=re.IGNORECASE).strip()
    return f"{cleaned} Islam Quran Tafsir"


def _src_id(connector: str, key: str) -> str:
    return f"{connector}_{hashlib.sha1(key.encode('utf-8')).hexdigest()[:10]}"


def _http_get_json(url: str, headers: dict[str, str] | None = None, timeout: int = 12, retries: int = 1) -> Any:
    hdrs = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    if headers:
        hdrs.update(headers)
    last_err: Exception | None = None
    for attempt in range(retries + 1):
        try:
            req = urllib.request.Request(url, headers=hdrs)
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return json.loads(resp.read().decode("utf-8", errors="replace"))
        except Exception as exc:
            last_err = exc
            if attempt < retries:
                time.sleep(0.4 * (attempt + 1))
    raise RuntimeError(f"HTTP fetch failed for {url}: {last_err}")


def _http_post_json(url: str, payload: dict, headers: dict[str, str] | None = None, timeout: int = 15) -> Any:
    hdrs = {"User-Agent": USER_AGENT, "Content-Type": "application/json", "Accept": "application/json"}
    if headers:
        hdrs.update(headers)
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers=hdrs, method="POST")
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", errors="replace"))


class LocalCanonicalStore:
    """Loads ALL verified local Islamic datasets in strict Islamic priority order."""

    def __init__(self) -> None:
        self.ayahs: dict[str, str] = {}
        self.pickthall: dict[str, str] = {}
        self.surah_names: dict[int, str] = {}
        self.qa_topics: list[dict] = []
        self.dossiers: list[dict] = []
        self.personalities: list[dict] = []
        self.scholars: list[dict] = []
        self.schools_topics: list[dict] = []
        self.events: list[dict] = []
        self.periods: list[dict] = []
        self.books: list[dict] = []
        self.asbab: dict[str, dict] = {}
        self.tafsir_entries: list[dict] = []
        self.hadiths: list[dict] = []
        self._load()

    def _load(self) -> None:
        uth_path = DATA_DIR / "quran_uthmani.txt"
        if uth_path.exists():
            for ln in uth_path.read_text(encoding="utf-8").splitlines():
                if not ln or ln.startswith("#"):
                    continue
                s, a, txt = ln.split("|", 2)
                self.ayahs[f"{int(s)}:{int(a)}"] = txt

        meta_path = DATA_DIR / "quran_meta.json"
        if meta_path.exists():
            for s in json.loads(meta_path.read_text(encoding="utf-8")).get("surahs", []):
                self.surah_names[int(s["number"])] = s.get("englishName", "")

        tr_path = DATA_DIR / "translations" / "eng_pickthall.json.gz"
        if tr_path.exists():
            self.pickthall = json.loads(gzip.decompress(tr_path.read_bytes()).decode("utf-8")).get("verses", {})

        qa_path = DATA_DIR / "islamic_qa_knowledge.json"
        if qa_path.exists():
            self.qa_topics = json.loads(qa_path.read_text(encoding="utf-8")).get("topics", [])

        rt_path = DATA_DIR / "research_topics.json"
        if rt_path.exists():
            self.dossiers = json.loads(rt_path.read_text(encoding="utf-8")).get("topics", [])

        per_path = DATA_DIR / "personalities.json"
        if per_path.exists():
            self.personalities = json.loads(per_path.read_text(encoding="utf-8")).get("personalities", [])

        sch_path = DATA_DIR / "scholars.json"
        if sch_path.exists():
            self.scholars = json.loads(sch_path.read_text(encoding="utf-8")).get("scholars", [])

        sd_path = DATA_DIR / "schools_differences.json"
        if sd_path.exists():
            self.schools_topics = json.loads(sd_path.read_text(encoding="utf-8")).get("topics", [])

        ev_path = DATA_DIR / "historical_events.json"
        if ev_path.exists():
            self.events = json.loads(ev_path.read_text(encoding="utf-8")).get("events", [])

        hp_path = DATA_DIR / "history_periods.json"
        if hp_path.exists():
            self.periods = json.loads(hp_path.read_text(encoding="utf-8")).get("periods", [])

        bk_path = DATA_DIR / "books_catalog.json"
        if bk_path.exists():
            self.books = json.loads(bk_path.read_text(encoding="utf-8")).get("books", [])

        an_path = DATA_DIR / "asbab_nuzul.json"
        if an_path.exists():
            self.asbab = json.loads(an_path.read_text(encoding="utf-8")).get("entries", {})

        tafsir_dir = DATA_DIR / "tafsir"
        if tafsir_dir.exists():
            for gz in sorted(tafsir_dir.glob("*.json.gz")):
                try:
                    t = json.loads(gzip.decompress(gz.read_bytes()).decode("utf-8"))
                    entries = t.get("entries", {})
                    for vkey, txt in entries.items():
                        self.tafsir_entries.append({
                            "slug": t.get("slug", gz.stem),
                            "title": t.get("title", gz.stem),
                            "author": t.get("author", "Classical Mufassir"),
                            "lang": t.get("language", "en"),
                            "sourceUrl": t.get("sourceUrl", ""),
                            "verseKey": vkey,
                            "text": str(txt),
                        })
                except Exception:
                    pass

        hadith_dir = DATA_DIR / "hadith"
        if hadith_dir.exists():
            for gz in sorted(hadith_dir.glob("*.json.gz")):
                try:
                    col = json.loads(gzip.decompress(gz.read_bytes()).decode("utf-8"))
                    cname = col.get("nameEn", gz.stem)
                    curl = col.get("sourceUrl", "")
                    for h in col.get("hadiths", []):
                        self.hadiths.append({
                            "collection": cname,
                            "collectionId": col.get("id", gz.stem),
                            "url": curl,
                            "num": h.get("num"),
                            "book": h.get("book"),
                            "ar": h.get("ar", ""),
                            "en": h.get("en", ""),
                            "grades": h.get("grades", []),
                        })
                except Exception:
                    pass

    def _tokens(self, q: str) -> list[str]:
        cleaned = re.sub(r"[^a-zA-Z0-9\u0600-\u06FF\s:'-]", " ", q.lower())
        toks = [t for t in cleaned.split() if len(t) >= 3 and t not in _STOPWORDS]
        return toks

    def _quran_item(self, key: str) -> dict | None:
        if key not in self.ayahs:
            return None
        snum = int(key.split(":")[0])
        ar = self.ayahs[key]
        en = self.pickthall.get(key, "")
        return {
            "id": _src_id("quran_tanzil", key),
            "sourceType": "Primary Scripture (Quran)",
            "sourceCategory": "Qur'an",
            "sourceLabel": LABEL_PRIMARY,
            "priorityRank": 1,
            "connector": "local_canonical",
            "title": f"Qur'an {key} (Surah {self.surah_names.get(snum, '')})",
            "author": "Tanzil Project Uthmani v1.1 / Pickthall (1930)",
            "year": "Canonical",
            "reference": f"Qur'an {key}",
            "url": f"https://tanzil.net/#{key}",
            "licenseNote": "CC BY 3.0 verbatim Arabic; Pickthall Public Domain",
            "verificationStatus": "verified",
            "excerpt": f"{ar}\n\n{en}",
            "arabicOriginal": ar,
            "isPrimary": True,
        }

    def search(self, query: str) -> list[dict]:
        q = query.strip()
        ql = q.lower()
        qa = normalize_arabic(q)
        tokens = self._tokens(q)
        out: list[dict] = []
        matched_qrefs: list[str] = []

        # PRIORITY 0: Curated verified Islamic Q&A / Concept Dossiers
        for t in self.qa_topics:
            aliases = [a.lower() for a in t.get("aliases", [])]
            hay = " ".join([t.get("title", ""), t.get("titleAr", ""), " ".join(aliases)]).lower()
            hit = (
                any(a in ql for a in aliases if len(a) >= 4)
                or (len(ql) >= 4 and ql in hay)
                or (tokens and sum(1 for tok in tokens if tok in hay) >= max(1, min(2, len(tokens))))
                or (len(qa) >= 3 and qa in normalize_arabic(t.get("titleAr", "")))
            )
            if hit:
                # Immediately promote its verified Qur'an verses to top priority!
                for qr in (t.get("quranRefs") or [])[:5]:
                    qi = self._quran_item(qr)
                    if qi:
                        out.append(qi)
                        matched_qrefs.append(qr)
                for hr in t.get("hadithRefs") or []:
                    out.append({
                        "id": _src_id("qa_hadith", hr["reference"]),
                        "sourceType": "Primary Source (Hadith)",
                        "sourceCategory": "Hadith",
                        "sourceLabel": LABEL_HADITH,
                        "priorityRank": 2,
                        "connector": "local_canonical",
                        "title": f"{hr['collection']} ({hr['reference']})",
                        "author": hr.get("authority", hr["collection"]),
                        "year": "Classical",
                        "reference": f"{hr['collection']}, {hr['reference']} • Narrator: {hr.get('narrator','')}",
                        "url": f"https://sunnah.com/{hr['collection'].lower().replace('sahih al-','').replace(' ', '')}" if "bukhari" in hr["collection"].lower() else "",
                        "licenseNote": f"Grade: {hr.get('grade','See authority')} ({hr.get('authority','')})",
                        "verificationStatus": "verified",
                        "grading": f"{hr.get('grade','')} — {hr.get('authority','')}",
                        "excerpt": hr.get("summary", ""),
                        "isPrimary": True,
                    })
                if t.get("tafsirNotes"):
                    out.append({
                        "id": _src_id("qa_tafsir", t["id"]),
                        "sourceType": "Classical Tafsir Summary",
                        "sourceCategory": "Tafsir",
                        "sourceLabel": LABEL_TAFSIR,
                        "priorityRank": 3,
                        "connector": "local_canonical",
                        "title": f"Classical Commentary: {t['title']}",
                        "author": "Ibn Kathir / al-Tabari / al-Qurtubi (referenced)",
                        "year": "Classical",
                        "reference": t["title"],
                        "url": "",
                        "licenseNote": "Compiled from referenced classical works",
                        "verificationStatus": t.get("verificationStatus", "verified"),
                        "excerpt": f"{t.get('summary','')}\n\n{t.get('tafsirNotes','')}",
                        "isPrimary": False,
                        "quranRefs": t.get("quranRefs", []),
                        "disputedPoints": [{"issue": "Scholarly Nuance / Caution", "detail": dp} for dp in t.get("disputedPoints", [])],
                    })
                for ref in t.get("references", []):
                    out.append({
                        "id": _src_id("qa_ref", ref["title"]),
                        "sourceType": ref.get("category", "Islamic Reference"),
                        "sourceCategory": ref.get("category", "Islamic Reference"),
                        "sourceLabel": ref.get("label", LABEL_HISTORICAL),
                        "priorityRank": 4,
                        "connector": "local_canonical",
                        "title": ref["title"],
                        "author": ref.get("author", "Classical Author"),
                        "year": "",
                        "reference": ref["title"],
                        "url": ref.get("url", ""),
                        "licenseNote": "Traceable primary/classical bibliographic citation",
                        "verificationStatus": "verified",
                        "excerpt": f"Cited authoritative source in category: {ref.get('category','')}.",
                        "isPrimary": ref.get("label") in (LABEL_PRIMARY, LABEL_HADITH),
                    })

        # 1. Curated Historical Research Dossiers
        for d in self.dossiers:
            hay = " ".join([d.get("title", ""), d.get("titleAr", ""), " ".join(d.get("aliases", []))]).lower()
            if ql in hay or any(t in hay for t in tokens if len(t) >= 4) or (len(qa) >= 3 and qa in normalize_arabic(d.get("titleAr", ""))):
                out.append({
                    "id": _src_id("local_dossier", d["id"]),
                    "sourceType": "Curated Dossier",
                    "sourceCategory": "Islamic history",
                    "sourceLabel": LABEL_HISTORICAL,
                    "priorityRank": 5,
                    "connector": "local_canonical",
                    "title": d["title"],
                    "author": "BAYT AL-ILM Editorial Dossier",
                    "year": d.get("dateSummary", ""),
                    "reference": f"Dossier: {d['id']}",
                    "url": "",
                    "licenseNote": "Compiled from cited primary Islamic sources",
                    "verificationStatus": d.get("verificationStatus", "reviewed"),
                    "excerpt": d.get("overview", ""),
                    "isPrimary": False,
                    "quranRefs": [x.get("ref") for x in d.get("quranRefs", []) if x.get("ref")],
                    "disputedPoints": d.get("disputedPoints", []),
                })

        # 2. Personalities Encyclopedia (Prophets, Sahabah, Caliphs, Commanders, Scholars)
        for p in self.personalities:
            hay = " ".join([p.get("name", ""), p.get("fullName", ""), p.get("nameAr", ""), " ".join(p.get("titles", []))]).lower()
            if (len(ql) >= 4 and ql in hay) or any(t in p.get("name", "").lower() for t in tokens if len(t) >= 4) or (len(qa) >= 3 and qa in normalize_arabic(p.get("nameAr", ""))):
                for qr in (p.get("quranRefs") or [])[:4]:
                    if qr not in matched_qrefs:
                        qi = self._quran_item(qr)
                        if qi:
                            out.append(qi)
                            matched_qrefs.append(qr)
                out.append({
                    "id": _src_id("personality", p["id"]),
                    "sourceType": "Islamic Biography",
                    "sourceCategory": "Biographies",
                    "sourceLabel": LABEL_HISTORICAL,
                    "priorityRank": 4,
                    "connector": "local_canonical",
                    "title": f"{p['name']} — {p.get('fullName', '')}",
                    "author": "BAYT AL-ILM Islamic Personalities Catalogue",
                    "year": p.get("birthDeath", ""),
                    "reference": f"Biography: {p['id']} ({p.get('category','')})",
                    "url": "",
                    "licenseNote": "Reviewed against cited classical Islamic references",
                    "verificationStatus": p.get("status", "reviewed"),
                    "excerpt": f"{p.get('significance', '')} {p.get('contributions', '')} Sources: " + "; ".join((p.get("references") or [])[:4]),
                    "isPrimary": False,
                    "quranRefs": p.get("quranRefs", []),
                    "disputedPoints": ([{"issue": "Historical / Scholarly Caution", "detail": p["controversies"]}] if p.get("controversies") else []),
                })

        # 3. Direct Verbatim Qur'an matches (excluding words that hit unrelated English tokens like "madam")
        q_hits = 0
        search_terms = tokens[:2] if tokens else ([ql] if len(ql) >= 3 else [])
        for key, ar_text in self.ayahs.items():
            if q_hits >= 5 or key in matched_qrefs:
                continue
            en = self.pickthall.get(key, "")
            en_l = en.lower()
            matched = (
                key == q
                or (len(qa) >= 3 and qa in normalize_arabic(ar_text))
                or any(re.search(rf"\b{re.escape(term)}\b", en_l) for term in search_terms if len(term) >= 4)
            )
            if matched:
                qi = self._quran_item(key)
                if qi:
                    out.append(qi)
                    matched_qrefs.append(key)
                    q_hits += 1

        # 4. Bundled Classical Hadith records (word-boundary matched!)
        h_hits = 0
        for h in self.hadiths:
            if h_hits >= 4:
                break
            en_l = h["en"].lower()
            matched = (
                (len(qa) >= 3 and qa in normalize_arabic(h["ar"]))
                or (search_terms and all(re.search(rf"\b{re.escape(t)}\b", en_l) for t in search_terms[:2] if len(t) >= 4))
            )
            if matched:
                grades = ", ".join(f"{g.get('name')}: {g.get('grade')}" for g in h.get("grades", [])) or "See collection authority"
                out.append({
                    "id": _src_id("hadith_local", f"{h['collectionId']}:{h['num']}"),
                    "sourceType": "Primary Source (Hadith)",
                    "sourceCategory": "Hadith",
                    "sourceLabel": LABEL_HADITH,
                    "priorityRank": 2,
                    "connector": "local_canonical",
                    "title": f"{h['collection']} #{h['num']}",
                    "author": h["collection"],
                    "year": "Classical",
                    "reference": f"{h['collection']}, Book {h['book']}, #{h['num']}",
                    "url": h["url"],
                    "licenseNote": f"Gradings: {grades}",
                    "verificationStatus": "verified",
                    "grading": grades,
                    "excerpt": sanitize_untrusted_text(f"{h['ar']}\n\n{h['en']}", 900),
                    "arabicOriginal": h["ar"],
                    "isPrimary": True,
                })
                h_hits += 1

        # 5. Classical Tafsir & Asbab al-Nuzul
        for vk in matched_qrefs[:4]:
            if vk in self.asbab:
                ab = self.asbab[vk]
                out.append({
                    "id": _src_id("asbab", vk),
                    "sourceType": "Classical Tafsir (Asbab al-Nuzul)",
                    "sourceCategory": "Tafsir",
                    "sourceLabel": LABEL_TAFSIR,
                    "priorityRank": 3,
                    "connector": "local_canonical",
                    "title": f"Asbab al-Nuzul — Qur'an {vk}",
                    "author": ab.get("source", "Classical Tafsir"),
                    "year": "Classical",
                    "reference": f"Qur'an {vk} revelation context",
                    "url": f"https://quran.com/{vk.replace(':','/')}",
                    "licenseNote": "Classical revelation context; verify edition",
                    "verificationStatus": "reviewed",
                    "excerpt": ab.get("context", ""),
                    "isPrimary": False,
                })

        # 6. Fiqh / Comparative Schools of Thought
        for st in self.schools_topics:
            hay = f"{st.get('id','')} {st.get('titleEn','')} {st.get('agreement','')} " + " ".join(p.get("summary","") for p in st.get("positions", []))
            if any(t in hay.lower() for t in tokens if len(t) >= 4):
                pos_txt = "\n".join(f"• {p['school']}: {p['summary']} (Evidence: {p.get('evidence','')})" for p in st.get("positions", []))
                out.append({
                    "id": _src_id("fiqh_school", st["id"]),
                    "sourceType": "Comparative Fiqh (Madhahib)",
                    "sourceCategory": "Fiqh",
                    "sourceLabel": LABEL_HISTORICAL,
                    "priorityRank": 4,
                    "connector": "local_canonical",
                    "title": st.get("titleEn", st["id"]),
                    "author": "Comparative Four Sunni Schools Overview",
                    "year": "Classical Fiqh",
                    "reference": ", ".join(st.get("primaryRefs", [])),
                    "url": "",
                    "licenseNote": "Informational scholarly overview — not a personal fatwa",
                    "verificationStatus": "pending",
                    "excerpt": f"Agreement: {st.get('agreement','')}\n{pos_txt}",
                    "isPrimary": False,
                })

        # 7. Classical Scholars Catalogue
        for s in self.scholars:
            hay = " ".join([s.get("nameEn", ""), s.get("nameAr", ""), s.get("school", ""), s.get("bio", "")]).lower()
            if ql in hay or any(t in s.get("nameEn", "").lower() for t in tokens if len(t) >= 4) or (len(qa) >= 3 and qa in normalize_arabic(s.get("nameAr", ""))):
                out.append({
                    "id": _src_id("scholar_local", s["id"]),
                    "sourceType": "Classical Biography",
                    "sourceCategory": "Biographies",
                    "sourceLabel": LABEL_HISTORICAL,
                    "priorityRank": 4,
                    "connector": "local_canonical",
                    "title": s["nameEn"],
                    "author": "Historical Biographical Catalogue",
                    "year": f"{s.get('birthHijri','')}–{s.get('deathHijri','')}",
                    "reference": f"Scholar: {s['id']} ({s.get('region','')})",
                    "url": "",
                    "licenseNote": "Reviewed historical metadata",
                    "verificationStatus": s.get("verificationStatus", "reviewed"),
                    "excerpt": f"{s.get('bio','')} Major works: " + ", ".join(w.get("title", "") for w in s.get("works", [])),
                    "isPrimary": False,
                })

        # 8. Historical Events
        for ev in self.events:
            hay = f"{ev.get('title','')} {ev.get('location','')} {ev.get('summary','')}".lower()
            if any(t in ev.get("title", "").lower() for t in tokens if len(t) >= 4) or (len(ql) >= 4 and ql in ev.get("title", "").lower()):
                out.append({
                    "id": _src_id("event", ev["id"]),
                    "sourceType": "Islamic History Event",
                    "sourceCategory": "Islamic history",
                    "sourceLabel": LABEL_HISTORICAL,
                    "priorityRank": 5,
                    "connector": "local_canonical",
                    "title": f"{ev['title']} ({ev.get('date','')})",
                    "author": "BAYT AL-ILM Historical Events Catalogue",
                    "year": ev.get("date", ""),
                    "reference": f"Event: {ev['id']} • {ev.get('location','')}",
                    "url": "",
                    "licenseNote": "Compiled from classical Islamic chronicles",
                    "verificationStatus": ev.get("status", "reviewed"),
                    "excerpt": ev.get("summary", ev.get("background", "")),
                    "isPrimary": False,
                })

        # Sort strictly by Islamic source priority rank (1=Qur'an .. 5=History)
        out.sort(key=lambda x: x.get("priorityRank", 9))
        return out


def fetch_live_tafsir(verse_keys: list[str], slug: str = "en-tafisr-ibn-kathir", limit: int = 2) -> list[dict]:
    """Fetches authentic classical Tafsir Ibn Kathir directly from spa5k/tafsir_api for matched ayahs."""
    results: list[dict] = []
    for vk in verse_keys[:limit]:
        if ":" not in vk:
            continue
        s_str, a_str = vk.split(":", 1)
        try:
            s_num, a_num = int(s_str), int(a_str)
            url = f"https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/{slug}/{s_num}.json"
            data = _http_get_json(url, timeout=9)
            ayahs = data.get("ayahs", data) if isinstance(data, dict) else data
            hit = next((x for x in ayahs if int(x.get("ayah", 0)) == a_num), None)
            if not hit or not hit.get("text"):
                continue
            txt = sanitize_untrusted_text(str(hit["text"]), 900)
            results.append({
                "id": _src_id("tafsir_api", f"{slug}:{vk}"),
                "sourceType": "Classical Tafsir (Ibn Kathir)",
                "sourceCategory": "Tafsir",
                "sourceLabel": LABEL_TAFSIR,
                "priorityRank": 3,
                "connector": "tafsir_api_ibn_kathir",
                "title": f"Tafsir Ibn Kathir — Qur'an {vk}",
                "author": "Hafiz Isma'il ibn Kathir (d. 774 AH / 1373 CE)",
                "year": "14th c. CE",
                "reference": f"Tafsir Ibn Kathir, Surah {s_num}, Ayah {a_num}",
                "url": f"https://quran.com/{s_num}:{a_num}/tafsirs/{slug}",
                "licenseNote": "Classical Tafsir via spa5k/tafsir_api",
                "verificationStatus": "reviewed",
                "excerpt": txt,
                "isPrimary": False,
            })
        except Exception:
            continue
    return results


def search_quran_com(query: str, local_store: LocalCanonicalStore, size: int = 5) -> list[dict]:
    url = f"https://api.quran.com/api/v4/search?q={urllib.parse.quote(query)}&size={size}&language=en"
    data = _http_get_json(url)
    results = []
    for item in (data.get("search") or {}).get("results", []):
        vkey = item.get("verse_key", "")
        if not vkey:
            continue
        ar = local_store.ayahs.get(vkey, item.get("text", ""))
        tr_list = item.get("translations") or []
        en_tr = strip_html(tr_list[0].get("text", ""), 500) if tr_list else local_store.pickthall.get(vkey, "")
        snum = int(vkey.split(":")[0]) if ":" in vkey else 1
        results.append({
            "id": _src_id("quran_com", vkey),
            "sourceType": "Primary Scripture (Quran)",
            "sourceCategory": "Qur'an",
            "sourceLabel": LABEL_PRIMARY,
            "priorityRank": 1,
            "connector": "quran_com_v4",
            "title": f"Qur'an {vkey} (Surah {local_store.surah_names.get(snum, '')})",
            "author": "Tanzil v1.1 (located via Quran.com v4 search)",
            "year": "Canonical",
            "reference": f"Qur'an {vkey}",
            "url": f"https://quran.com/{vkey.replace(':', '/')}",
            "licenseNote": "Canonical Arabic from Tanzil CC BY 3.0",
            "verificationStatus": "verified" if vkey in local_store.ayahs else "pending",
            "excerpt": sanitize_untrusted_text(f"{ar}\n\n{en_tr}", 900),
            "arabicOriginal": ar,
            "isPrimary": True,
        })
    return results


def search_internet_archive(query: str, query_type: str = "religious", rows: int = 5) -> list[dict]:
    qualified = _islamic_search_phrase(query, query_type)
    q = f"({qualified}) AND mediatype:texts"
    url = (
        "https://archive.org/advancedsearch.php?q="
        + urllib.parse.quote(q)
        + "&fl[]=identifier,title,creator,year,licenseurl,description&rows="
        + str(rows + 4)
        + "&output=json"
    )
    data = _http_get_json(url)
    docs = (data.get("response") or {}).get("docs", [])
    out = []
    for d in docs:
        ident = d.get("identifier", "")
        if not ident:
            continue
        desc = d.get("description", "")
        if isinstance(desc, list):
            desc = " ".join(str(x) for x in desc[:2])
        title = sanitize_untrusted_text(str(d.get("title", ident)), 180)
        excerpt = sanitize_untrusted_text(str(desc), 600)
        item_url = f"https://archive.org/details/{ident}"
        if is_blocked_for_islamic_mode(title, item_url, excerpt, query_type):
            continue
        creator = d.get("creator", "")
        if isinstance(creator, list):
            creator = ", ".join(str(x) for x in creator[:3])
        out.append({
            "id": _src_id("ia", ident),
            "sourceType": "Digital Archive / Book",
            "sourceCategory": "Islamic history",
            "sourceLabel": LABEL_ACADEMIC,
            "priorityRank": 5,
            "connector": "internet_archive",
            "title": title,
            "author": sanitize_untrusted_text(str(creator or "Verify author on archive record"), 140),
            "year": str(d.get("year", "")),
            "reference": f"archive.org/details/{ident}",
            "url": item_url,
            "licenseNote": str(d.get("licenseurl") or "Verify per-item copyright before redistribution"),
            "verificationStatus": "reviewed",
            "excerpt": excerpt or "Digitized text catalogue record on Internet Archive. Inspect original edition before citing.",
            "isPrimary": False,
        })
        if len(out) >= rows:
            break
    return out


def search_openlibrary(query: str, query_type: str = "religious", limit: int = 4) -> list[dict]:
    qualified = _islamic_search_phrase(query, query_type)
    url = f"https://openlibrary.org/search.json?q={urllib.parse.quote(qualified)}&limit={limit + 4}"
    data = _http_get_json(url)
    out = []
    for d in data.get("docs", []):
        key = d.get("key", "")
        if not key:
            continue
        title = sanitize_untrusted_text(str(d.get("title", "")), 180)
        item_url = f"https://openlibrary.org{key}"
        if is_blocked_for_islamic_mode(title, item_url, "", query_type):
            continue
        authors = ", ".join((d.get("author_name") or [])[:3]) or "Unspecified"
        pub_year = str(d.get("first_publish_year", ""))
        out.append({
            "id": _src_id("ol", key),
            "sourceType": "Book Bibliography",
            "sourceCategory": "Islamic history",
            "sourceLabel": LABEL_ACADEMIC,
            "priorityRank": 5,
            "connector": "openlibrary",
            "title": title,
            "author": sanitize_untrusted_text(authors, 140),
            "year": pub_year,
            "reference": f"Open Library {key}",
            "url": item_url,
            "licenseNote": "CC0 bibliographic metadata",
            "verificationStatus": "reviewed",
            "excerpt": f"Published {pub_year or 'date unspecified'}. Editions indexed: {d.get('edition_count', '?')}.",
            "isPrimary": False,
        })
        if len(out) >= limit:
            break
    return out


def search_crossref(query: str, query_type: str = "religious", rows: int = 5) -> list[dict]:
    qualified = _islamic_search_phrase(query, query_type)
    url = f"https://api.crossref.org/works?query={urllib.parse.quote(qualified)}&rows={rows + 4}"
    data = _http_get_json(url)
    items = (data.get("message") or {}).get("items", [])
    out = []
    for it in items:
        doi = it.get("DOI", "")
        titles = it.get("title") or []
        title = sanitize_untrusted_text(titles[0] if titles else doi, 200)
        item_url = f"https://doi.org/{doi}" if doi else it.get("URL", "")
        abstract = sanitize_untrusted_text(it.get("abstract", ""), 600)
        if is_blocked_for_islamic_mode(title, item_url, abstract, query_type):
            continue
        authors_list = it.get("author") or []
        authors = ", ".join(f"{a.get('given','')} {a.get('family','')}".strip() for a in authors_list[:3]) or "Author unspecified"
        issued = ((it.get("issued") or {}).get("date-parts") or [[None]])[0]
        year = str(issued[0]) if issued and issued[0] else ""
        container = (it.get("container-title") or [""])[0]
        out.append({
            "id": _src_id("crossref", doi or title),
            "sourceType": "Academic Paper",
            "sourceCategory": "Academic Research",
            "sourceLabel": LABEL_ACADEMIC,
            "priorityRank": 6,
            "connector": "crossref",
            "title": title,
            "author": sanitize_untrusted_text(authors, 160),
            "year": year,
            "reference": f"{container} • DOI: {doi}".strip(" •"),
            "url": item_url,
            "licenseNote": "DOI bibliographic metadata — modern academic perspective",
            "verificationStatus": "reviewed",
            "excerpt": abstract or f"Indexed scholarly work via Crossref ({container or 'venue unspecified'}, {year or 'n.d.'}).",
            "isPrimary": False,
        })
        if len(out) >= rows:
            break
    return out


def search_tavily_web(query: str, query_type: str = "religious", max_results: int = 5) -> tuple[list[dict], str]:
    if not TAVILY_API_KEY:
        return [], "missing_credentials"
    data = _http_post_json(
        "https://api.tavily.com/search",
        {"api_key": TAVILY_API_KEY, "query": _islamic_search_phrase(query, query_type), "search_depth": "advanced", "max_results": max_results},
    )
    out = []
    for r in data.get("results", []):
        url = r.get("url", "")
        title = sanitize_untrusted_text(r.get("title", url), 180)
        excerpt = sanitize_untrusted_text(r.get("content", ""), 700)
        if is_blocked_for_islamic_mode(title, url, excerpt, query_type):
            continue
        out.append({
            "id": _src_id("tavily", url),
            "sourceType": "Web Search",
            "sourceCategory": "Web Discovery",
            "sourceLabel": LABEL_DISPUTED,
            "priorityRank": 7,
            "connector": "tavily_web",
            "title": title,
            "author": urllib.parse.urlparse(url).netloc,
            "year": "",
            "reference": url,
            "url": url,
            "licenseNote": "External web source — NOT primary Islamic authority",
            "verificationStatus": "pending",
            "excerpt": excerpt,
            "isPrimary": False,
        })
    return out, "ok"


def search_brave_web(query: str, query_type: str = "religious", count: int = 5) -> tuple[list[dict], str]:
    if not BRAVE_SEARCH_API_KEY:
        return [], "missing_credentials"
    url = f"https://api.search.brave.com/res/v1/web/search?q={urllib.parse.quote(_islamic_search_phrase(query, query_type))}&count={count}"
    data = _http_get_json(url, headers={"X-Subscription-Token": BRAVE_SEARCH_API_KEY})
    out = []
    for r in (data.get("web") or {}).get("results", []):
        rurl = r.get("url", "")
        title = sanitize_untrusted_text(r.get("title", rurl), 180)
        excerpt = sanitize_untrusted_text(r.get("description", ""), 700)
        if is_blocked_for_islamic_mode(title, rurl, excerpt, query_type):
            continue
        out.append({
            "id": _src_id("brave", rurl),
            "sourceType": "Web Search",
            "sourceCategory": "Web Discovery",
            "sourceLabel": LABEL_DISPUTED,
            "priorityRank": 7,
            "connector": "brave_web",
            "title": title,
            "author": urllib.parse.urlparse(rurl).netloc,
            "year": "",
            "reference": rurl,
            "url": rurl,
            "licenseNote": "External web source — NOT primary Islamic authority",
            "verificationStatus": "pending",
            "excerpt": excerpt,
            "isPrimary": False,
        })
    return out, "ok"


def search_google_books(query: str, query_type: str = "religious", max_results: int = 4) -> tuple[list[dict], str]:
    if not GOOGLE_BOOKS_API_KEY:
        return [], "missing_credentials"
    url = f"https://www.googleapis.com/books/v1/volumes?q={urllib.parse.quote(_islamic_search_phrase(query, query_type))}&maxResults={max_results}&key={GOOGLE_BOOKS_API_KEY}"
    data = _http_get_json(url)
    out = []
    for it in data.get("items", []):
        info = it.get("volumeInfo", {})
        title = sanitize_untrusted_text(info.get("title", ""), 180)
        link = info.get("infoLink", "")
        excerpt = sanitize_untrusted_text(info.get("description", ""), 600)
        if is_blocked_for_islamic_mode(title, link, excerpt, query_type):
            continue
        authors = ", ".join((info.get("authors") or [])[:3]) or "Unspecified"
        out.append({
            "id": _src_id("gbooks", it.get("id", link)),
            "sourceType": "Book Bibliography",
            "sourceCategory": "Islamic history",
            "sourceLabel": LABEL_ACADEMIC,
            "priorityRank": 6,
            "connector": "google_books",
            "title": title,
            "author": sanitize_untrusted_text(authors, 140),
            "year": str(info.get("publishedDate", ""))[:4],
            "reference": info.get("publisher", "Google Books"),
            "url": link,
            "licenseNote": "Verify copyright; metadata/link only",
            "verificationStatus": "reviewed",
            "excerpt": excerpt,
            "isPrimary": False,
        })
    return out, "ok"
