"""
Real multi-source research connectors with retry/backoff, licensing metadata,
and untrusted-document sanitization.
No fabricated responses; missing API credentials return explicit status='missing_credentials'.
"""

from __future__ import annotations

import gzip
import hashlib
import json
import time
import urllib.error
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
                time.sleep(0.5 * (attempt + 1))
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
    """Loads verbatim Tanzil Uthmani v1.1, Pickthall translation, Hadith, Dossiers & Scholars from assets/data."""

    def __init__(self) -> None:
        self.ayahs: dict[str, str] = {}
        self.pickthall: dict[str, str] = {}
        self.surah_names: dict[int, str] = {}
        self.dossiers: list[dict] = []
        self.scholars: list[dict] = []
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
            meta = json.loads(meta_path.read_text(encoding="utf-8"))
            for s in meta.get("surahs", []):
                self.surah_names[int(s["number"])] = s.get("englishName", "")

        tr_path = DATA_DIR / "translations" / "eng_pickthall.json.gz"
        if tr_path.exists():
            data = json.loads(gzip.decompress(tr_path.read_bytes()).decode("utf-8"))
            self.pickthall = data.get("verses", {})

        rt_path = DATA_DIR / "research_topics.json"
        if rt_path.exists():
            self.dossiers = json.loads(rt_path.read_text(encoding="utf-8")).get("topics", [])

        sch_path = DATA_DIR / "scholars.json"
        if sch_path.exists():
            self.scholars = json.loads(sch_path.read_text(encoding="utf-8")).get("scholars", [])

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

    def search(self, query: str) -> list[dict]:
        q = query.strip()
        ql = q.lower()
        qa = normalize_arabic(q)
        tokens = [t for t in ql.split() if len(t) >= 3 and t not in {"the", "and", "history", "about", "what", "who", "was", "life", "battle", "treaty"}]
        if not tokens and len(ql) >= 3:
            tokens = [ql]
        out: list[dict] = []

        # 1. Curated Research Dossiers
        for d in self.dossiers:
            hay = " ".join([d.get("title", ""), d.get("titleAr", ""), " ".join(d.get("aliases", []))]).lower()
            if ql in hay or any(t in hay for t in tokens if len(t) >= 4) or (len(qa) >= 3 and qa in normalize_arabic(d.get("titleAr", ""))):
                out.append({
                    "id": _src_id("local_dossier", d["id"]),
                    "sourceType": "Curated Dossier",
                    "connector": "local_canonical",
                    "title": d["title"],
                    "author": "BAYT AL-ILM Editorial Dossier",
                    "year": d.get("dateSummary", ""),
                    "reference": f"Dossier: {d['id']}",
                    "url": "",
                    "licenseNote": "Compiled from primary sources; verify cited works independently",
                    "verificationStatus": d.get("verificationStatus", "reviewed"),
                    "excerpt": d.get("overview", ""),
                    "isPrimary": False,
                    "quranRefs": [x.get("ref") for x in d.get("quranRefs", []) if x.get("ref")],
                    "disputedPoints": d.get("disputedPoints", []),
                })

        # 2. Verbatim Quran (direct matches)
        q_hits = 0
        for key, ar_text in self.ayahs.items():
            if q_hits >= 5:
                break
            en = self.pickthall.get(key, "")
            if (len(ql) >= 4 and ql in en.lower()) or (len(qa) >= 3 and qa in normalize_arabic(ar_text)) or key == q:
                snum = int(key.split(":")[0])
                out.append({
                    "id": _src_id("quran_tanzil", key),
                    "sourceType": "Primary Scripture (Quran)",
                    "connector": "local_canonical",
                    "title": f"Quran {key} ({self.surah_names.get(snum, '')})",
                    "author": "Tanzil Project Uthmani v1.1 / Pickthall (1930)",
                    "year": "Canonical",
                    "reference": f"Quran {key}",
                    "url": f"https://tanzil.net/#{key}",
                    "licenseNote": "CC BY 3.0 verbatim Arabic; Pickthall Public Domain",
                    "verificationStatus": "verified",
                    "excerpt": f"{ar_text}\n\n{en}",
                    "arabicOriginal": ar_text,
                    "isPrimary": True,
                })
                q_hits += 1

        # 3. Hadith offline records
        h_hits = 0
        for h in self.hadiths:
            if h_hits >= 4:
                break
            en = h["en"]
            if (len(ql) >= 4 and ql in en.lower()) or (len(qa) >= 3 and qa in normalize_arabic(h["ar"])) or (tokens and all(t in en.lower() for t in tokens[:2])):
                grades = ", ".join(f"{g.get('name')}: {g.get('grade')}" for g in h.get("grades", [])) or "No per-scholar grade attached in mirror"
                out.append({
                    "id": _src_id("hadith_local", f"{h['collectionId']}:{h['num']}"),
                    "sourceType": "Primary Source (Hadith)",
                    "connector": "local_canonical",
                    "title": f"{h['collection']} #{h['num']}",
                    "author": h["collection"],
                    "year": "Classical",
                    "reference": f"{h['collection']}, Book {h['book']}, #{h['num']}",
                    "url": h["url"],
                    "licenseNote": f"Gradings: {grades}",
                    "verificationStatus": "verified",
                    "excerpt": sanitize_untrusted_text(f"{h['ar']}\n\n{en}", 900),
                    "arabicOriginal": h["ar"],
                    "grading": grades,
                    "isPrimary": True,
                })
                h_hits += 1

        # 4. Classical Scholars catalogue
        for s in self.scholars:
            hay = " ".join([s.get("nameEn", ""), s.get("nameAr", ""), s.get("school", ""), s.get("bio", "")]).lower()
            if ql in hay or (len(qa) >= 3 and qa in normalize_arabic(s.get("nameAr", ""))):
                out.append({
                    "id": _src_id("scholar_local", s["id"]),
                    "sourceType": "Classical Biography",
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
        return out


def search_quran_com(query: str, local_store: LocalCanonicalStore, size: int = 5) -> list[dict]:
    url = f"https://api.quran.com/api/v4/search?q={urllib.parse.quote(query)}&size={size}&language=en"
    data = _http_get_json(url)
    results = []
    for item in (data.get("search") or {}).get("results", []):
        vkey = item.get("verse_key", "")
        if not vkey:
            continue
        # STRICT AUTHENTICITY RULE: Always pull canonical Arabic from verbatim Tanzil when available!
        ar = local_store.ayahs.get(vkey, item.get("text", ""))
        tr_list = item.get("translations") or []
        en_tr = strip_html(tr_list[0].get("text", ""), 500) if tr_list else local_store.pickthall.get(vkey, "")
        snum = int(vkey.split(":")[0]) if ":" in vkey else 1
        results.append({
            "id": _src_id("quran_com", vkey),
            "sourceType": "Primary Scripture (Quran)",
            "connector": "quran_com_v4",
            "title": f"Quran {vkey} ({local_store.surah_names.get(snum, '')})",
            "author": "Tanzil v1.1 (verified via Quran.com v4 search)",
            "year": "Canonical",
            "reference": f"Quran {vkey}",
            "url": f"https://quran.com/{vkey.replace(':', '/')}",
            "licenseNote": "Canonical Arabic from Tanzil CC BY 3.0; verify translation attribution",
            "verificationStatus": "verified" if vkey in local_store.ayahs else "pending",
            "excerpt": sanitize_untrusted_text(f"{ar}\n\n{en_tr}", 900),
            "arabicOriginal": ar,
            "isPrimary": True,
        })
    return results


def search_internet_archive(query: str, rows: int = 5) -> list[dict]:
    q = f"({query}) AND mediatype:texts"
    url = (
        "https://archive.org/advancedsearch.php?q="
        + urllib.parse.quote(q)
        + "&fl[]=identifier,title,creator,year,licenseurl,description&rows="
        + str(rows)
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
        creator = d.get("creator", "")
        if isinstance(creator, list):
            creator = ", ".join(str(x) for x in creator[:3])
        lic = d.get("licenseurl") or "Verify per-item copyright/public-domain status before redistribution"
        out.append({
            "id": _src_id("ia", ident),
            "sourceType": "Digital Archive / Book",
            "connector": "internet_archive",
            "title": sanitize_untrusted_text(str(d.get("title", ident)), 180),
            "author": sanitize_untrusted_text(str(creator or "Unknown / Check archive record"), 140),
            "year": str(d.get("year", "")),
            "reference": f"archive.org/details/{ident}",
            "url": f"https://archive.org/details/{ident}",
            "licenseNote": str(lic),
            "verificationStatus": "reviewed",
            "excerpt": sanitize_untrusted_text(str(desc), 700) or "Digitized text catalogue record on Internet Archive. Inspect original edition & chain reliability before citing.",
            "isPrimary": False,
        })
    return out


def search_openlibrary(query: str, limit: int = 4) -> list[dict]:
    url = f"https://openlibrary.org/search.json?q={urllib.parse.quote(query)}&limit={limit}"
    data = _http_get_json(url)
    out = []
    for d in data.get("docs", []):
        key = d.get("key", "")
        if not key:
            continue
        authors = ", ".join((d.get("author_name") or [])[:3]) or "Unspecified"
        pub_year = str(d.get("first_publish_year", ""))
        out.append({
            "id": _src_id("ol", key),
            "sourceType": "Book Bibliography",
            "connector": "openlibrary",
            "title": sanitize_untrusted_text(str(d.get("title", "")), 180),
            "author": sanitize_untrusted_text(authors, 140),
            "year": pub_year,
            "reference": f"Open Library {key}",
            "url": f"https://openlibrary.org{key}",
            "licenseNote": "CC0 bibliographic metadata — full book may be copyrighted",
            "verificationStatus": "reviewed",
            "excerpt": f"Published {pub_year or 'date unspecified'}. Editions indexed: {d.get('edition_count', '?')}. Use for bibliographic discovery & cross-checking.",
            "isPrimary": False,
        })
    return out


def search_crossref(query: str, rows: int = 5) -> list[dict]:
    url = f"https://api.crossref.org/works?query={urllib.parse.quote(query)}&rows={rows}"
    data = _http_get_json(url)
    items = (data.get("message") or {}).get("items", [])
    out = []
    for it in items:
        doi = it.get("DOI", "")
        titles = it.get("title") or []
        title = titles[0] if titles else doi
        authors_list = it.get("author") or []
        authors = ", ".join(f"{a.get('given','')} {a.get('family','')}".strip() for a in authors_list[:3]) or "Author unspecified"
        issued = ((it.get("issued") or {}).get("date-parts") or [[None]])[0]
        year = str(issued[0]) if issued and issued[0] else ""
        container = (it.get("container-title") or [""])[0]
        abstract = sanitize_untrusted_text(it.get("abstract", ""), 700)
        out.append({
            "id": _src_id("crossref", doi or title),
            "sourceType": "Academic Paper",
            "connector": "crossref",
            "title": sanitize_untrusted_text(title, 200),
            "author": sanitize_untrusted_text(authors, 160),
            "year": year,
            "reference": f"{container} • DOI: {doi}".strip(" •"),
            "url": f"https://doi.org/{doi}" if doi else it.get("URL", ""),
            "licenseNote": "DOI bibliographic metadata — full text may require institutional access",
            "verificationStatus": "reviewed",
            "excerpt": abstract or f"Peer-reviewed / academic work indexed via Crossref ({container or 'venue unspecified'}, {year or 'n.d.'}).",
            "isPrimary": False,
        })
    return out


def search_wikidata_disambiguation(query: str, limit: int = 5) -> list[dict]:
    url = (
        "https://www.wikidata.org/w/api.php?action=wbsearchentities&search="
        + urllib.parse.quote(query)
        + f"&language=en&format=json&limit={limit}"
    )
    data = _http_get_json(url)
    out = []
    for item in data.get("search", []):
        qid = item.get("id", "")
        label = item.get("label", "")
        desc = item.get("description", "")
        if not qid:
            continue
        out.append({
            "id": _src_id("wikidata", qid),
            "sourceType": "Entity Disambiguation",
            "connector": "wikidata",
            "title": f"{label} ({qid})",
            "author": "Wikidata Structured Knowledge Base",
            "year": "",
            "reference": f"Wikidata {qid}",
            "url": f"https://www.wikidata.org/wiki/{qid}",
            "licenseNote": "CC0 structured entity metadata",
            "verificationStatus": "reviewed",
            "excerpt": sanitize_untrusted_text(desc or "Entity entry — check primary historical sources for dates & claims.", 400),
            "isPrimary": False,
        })
    return out


def search_wikipedia_rest(query: str, lang: str = "en", limit: int = 3) -> list[dict]:
    """Uses OpenSearch + cached REST summary (avoids CirrusSearch busy errors)."""
    os_url = f"https://{lang}.wikipedia.org/w/api.php?action=opensearch&search={urllib.parse.quote(query)}&limit={limit}&format=json"
    os_data = _http_get_json(os_url)
    titles = os_data[1] if isinstance(os_data, list) and len(os_data) >= 2 else []
    out = []
    for title in titles[:limit]:
        slug = urllib.parse.quote(title.replace(" ", "_"))
        sum_url = f"https://{lang}.wikipedia.org/api/rest_v1/page/summary/{slug}"
        try:
            s = _http_get_json(sum_url, timeout=8)
            extract = sanitize_untrusted_text(s.get("extract", ""), 900)
            page_url = ((s.get("content_urls") or {}).get("desktop") or {}).get("page", f"https://{lang}.wikipedia.org/wiki/{slug}")
            if not extract:
                continue
            out.append({
                "id": _src_id(f"wiki_{lang}", title),
                "sourceType": "Secondary Encyclopedia",
                "connector": "wikipedia_rest",
                "title": f"{s.get('title', title)} ({lang.upper()} Wikipedia)",
                "author": "Wikipedia Contributors (Secondary — verify against primary sources)",
                "year": "Living article",
                "reference": f"Wikipedia ({lang.upper()}): {s.get('title', title)}",
                "url": page_url,
                "licenseNote": "CC BY-SA 4.0 (Secondary encyclopedia — never primary scripture)",
                "verificationStatus": "pending" if s.get("type") == "disambiguation" else "reviewed",
                "isDisambiguation": s.get("type") == "disambiguation",
                "excerpt": extract,
                "isPrimary": False,
            })
        except Exception:
            continue
    return out


def search_tavily_web(query: str, max_results: int = 5) -> tuple[list[dict], str]:
    if not TAVILY_API_KEY:
        return [], "missing_credentials"
    data = _http_post_json(
        "https://api.tavily.com/search",
        {"api_key": TAVILY_API_KEY, "query": query, "search_depth": "advanced", "max_results": max_results},
    )
    out = []
    for r in data.get("results", []):
        url = r.get("url", "")
        out.append({
            "id": _src_id("tavily", url),
            "sourceType": "Web Search",
            "connector": "tavily_web",
            "title": sanitize_untrusted_text(r.get("title", url), 180),
            "author": urllib.parse.urlparse(url).netloc,
            "year": "",
            "reference": url,
            "url": url,
            "licenseNote": "External web source — verify copyright & scholarly reliability",
            "verificationStatus": "pending",
            "excerpt": sanitize_untrusted_text(r.get("content", ""), 700),
            "isPrimary": False,
        })
    return out, "ok"


def search_brave_web(query: str, count: int = 5) -> tuple[list[dict], str]:
    if not BRAVE_SEARCH_API_KEY:
        return [], "missing_credentials"
    url = f"https://api.search.brave.com/res/v1/web/search?q={urllib.parse.quote(query)}&count={count}"
    data = _http_get_json(url, headers={"X-Subscription-Token": BRAVE_SEARCH_API_KEY})
    out = []
    for r in (data.get("web") or {}).get("results", []):
        rurl = r.get("url", "")
        out.append({
            "id": _src_id("brave", rurl),
            "sourceType": "Web Search",
            "connector": "brave_web",
            "title": sanitize_untrusted_text(r.get("title", rurl), 180),
            "author": urllib.parse.urlparse(rurl).netloc,
            "year": "",
            "reference": rurl,
            "url": rurl,
            "licenseNote": "External web source — verify copyright & scholarly reliability",
            "verificationStatus": "pending",
            "excerpt": sanitize_untrusted_text(r.get("description", ""), 700),
            "isPrimary": False,
        })
    return out, "ok"


def search_google_books(query: str, max_results: int = 4) -> tuple[list[dict], str]:
    if not GOOGLE_BOOKS_API_KEY:
        return [], "missing_credentials"
    url = f"https://www.googleapis.com/books/v1/volumes?q={urllib.parse.quote(query)}&maxResults={max_results}&key={GOOGLE_BOOKS_API_KEY}"
    data = _http_get_json(url)
    out = []
    for it in data.get("items", []):
        info = it.get("volumeInfo", {})
        authors = ", ".join((info.get("authors") or [])[:3]) or "Unspecified"
        link = info.get("infoLink", "")
        out.append({
            "id": _src_id("gbooks", it.get("id", link)),
            "sourceType": "Book Bibliography",
            "connector": "google_books",
            "title": sanitize_untrusted_text(info.get("title", ""), 180),
            "author": sanitize_untrusted_text(authors, 140),
            "year": str(info.get("publishedDate", ""))[:4],
            "reference": info.get("publisher", "Google Books"),
            "url": link,
            "licenseNote": "Verify Google Books copyright; metadata/link only",
            "verificationStatus": "reviewed",
            "excerpt": sanitize_untrusted_text(info.get("description", ""), 600),
            "isPrimary": False,
        })
    return out, "ok"
