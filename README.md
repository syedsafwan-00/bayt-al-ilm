# BAYT AL-ILM (بيت العلم)

**House of Knowledge — A World of Knowledge**

A trustworthy, offline-first, multilingual religious knowledge & research platform built with Flutter (native Android project + installable APK, scalable Web and iOS support).

## Download & Install (Android)
- **Latest Release (v1.3.0):** [Download APK from GitHub Releases](https://github.com/syedsafwan-00/bayt-al-ilm/releases/latest)
- **Direct APK Link:** https://github.com/syedsafwan-00/bayt-al-ilm/releases/download/v1.3.0/bayt-al-ilm-v1.3.0.apk

## Highlights
- **Islamic Digital Encyclopedia (`v1.3.0`):** `26` comprehensive 15-field Personality profiles (Prophets, all **Ten Promised Paradise / Ashara Mubashara**, Sahabiyat, Ahl al-Bayt, Caliphs, Commanders, Sultans, Scientists, Historians, Kashmiri heritage) + `16` classical scholars, **17 Islamic History eras + interactive chronological timeline** (incl. Andalusia, Persia, Central Asia, Kashmir), **13 Historical Events**, **16 Classical Books across 12 disciplines**, **Interactive Knowledge Graph**, **Asbab al-Nuzul** (incl. Surah Al-Kahf), **Roman Urdu (`ur_Latn`)** search aliases, **SourceTier A–E**, **9-section navigation drawer**, and **Administrator Content Manager**.
- **BAYT AI — Autonomous Deep Research Engine:** Real multi-source iterative research agent (`backend/bayt_ai/` FastAPI + SQLite FTS5 RAG server AND direct on-device open-API mode!). Queries verbatim Tanzil Uthmani v1.1, Hadith, Quran.com v4, Internet Archive, Open Library, Crossref academic papers, Wikidata disambiguation & Wikipedia EN/AR REST — with live stage progress, follow-up session reuse, Markdown export, zero client-side API keys, and optional server-side LLM (`OpenAI`, `Gemini`, `Anthropic`, `Ollama`/vLLM) + `Tavily`/`Brave`/`Google Books`. See [backend/bayt_ai/README.md](backend/bayt_ai/README.md).
- **Classic Mushaf Reader (604 Pages) & Study Mode:** Dual reading modes preserving exact reading position (`page`/`surah`/`ayah`). Classic Mushaf Mode shows pure verbatim Tanzil Uthmani Arabic only with RTL page-by-page navigation, Surah banners, Arabic-Indic verse markers, Juz/Hizb/Page navigation, full-screen distraction-free toggle, and page bookmarks. Study Mode adds independent toggles for Transliteration (6,236 ayahs), Arabic Root hints, 12 translations, Word-by-Word, and Tafsir.
- **Intelligent Topic Research Engine (`Explore a Topic`):** Source-grounded research across 8 curated dossiers (Battle of Badr, Battle of Uhud, Treaty of Hudaybiyyah, Life of Prophet Muhammad ﷺ, Rightly Guided Caliphs, Compilation of the Quran, Islamic Jurisprudence, Hadith Preservation) + dynamic grounded retrieval for custom topics. 3 reading depths (`Quick Overview`, `Detailed Explanation`, `Deep Research`), 14 structured sections, live clickable Quranic verses, Hadith gradings, explicit separation of disputed reports, and multilingual/transliteration search.
- **Non-Negotiable Authenticity Policy:** Verbatim **Tanzil Uthmani Quran v1.1** (CC BY 3.0 copyright block preserved intact), 37/37 automated validation checks, SHA-256 provenance manifest, 6 transparent verification statuses (`verified`, `reviewed`, `pending`, `disputed`, `unavailable`, `corrected`), in-app correction reporting & editorial audit trail.
- **13-Language Engine:** Independent language selectors across UI, Quran Translation 1, Quran Translation 2 (simultaneous triple display!), Tafsir, and Hadith — with bundled offline OFL fonts (`Amiri`, `Noto Nastaliq Urdu`, `Noto Sans Devanagari`, `Noto Sans Bengali`, `Inter`) and full RTL/LTR support. **Kashmiri** Quran translation is honestly marked `unavailable` pending a verified licensed digital edition.
- **Complete Offline Core (~5.5 MB):** 114 Surahs / 6,236 Ayahs + 12 full Quran translations + Word-by-Word starter (Surahs 1, 103–114) + 5 Tafsir editions starter + 10 Hadith collections (complete Nawawi 40, Dehlawi 40, Qudsi 40 + Book 1 previews of major Six & Muwatta; full collections downloadable) + 16 classical scholars + 4 Sunni schools comparative summary + 7 world scripture traditions + Arabic learning roots/alphabet.
- **Tools & Learning:** Active reading timer, Hifz memorisation tracker, bookmarks, notes, 7-day charts, JSON export & wipe, astronomical prayer times (6 methods, Hanafi/Standard Asr), Qibla great-circle bearing, Hijri calendar, attributed Quran audio recitations, grounded retrieval-only **Bayt AI**, and offline Download Manager.

## Build & Run Commands
```bash
# Install packages
flutter pub get

# Static analysis & automated tests
flutter analyze
flutter test

# Re-run verified dataset pipeline
python3 scripts/import_and_validate.py

# Build Android Release APK
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

## Installing the APK on Android
1. Transfer `build/app/outputs/flutter-apk/app-release.apk` to your Android device.
2. Open the file and allow installation from your file manager/browser if prompted.
3. Launch **BAYT AL-ILM** — guest mode works immediately offline with zero account required.

## Known Limitations & Production Path
- **Kashmiri sacred-text translation:** Awaiting a verified, licensed digital dataset (never fabricated via AI).
- **Full Hadith & Tafsir archives:** Starter/Book 1 packs are pre-bundled offline; full Hadith collections download on demand via Offline Downloads.
- **Scholarly peer review:** `schools_differences.json` is explicitly badged `pending` awaiting specialist scholar sign-off.
- **Cloud sync & live LLM RAG:** Designed with offline-first guest mode and clean interfaces (`RemoteAiResearchClient`, `DbService`) ready for backend attachment without client-side secrets.
