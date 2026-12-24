import 'search_service.dart';

class AiResearchResponse {
  final String query;
  final bool hasSufficientEvidence;
  final String summary;
  final List<SearchHit> citedSources;
  final String disclaimer;

  AiResearchResponse({
    required this.query,
    required this.hasSufficientEvidence,
    required this.summary,
    required this.citedSources,
    this.disclaimer =
        'BAYT AI is a retrieval-first research aid operating strictly on verified sources inside your library. '
        'It is NOT a scholar, mufti, or substitute for qualified religious scholarship. Never treat AI-generated summaries as primary scripture or personal fatwa.',
  });
}

/// Optional interface for connecting a server-side authenticated RAG/LLM backend.
/// No private API keys are ever stored in client code.
abstract class RemoteAiResearchClient {
  Future<AiResearchResponse> query(String userQuestion, List<SearchHit> retrievedContext);
}

/// Grounded local retrieval-only research engine.
/// Strictly NEVER fabricates verses, Hadith, citations, or rulings.
class AiResearchService {
  static AiResearchResponse answer(String question, {String translationId = 'eng_pickthall'}) {
    final cleaned = question.trim();
    if (cleaned.isEmpty) {
      return AiResearchResponse(
        query: question,
        hasSufficientEvidence: false,
        summary: 'Please enter a keyword, topic, Quran reference (e.g. 2:255), Hadith topic, scholar name, or Arabic root.',
        citedSources: [],
      );
    }

    // Extract meaningful search terms to maximise recall without inventing anything
    final hits = SearchService.searchAll(cleaned, translationId: translationId, maxResults: 12);
    if (hits.isEmpty) {
      final stopWords = {'what', 'does', 'the', 'quran', 'say', 'about', 'is', 'in', 'of', 'and', 'to', 'a', 'an', 'for', 'with', 'tell', 'me', 'find', 'show', 'who', 'was', 'explain', 'meaning', 'hadith', 'on'};
      final words = cleaned
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF\s:]'), '')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 3 && !stopWords.contains(w))
          .toList();
      final combined = <String, SearchHit>{};
      for (final w in words.take(3)) {
        for (final h in SearchService.searchAll(w, translationId: translationId, maxResults: 5)) {
          combined['${h.domain}:${h.reference}'] = h;
        }
      }
      if (combined.isNotEmpty) {
        final list = combined.values.toList();
        return AiResearchResponse(
          query: cleaned,
          hasSufficientEvidence: true,
          summary: _composeSummary(cleaned, list),
          citedSources: list,
        );
      }

      return AiResearchResponse(
        query: cleaned,
        hasSufficientEvidence: false,
        summary:
            'Insufficient verified evidence found in your offline library for "$cleaned".\n\n'
            'To uphold the Non-Negotiable Authenticity Policy, Bayt AI refuses to invent verses, Hadith, citations, or scholarly opinions. '
            'Try searching an exact Arabic word, a verse reference (e.g. 1:1 or 2:255), a simpler keyword (e.g. "mercy", "intention", "patience", "knowledge"), '
            'or download full Hadith collections from Offline Downloads.',
        citedSources: [],
      );
    }

    return AiResearchResponse(
      query: cleaned,
      hasSufficientEvidence: true,
      summary: _composeSummary(cleaned, hits),
      citedSources: hits,
    );
  }

  static String _composeSummary(String query, List<SearchHit> hits) {
    final counts = <String, int>{};
    for (final h in hits) {
      counts[h.domain] = (counts[h.domain] ?? 0) + 1;
    }
    final breakdown = counts.entries.map((e) => '${e.value} ${e.key}').join(', ');
    return 'Retrieved ${hits.length} verified/reviewed source record(s) related to "$query" ($breakdown).\n\n'
        'Inspect each cited primary text, translator attribution, and verification badge directly below before drawing conclusions. '
        'Where scholarly disagreement exists (such as Hadith grading or jurisprudence), all preserved scholarly attributions are shown transparently.';
  }
}
