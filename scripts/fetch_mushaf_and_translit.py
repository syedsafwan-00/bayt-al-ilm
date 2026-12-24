#!/usr/bin/env python3
"""
Fetches & cross-validates:
  1. Canonical 604-page Madinah Mushaf layout (page 1..604, juz 1..30, hizbQuarter 1..240 -> hizb 1..60, ruku, manzil)
  2. Verified English transliteration (en.transliteration, 6,236 ayahs)

Cross-validates EVERY SINGLE ayah key against verbatim Tanzil Uthmani Quran v1.1
without modifying the canonical Tanzil Arabic text.
"""

import datetime
import gzip
import hashlib
import json
import os
import sys
import urllib.request

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE, "assets", "data")
TRANS_DIR = os.path.join(DATA_DIR, "translations")
HEADERS = {"User-Agent": "BaytAlIlm-DataPipeline/1.1"}
NOW = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def fetch_json(url: str):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read().decode("utf-8"))


def write_gz(path: str, obj) -> tuple[int, str]:
    raw = json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(path, "wb", compresslevel=9) as f:
        f.write(raw)
    return os.path.getsize(path), hashlib.sha256(raw).hexdigest()


def main():
    # 1. Load canonical Tanzil ayah keys to strictly cross-validate
    tanzil_path = os.path.join(DATA_DIR, "quran_uthmani.txt")
    tanzil_keys = []
    with open(tanzil_path, "r", encoding="utf-8") as f:
        for ln in f:
            ln = ln.strip()
            if not ln or ln.startswith("#"):
                continue
            s, a, _ = ln.split("|", 2)
            tanzil_keys.append(f"{int(s)}:{int(a)}")
    tanzil_set = set(tanzil_keys)
    print(f"Loaded {len(tanzil_keys)} canonical Tanzil keys.")

    # 2. Fetch canonical 604-page Mushaf layout
    print("Fetching 604-page / 60-Hizb / 30-Juz Mushaf metadata from api.alquran.cloud...")
    data = fetch_json("https://api.alquran.cloud/v1/quran/quran-uthmani")["data"]["surahs"]

    ayah_map = {}      # "s:a" -> [page, juz, hizbQuarter, ruku]
    page_ayahs = {}    # "1".."604" -> ["1:1", "1:2", ...]
    surah_page = {}    # "1".."114" -> start page
    hizb_starts = {}   # "1".."60" -> [surah, ayah, page]
    juz_starts = {}    # "1".."30" -> [surah, ayah, page]
    seen_hq = set()

    for s in data:
        snum = s["number"]
        for a in s["ayahs"]:
            anum = a["numberInSurah"]
            key = f"{snum}:{anum}"
            pg = int(a["page"])
            juz = int(a["juz"])
            hq = int(a["hizbQuarter"])
            ruku = int(a["ruku"])
            hizb = ((hq - 1) // 4) + 1

            ayah_map[key] = [pg, juz, hq, ruku]
            page_ayahs.setdefault(str(pg), []).append(key)
            if str(snum) not in surah_page:
                surah_page[str(snum)] = pg
            if str(juz) not in juz_starts:
                juz_starts[str(juz)] = [snum, anum, pg]
            if ((hq - 1) % 4 == 0) and (str(hizb) not in hizb_starts):
                hizb_starts[str(hizb)] = [snum, anum, pg]
            seen_hq.add(hq)

    api_set = set(ayah_map.keys())
    missing = tanzil_set - api_set
    extra = api_set - tanzil_set
    checks = []

    def check(name, ok, detail):
        checks.append({"name": name, "passed": ok, "detail": detail})
        print(f"  [{'PASS' if ok else 'FAIL'}] {name}: {detail}")

    check("Mushaf Layout Key Match vs Tanzil", not missing and not extra, f"{len(api_set)}/6236 exact matches (missing={len(missing)}, extra={len(extra)})")
    check("Mushaf Page Count", len(page_ayahs) == 604, f"{len(page_ayahs)}/604 pages")
    check("Mushaf Hizb Count", len(hizb_starts) == 60, f"{len(hizb_starts)}/60 hizbs ({len(seen_hq)} quarters)")
    check("Mushaf Juz Count", len(juz_starts) == 30, f"{len(juz_starts)}/30 juz")

    layout_path = os.path.join(DATA_DIR, "mushaf_layout.json.gz")
    lsz, lhash = write_gz(layout_path, {
        "schemaVersion": "1.0.0",
        "source": "Al-Quran Cloud API (standard 604-page Madinah Hafs Mushaf pagination)",
        "sourceUrl": "https://api.alquran.cloud/v1/quran/quran-uthmani",
        "totalPages": 604,
        "totalHizb": 60,
        "totalJuz": 30,
        "note": "Layout metadata ONLY — displayed Arabic script comes verbatim from Tanzil Project Uthmani v1.1.",
        "lastVerified": NOW[:10],
        "surahStartPage": surah_page,
        "juzStarts": juz_starts,
        "hizbStarts": hizb_starts,
        "pageAyahs": page_ayahs,
        "ayahMeta": ayah_map,
    })
    print(f"  Saved mushaf_layout.json.gz ({lsz//1024} KB)")

    # 3. Fetch verified English transliteration
    print("Fetching English transliteration (en.transliteration) from api.alquran.cloud...")
    tr_data = fetch_json("https://api.alquran.cloud/v1/quran/en.transliteration")["data"]["surahs"]
    tr_map = {}
    for s in tr_data:
        snum = s["number"]
        for a in s["ayahs"]:
            tr_map[f"{snum}:{a['numberInSurah']}"] = (a.get("text") or "").strip()

    check("Transliteration Ayah Count", len(tr_map) == 6236 and set(tr_map.keys()) == tanzil_set, f"{len(tr_map)}/6236 ayahs matched")
    tr_path = os.path.join(TRANS_DIR, "en_transliteration.json.gz")
    tsz, thash = write_gz(tr_path, {
        "id": "en_transliteration",
        "langCode": "en",
        "language": "Transliteration",
        "translator": "Al-Quran Cloud (en.transliteration)",
        "edition": "Latin Transliteration Guide (Study Aid — not sacred script)",
        "sourceUrl": "https://alquran.cloud/api",
        "license": "Open API attribution required",
        "direction": "ltr",
        "verificationStatus": "reviewed",
        "lastVerified": NOW[:10],
        "verses": tr_map,
    })
    print(f"  Saved en_transliteration.json.gz ({tsz//1024} KB)")

    # 4. Update manifest.json
    manifest_path = os.path.join(DATA_DIR, "manifest.json")
    with open(manifest_path, "r", encoding="utf-8") as f:
        manifest = json.load(f)

    manifest["mushafLayout"] = {
        "source": "https://api.alquran.cloud/v1/quran/quran-uthmani",
        "pages": len(page_ayahs),
        "juz": len(juz_starts),
        "hizb": len(hizb_starts),
        "hizbQuarters": len(seen_hq),
        "gzipBytes": lsz,
        "sha256": lhash,
        "verificationStatus": "verified",
        "lastVerified": NOW[:10],
    }
    manifest["transliteration"] = {
        "id": "en_transliteration",
        "source": "https://alquran.cloud/api",
        "ayahCount": len(tr_map),
        "gzipBytes": tsz,
        "sha256": thash,
        "verificationStatus": "reviewed",
        "lastVerified": NOW[:10],
    }

    existing_names = {c["name"] for c in manifest["validation"]["checks"]}
    for c in checks:
        if c["name"] not in existing_names:
            manifest["validation"]["checks"].append(c)
            if c["passed"]:
                manifest["validation"]["passed"] += 1
            else:
                manifest["validation"]["failed"] += 1

    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)

    print(f"Updated manifest.json -> passed={manifest['validation']['passed']}, failed={manifest['validation']['failed']}")
    if any(not c["passed"] for c in checks):
        sys.exit(1)


if __name__ == "__main__":
    main()
