import '../models/provenance.dart';
import 'content_repository.dart';

class SearchHit {
  final String domain; // Quran, Hadith, Scholar, Comparative, Arabic Root, School
  final String title;
  final String originalText;
  final String translation;
  final String sourceLabel;
  final String reference;
  final ContentStatus status;
  final int? surah;
  final int? ayah;
  final String? collectionId;
  final String? scholarId;
  final String? topicId;

  SearchHit({
    required this.domain,
    required this.title,
    required this.originalText,
    required this.translation,
    required this.sourceLabel,
    required this.reference,
    required this.status,
    this.surah,
    this.ayah,
    this.collectionId,
    this.scholarId,
    this.topicId,
  });
}

class SearchService {
  static final RegExp _arabicDiacritics = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

  /// Normalises Arabic text strictly for search matching — never modifies displayed canonical script!
  static String normalizeArabic(String input) {
    return input
        .replaceAll(_arabicDiacritics, '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .toLowerCase()
        .trim();
  }

  static List<SearchHit> searchAll(
    String rawQuery, {
    String? domainFilter,
    String translationId = 'eng_pickthall',
    int maxResults = 60,
  }) {
    final q = rawQuery.trim();
    if (q.isEmpty) return [];
    final qLower = q.toLowerCase();
    final qAr = normalizeArabic(q);
    final repo = ContentRepository.instance;
    final hits = <SearchHit>[];

    // 0. Research Topics (multilingual curated dossiers: Badr, Uhud, Hudaybiyyah, Seerah, etc.)
    if (domainFilter == null || domainFilter == 'Topics') {
      for (final t in repo.researchTopics) {
        final match = t.title.toLowerCase().contains(qLower) ||
            (qAr.length >= 2 && SearchService.normalizeArabic(t.titleAr).contains(qAr)) ||
            t.aliases.any((a) => a.toLowerCase().contains(qLower) || (qAr.length >= 2 && SearchService.normalizeArabic(a).contains(qAr)));
        if (match) {
          hits.add(SearchHit(
            domain: 'Topics',
            title: t.title,
            originalText: t.titleAr,
            translation: t.quickOverview,
            sourceLabel: '${t.category} • ${t.quranRefs.length} Quran refs • ${t.references.length} sources',
            reference: t.dateSummary,
            status: ContentStatus.fromString(t.verificationStatus),
            topicId: t.id,
          ));
        }
      }
    }

    // Direct Quran reference search e.g. "2:255" or "112:1"
    final refMatch = RegExp(r'^(\d{1,3})\s*[:\-]\s*(\d{1,3})$').firstMatch(q);
    if (refMatch != null && (domainFilter == null || domainFilter == 'Quran')) {
      final sNum = int.tryParse(refMatch.group(1)!);
      final aNum = int.tryParse(refMatch.group(2)!);
      if (sNum != null && aNum != null && sNum >= 1 && sNum <= 114) {
        final ayahs = repo.ayahsForSurah(sNum);
        final found = ayahs.where((a) => a.number == aNum).firstOrNull;
        if (found != null) {
          final surah = repo.surahByNumber(sNum);
          final tr = repo.getLoadedTranslation(translationId);
          hits.add(SearchHit(
            domain: 'Quran',
            title: '${surah.englishName} $sNum:$aNum',
            originalText: found.textUthmani,
            translation: tr?.verses[found.key] ?? '',
            sourceLabel: 'Tanzil Uthmani v1.1${tr != null ? ' • ${tr.meta.translator}' : ''}',
            reference: 'Quran $sNum:$aNum',
            status: ContentStatus.verified,
            surah: sNum,
            ayah: aNum,
          ));
        }
      }
    }

    // 1. Quran (Arabic + active translation + Surah names)
    if (domainFilter == null || domainFilter == 'Quran') {
      final tr = repo.getLoadedTranslation(translationId);
      int quranHits = 0;
      for (final s in repo.surahs) {
        if (s.englishName.toLowerCase().contains(qLower) ||
            s.englishTranslation.toLowerCase().contains(qLower) ||
            normalizeArabic(s.nameAr).contains(qAr)) {
          hits.add(SearchHit(
            domain: 'Quran',
            title: 'Surah ${s.number}: ${s.englishName} (${s.englishTranslation})',
            originalText: s.nameAr,
            translation: '${s.revelationType} • ${s.ayahCount} Ayahs',
            sourceLabel: 'Tanzil Uthmani v1.1 / alquran.cloud meta',
            reference: 'Surah ${s.number}',
            status: ContentStatus.verified,
            surah: s.number,
            ayah: 1,
          ));
          quranHits++;
        }
      }
      for (final ayah in repo.allAyahs) {
        if (quranHits >= 25) break;
        final trText = tr?.verses[ayah.key] ?? '';
        final matchTr = trText.toLowerCase().contains(qLower);
        final matchAr = qAr.length >= 2 && normalizeArabic(ayah.textUthmani).contains(qAr);
        if (matchTr || matchAr) {
          final surah = repo.surahByNumber(ayah.surah);
          hits.add(SearchHit(
            domain: 'Quran',
            title: '${surah.englishName} ${ayah.key}',
            originalText: ayah.textUthmani,
            translation: trText,
            sourceLabel: 'Tanzil Uthmani v1.1${tr != null ? ' • ${tr.meta.translator}' : ''}',
            reference: 'Quran ${ayah.key}',
            status: ContentStatus.verified,
            surah: ayah.surah,
            ayah: ayah.number,
          ));
          quranHits++;
        }
      }
    }

    // 2. Hadith
    if (domainFilter == null || domainFilter == 'Hadith') {
      int hHits = 0;
      for (final col in repo.hadithCollections) {
        for (final h in col.hadiths) {
          if (hHits >= 18) break;
          final matchEn = h.textEn.toLowerCase().contains(qLower);
          final matchAr = qAr.length >= 2 && normalizeArabic(h.textAr).contains(qAr);
          final matchNum = '${h.hadithNumber}' == q;
          if (matchEn || matchAr || matchNum) {
            final gSummary = h.grades.isNotEmpty ? ' • ${h.grades.first.scholar}: ${h.grades.first.grade}' : '';
            hits.add(SearchHit(
              domain: 'Hadith',
              title: '${col.nameEn} #${h.hadithNumber}',
              originalText: h.textAr,
              translation: h.textEn,
              sourceLabel: '${col.compiler}$gSummary',
              reference: '${col.nameEn}, Book ${h.book}, #${h.hadithNumber}',
              status: ContentStatus.fromString(col.verificationStatus),
              collectionId: col.id,
            ));
            hHits++;
          }
        }
      }
    }

    // 3. Scholars
    if (domainFilter == null || domainFilter == 'Scholar') {
      for (final s in repo.scholars) {
        if (s.nameEn.toLowerCase().contains(qLower) ||
            normalizeArabic(s.nameAr).contains(qAr) ||
            s.bio.toLowerCase().contains(qLower) ||
            s.school.toLowerCase().contains(qLower) ||
            s.disciplines.any((d) => d.toLowerCase().contains(qLower)) ||
            s.works.any((w) => w.title.toLowerCase().contains(qLower))) {
          hits.add(SearchHit(
            domain: 'Scholar',
            title: s.nameEn,
            originalText: s.nameAr,
            translation: '${s.birthHijri}–${s.deathHijri} (${s.birthCe}–${s.deathCe}) • ${s.school} • ${s.region}',
            sourceLabel: 'Historical Biographical Catalogue',
            reference: 'Scholar: ${s.id}',
            status: ContentStatus.fromString(s.verificationStatus),
            scholarId: s.id,
          ));
        }
      }
    }

    // 4. Comparative Scriptures
    if (domainFilter == null || domainFilter == 'Comparative') {
      for (final t in repo.comparativeTraditions) {
        for (final tx in t.texts) {
          if (t.name.toLowerCase().contains(qLower) ||
              tx.title.toLowerCase().contains(qLower) ||
              tx.academicContext.toLowerCase().contains(qLower) ||
              tx.originalLanguage.toLowerCase().contains(qLower)) {
            hits.add(SearchHit(
              domain: 'Comparative',
              title: '${t.name}: ${tx.title}',
              originalText: t.nameAr,
              translation: '${tx.originalLanguage} • ${tx.period}',
              sourceLabel: tx.archiveName,
              reference: tx.title,
              status: ContentStatus.fromString(tx.status),
            ));
          }
        }
      }
    }

    // 5. Arabic Roots
    if (domainFilter == null || domainFilter == 'Arabic Root') {
      for (final r in repo.arabicRoots) {
        if (r.root.contains(q) ||
            r.translit.toLowerCase().contains(qLower) ||
            r.coreMeaning.toLowerCase().contains(qLower) ||
            r.examples.any((ex) => ex.toLowerCase().contains(qLower) || normalizeArabic(ex).contains(qAr))) {
          hits.add(SearchHit(
            domain: 'Arabic Root',
            title: 'Root ${r.root} (${r.translit})',
            originalText: r.examples.join('  •  '),
            translation: r.coreMeaning,
            sourceLabel: 'Classical Arabic Triliteral Lexicon',
            reference: 'Quran refs: ${r.quranRef}',
            status: ContentStatus.reviewed,
          ));
        }
      }
    }

    return hits.take(maxResults).toList();
  }
}
