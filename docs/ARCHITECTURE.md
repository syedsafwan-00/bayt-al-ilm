# BAYT AL-ILM (بيت العلم) — Architecture & Backend Guide

**House of Knowledge • A World of Knowledge**

## 1. Platform Structure
BAYT AL-ILM is built with **Flutter 3.50 / Dart 3.14**, targeting **Android (native APK)** as the primary platform while sharing 100% of business logic, data models, multilingual typography, and responsive UI with **Web** and **iOS**.

```
bayt_al_ilm/
├── android/                        # Native Android project (icons, RTL, permissions, Gradle)
├── assets/
│   ├── data/
│   │   ├── quran_uthmani.txt       # Verbatim Tanzil Project v1.1 (CC BY 3.0, 6,236 ayahs)
│   │   ├── quran_meta.json         # 114 Surahs, 30 Juz, 15 Sajdahs
│   │   ├── translations/*.json.gz  # 12 full 6,236-ayah translations (offline)
│   │   ├── wbw_starter.json.gz     # Verified Word-by-Word starter (Surahs 1, 103–114)
│   │   ├── tafsir/*.json.gz        # Ibn Kathir (EN/AR), Jalalayn (EN/AR), Sa'di (AR)
│   │   ├── hadith/*.json.gz        # 10 verified collections (Nawawi/Dehlawi/Qudsi complete + previews)
│   │   ├── scholars.json           # 16 classical scholars + lineage + works catalogue
│   │   ├── schools_differences.json# Hanafi/Maliki/Shafi'i/Hanbali comparative overview
│   │   ├── comparative_scriptures.json # 7 world traditions with neutral academic context
│   │   ├── arabic_learning.json    # 28 letters + 12 triliteral Quranic roots
│   │   └── manifest.json           # SHA-256 provenance manifest & 32 automated checks
│   ├── fonts/                      # Offline OFL fonts (Amiri, Noto Nastaliq Urdu, Devanagari, Bengali, Inter)
│   └── images/                     # Brand logo & geometric splash background
├── lib/
│   ├── l10n/app_languages.dart     # 13-language independent registry
│   ├── models/                     # Provenance, Quran, Hadith, Library, Learning models
│   ├── providers/app_state.dart    # State, independent language prefs, active timer, Hifz, reports
│   ├── services/                   # SQLite DB, ContentRepository, Search, Audio, Downloads, Prayer/Qibla, Hijri, Bayt AI
│   ├── theme/bayt_theme.dart       # Light & Dark themes (Emerald, Forest, Antique Gold, Ivory)
│   ├── widgets/bayt_patterns.dart  # Khatam pattern painter, StatusBadge, charts, report modal
│   └── screens/                    # All 19 functional screens
└── scripts/
    └── import_and_validate.py      # Reproducible dataset import & SHA-256 validation pipeline
```

## 2. Relational Database Schema (`lib/services/db_service.dart`)
- `bookmarks` (indexed on `item_type, item_ref`)
- `notes` (private personal study notes)
- `reading_sessions` (indexed on `date_iso`, active reading seconds, items read)
- `memorization` (Hifz status & revision count per Surah)
- `correction_reports` (editorial error reporting workflow)
- `audit_log` (immutable provenance & editorial change history)
- `kv_cache` (offline storage for dynamically fetched WBW, Tafsir, and full Hadith downloads)

## 3. Scaling to Production Cloud Backend (Optional)
All personal features operate completely offline in **Guest Mode**. To attach cloud accounts, cross-device sync, a live editorial CMS, and server-side RAG for Bayt AI:
1. Implement `RemoteAiResearchClient` (`lib/services/ai_research_service.dart`) against an authenticated backend endpoint holding LLM API keys **server-side only** (never in client code).
2. Add an authenticated sync adapter (`AuthService` / `SyncService`) mirroring `bookmarks`, `notes`, `reading_sessions`, and `memorization` via encrypted HTTPS.
3. Host licensed Tafsir/translation packs, verified Kashmiri editions, and licensed audio archives on a CDN with SHA-256 manifests read by `DownloadManager`.
4. Add qualified human scholarly reviewers to advance `pending` records (e.g., `schools_differences.json`) to `reviewed`/`verified`.

## 4. Reproducible Data Pipeline
```bash
python3 scripts/import_and_validate.py
```
Re-downloads verbatim Tanzil Uthmani v1.1, verifies exact 114/6,236 counts and copyright preservation, validates all 12 translations, refreshes `manifest.json`, and fails non-zero on any mismatch.
