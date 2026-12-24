import '../models/research_models.dart';
import 'content_repository.dart';
import 'search_service.dart';

/// Intelligent, source-grounded Islamic topic research engine.
/// 1. Matches curated scholarly dossiers across English, Arabic, Urdu, Hindi, and transliterations.
/// 2. For any custom topic outside the curated list, builds a strictly grounded dynamic dossier
///    from ONLY verified local records (Quran, Hadith, Scholars, Fiqh, Comparative, Roots).
/// 3. Explicitly labels missing or unverified sections instead of inventing content.
class TopicResearchService {
  static List<ResearchTopic> searchCurated(String query) {
    final repo = ContentRepository.instance;
    final q = query.trim();
    if (q.isEmpty) return repo.researchTopics;
    final qLower = q.toLowerCase();
    final qAr = SearchService.normalizeArabic(q);

    return repo.researchTopics.where((t) {
      if (t.title.toLowerCase().contains(qLower)) return true;
      if (SearchService.normalizeArabic(t.titleAr).contains(qAr) && qAr.length >= 2) return true;
      if (t.category.toLowerCase().contains(qLower)) return true;
      if (t.aliases.any((a) => a.toLowerCase().contains(qLower) || (qAr.length >= 2 && SearchService.normalizeArabic(a).contains(qAr)))) {
        return true;
      }
      if (t.overview.toLowerCase().contains(qLower)) return true;
      return false;
    }).toList();
  }

  /// Resolves a query into either a matched curated ResearchTopic or a strictly grounded dynamic dossier.
  static ResearchTopic explore(String rawQuery, {String translationId = 'eng_pickthall'}) {
    final q = rawQuery.trim();
    final curated = searchCurated(q);
    if (curated.isNotEmpty) return curated.first;

    // Grounded dynamic dossier built strictly from verified local assets
    final hits = SearchService.searchAll(q, translationId: translationId, maxResults: 24);
    final quranHits = hits.where((h) => h.domain == 'Quran' && h.surah != null && h.ayah != null).take(8).toList();
    final hadithHits = hits.where((h) => h.domain == 'Hadith').take(6).toList();
    final scholarHits = hits.where((h) => h.domain == 'Scholar').take(5).toList();
    final rootHits = hits.where((h) => h.domain == 'Arabic Root').take(3).toList();

    final hasEvidence = hits.isNotEmpty;
    return ResearchTopic(
      id: 'dynamic_${q.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}',
      title: q.isEmpty ? 'Explore a Topic' : q,
      titleAr: 'بحث موثّق في المصادر',
      aliases: const [],
      category: 'Grounded Library Research',
      verificationStatus: hasEvidence ? 'reviewed' : 'unavailable',
      dateSummary: 'Dynamic local retrieval',
      quickOverview: hasEvidence
          ? 'Found ${hits.length} verified/reviewed record(s) in your offline library related to "$q" '
              '(${quranHits.length} Quran, ${hadithHits.length} Hadith, ${scholarHits.length} Scholars, ${rootHits.length} Arabic Roots). '
              'No curated historical dossier exists for this exact query yet, so Bayt al-Ilm displays ONLY verified retrieved sources below.'
          : 'No verified sources found in the offline library for "$q". '
              'In strict compliance with our Authenticity Policy, Bayt al-Ilm refuses to fabricate verses, Hadith, biographies, or historical timelines.',
      overview: hasEvidence
          ? 'This research brief was assembled strictly through local retrieval across verified bundled datasets — without generative speculation.'
          : 'Insufficient verified material exists locally for "$q". Try one of the curated topics (e.g. Battle of Badr, Battle of Uhud, Treaty of Hudaybiyyah, Life of Prophet Muhammad ﷺ, Rightly Guided Caliphs, Compilation of the Quran, Islamic Jurisprudence, Hadith Preservation) or download full Hadith collections.',
      historicalBackground: 'Not yet covered by a curated historical dossier. Bayt al-Ilm does not auto-generate historical narratives without verified citations.',
      timeline: const [],
      keyFigures: scholarHits
          .map((s) => KeyFigure(name: s.title, role: s.translation))
          .toList(),
      causesAndCircumstances: 'No curated causal narrative bundled for this custom topic. Verify against primary historical works before concluding.',
      chronologicalEvents: 'Unverified — Bayt al-Ilm will not invent chronological events.',
      quranRefs: quranHits
          .map((h) => TopicQuranRef(ref: '${h.surah}:${h.ayah}', context: h.translation))
          .toList(),
      hadithRefs: hadithHits
          .map((h) => TopicHadithRef(
                collection: h.title,
                reference: h.reference,
                grading: h.sourceLabel,
                note: h.translation.length > 220 ? '${h.translation.substring(0, 220)}...' : h.translation,
              ))
          .toList(),
      tafsirRefs: quranHits.isNotEmpty
          ? [TopicTafsirRef(work: 'Available Tafsir Works', target: quranHits.first.reference, note: 'Open the verse in Study Mode to inspect linked Ibn Kathir / Jalalayn / Sa\'di commentary.')]
          : const [],
      scholarlyPerspectives: 'Refer directly to the retrieved scholar biographies and comparative schools section rather than unverified summaries.',
      disputedPoints: const [
        DisputedPoint(
          issue: 'Incomplete local coverage',
          detail: 'This dynamically retrieved brief only reflects locally bundled sources and is NOT an exhaustive literature review.',
        ),
      ],
      consequences: 'Not available without a reviewed historical dossier.',
      lessons: 'Always consult qualified scholars and primary authenticated sources for nuanced historical or legal questions.',
      references: [
        if (quranHits.isNotEmpty)
          const ReferenceSource(
            title: 'Tanzil Project Uthmani Quran v1.1',
            author: 'Tanzil Project',
            detail: 'Verbatim Arabic scripture (CC BY 3.0)',
            status: 'verified',
          ),
        if (hadithHits.isNotEmpty)
          const ReferenceSource(
            title: 'Bundled Hadith Collections (Sunnah.com structured mirror)',
            author: 'fawazahmed0/hadith-api',
            detail: 'See exact collection and grading per item above',
            status: 'verified',
          ),
      ],
      relatedTopics: const ['badr', 'seerah', 'quran_compilation', 'hadith_preservation'],
      isDynamicGrounded: true,
    );
  }
}
