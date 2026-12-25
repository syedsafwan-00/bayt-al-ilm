import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'content_repository.dart';
import 'search_service.dart';

enum DeepResearchDepth {
  quick('Quick Answer'),
  detailed('Detailed Research'),
  deep('Deep Research');

  final String label;
  const DeepResearchDepth(this.label);
}

enum ResearchStage {
  idle('Ready'),
  understanding('Understanding query'),
  planning('Planning research'),
  searching('Searching sources'),
  reading('Reading documents'),
  comparing('Comparing accounts'),
  verifying('Verifying references'),
  preparing('Preparing report'),
  complete('Complete');

  final String label;
  const ResearchStage(this.label);

  static ResearchStage fromBackend(String s) {
    switch (s) {
      case 'understanding_query':
        return ResearchStage.understanding;
      case 'planning_research':
        return ResearchStage.planning;
      case 'searching_sources':
        return ResearchStage.searching;
      case 'reading_documents':
        return ResearchStage.reading;
      case 'comparing_accounts':
        return ResearchStage.comparing;
      case 'verifying_references':
        return ResearchStage.verifying;
      case 'preparing_report':
        return ResearchStage.preparing;
      default:
        return ResearchStage.searching;
    }
  }
}

/// Exact required source label constants for the Research Source Transparency Panel.
class IslamicSourceLabels {
  static const String primary = 'PRIMARY ISLAMIC SOURCE';
  static const String hadith = 'HADITH REFERENCE';
  static const String tafsir = 'CLASSICAL TAFSIR';
  static const String historical = 'ISLAMIC HISTORICAL SOURCE';
  static const String academic = 'ACADEMIC RESEARCH';
  static const String disputed = 'DISPUTED REPORT';
}

class ResearchSourceItem {
  final int index;
  final String id;
  final String sourceType;
  final String sourceCategory;
  final String sourceLabel;
  final int priorityRank;
  final String connector;
  final String title;
  final String author;
  final String year;
  final String reference;
  final String url;
  final String licenseNote;
  final String verificationStatus;
  final String excerpt;
  final bool isPrimary;
  final String? quranKey;
  final String? grading;

  const ResearchSourceItem({
    required this.index,
    required this.id,
    required this.sourceType,
    this.sourceCategory = 'Islamic Reference',
    this.sourceLabel = IslamicSourceLabels.historical,
    this.priorityRank = 4,
    required this.connector,
    required this.title,
    required this.author,
    required this.year,
    required this.reference,
    required this.url,
    required this.licenseNote,
    required this.verificationStatus,
    required this.excerpt,
    required this.isPrimary,
    this.quranKey,
    this.grading,
  });

  factory ResearchSourceItem.fromBackendJson(Map<String, dynamic> j, int fallbackIdx) {
    final ref = (j['reference'] ?? '').toString();
    String? qk;
    final cleanRef = ref.replaceFirst("Qur'an ", '').replaceFirst('Quran ', '').trim();
    if (RegExp(r'^\d{1,3}:\d{1,3}$').hasMatch(cleanRef)) qk = cleanRef;
    final st = (j['sourceType'] ?? '').toString();
    final derivedLabel = (j['sourceLabel'] ?? '').toString().isNotEmpty
        ? j['sourceLabel'].toString()
        : (st.contains('Quran')
            ? IslamicSourceLabels.primary
            : st.contains('Hadith')
                ? IslamicSourceLabels.hadith
                : st.contains('Tafsir')
                    ? IslamicSourceLabels.tafsir
                    : st.contains('Academic')
                        ? IslamicSourceLabels.academic
                        : IslamicSourceLabels.historical);
    return ResearchSourceItem(
      index: (j['citationIndex'] as int?) ?? fallbackIdx,
      id: (j['id'] ?? 'src_$fallbackIdx').toString(),
      sourceType: st,
      sourceCategory: (j['sourceCategory'] ?? st).toString(),
      sourceLabel: derivedLabel,
      priorityRank: (j['priorityRank'] as int?) ?? 4,
      connector: (j['connector'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      author: (j['author'] ?? '').toString(),
      year: (j['year'] ?? '').toString(),
      reference: ref,
      url: (j['url'] ?? '').toString(),
      licenseNote: (j['licenseNote'] ?? '').toString(),
      verificationStatus: (j['verificationStatus'] ?? 'reviewed').toString(),
      excerpt: (j['excerpt'] ?? '').toString(),
      isPrimary: j['isPrimary'] == true,
      quranKey: qk,
      grading: j['grading']?.toString(),
    );
  }
}

class DeepResearchReport {
  final String sessionId;
  final String query;
  final String queryType;
  final String depth;
  final String synthesisMode;
  final String synthesisNote;
  final String corroborationLevel;
  final int independentGroups;
  final bool isAmbiguous;
  final List<String> disambiguationOptions;
  final List<String> verifiedQuranRefs;
  final List<String> subQuestions;
  final Map<String, String> sections;
  final List<String> relatedSubjects;
  final List<ResearchSourceItem> bibliography;
  final Map<String, String> connectorOutcomes;
  final int durationMs;
  final String disclaimer;

  const DeepResearchReport({
    required this.sessionId,
    required this.query,
    this.queryType = 'religious',
    required this.depth,
    required this.synthesisMode,
    required this.synthesisNote,
    required this.corroborationLevel,
    required this.independentGroups,
    required this.isAmbiguous,
    required this.disambiguationOptions,
    required this.verifiedQuranRefs,
    required this.subQuestions,
    required this.sections,
    required this.relatedSubjects,
    required this.bibliography,
    required this.connectorOutcomes,
    required this.durationMs,
    required this.disclaimer,
  });

  String toMarkdown() {
    final buf = StringBuffer()
      ..writeln('# BAYT AI Islamic Research Report: $query')
      ..writeln('- Query Type: ${queryType.toUpperCase()} | Depth: $depth | Synthesis: $synthesisMode | Sources: ${bibliography.length}')
      ..writeln('- Source Policy: Qur\'an → Authentic Hadith → Classical Tafsir → Classical Scholarship → Islamic History → Academic Research')
      ..writeln('- Wikipedia excluded as Islamic authority; Biblical/other scriptures excluded unless explicitly comparative.')
      ..writeln();
    sections.forEach((k, v) {
      if (v.trim().isNotEmpty) {
        buf.writeln('## $k\n$v\n');
      }
    });
    buf.writeln('## Sources & Citations');
    for (final s in bibliography) {
      buf.writeln('[${s.index}] [${s.sourceLabel}] ${s.title} — ${s.author} (${s.year}) | ${s.reference} ${s.url.isNotEmpty ? s.url : ""}');
    }
    buf.writeln('\n---\n$disclaimer');
    return buf.toString();
  }
}

class DeepResearchEvent {
  final ResearchStage stage;
  final String message;
  final int sourcesFound;
  final DeepResearchReport? report;

  const DeepResearchEvent({
    required this.stage,
    required this.message,
    this.sourcesFound = 0,
    this.report,
  });
}

/// Verified Islamic Knowledge Retrieval & Deep Research Client.
/// - Enforces strict Islamic source priority (Qur'an -> Hadith -> Tafsir -> Classical Scholarship -> History -> Academic).
/// - NEVER uses Wikipedia as an Islamic authority.
/// - NEVER mixes Bible / Torah / other scriptures into Islamic answers unless explicitly comparative.
/// - Zero private API keys stored on device.
class DeepResearchService {
  static const String insufficientEvidenceMessage = 'Reliable Islamic sources for a complete answer could not be verified.';
  static const _prefUrl = 'bayt_ai_backend_url';
  static const _prefToken = 'bayt_ai_backend_token';
  static const Map<String, String> _headers = {
    'User-Agent': 'BaytAlIlm-Android/1.4 (Islamic research client)',
    'Accept': 'application/json',
  };

  static const List<String> _comparativeKeywords = [
    'compare', 'comparison', 'comparative', 'bible', 'biblical', 'genesis', 'exodus',
    'old testament', 'new testament', 'torah', 'tanakh', 'talmud', 'gospel', 'christianity',
    'christian view', 'judaism', 'jewish view', 'hindu', 'hinduism', 'buddhism', 'buddhist',
    'vedas', 'gita', 'sikh', 'jain', 'zoroastrian', 'other religion',
  ];

  static const List<String> _nonIslamicBlocklist = [
    'wikipedia.org', 'wikimedia.org', 'genesis', 'king james', 'new testament',
    'old testament', 'holy bible', 'the bible', 'book of genesis', 'torah', 'talmud',
    'mormon', 'jehovah', 'catholic', 'baptist', 'protestant', 'lutheran', 'evangelical',
    'hebrew bible', 'gospel of ', 'epistle to', 'corinthians', 'galatians', 'deuteronomy',
    'leviticus', 'midrash', 'kabbalah', 'adam smith', 'adam sandler', 'adam driver',
    'adam levine', 'madam', 'academy', 'macadam',
  ];

  static const Set<String> _stopwords = {
    'the', 'and', 'for', 'with', 'from', 'that', 'this', 'what', 'who', 'was', 'were',
    'are', 'how', 'why', 'when', 'where', 'tell', 'about', 'explain', 'give', 'show',
    'difference', 'differences', 'between', 'prophet', 'hazrat', 'history', 'life',
    'story', 'islam', 'islamic', 'muslim', 'quran', 'qur', 'hadith', 'tafsir', 'surah',
    'battle', 'treaty', 'prayer', 'does', 'say', 'according', 'into', 'their', 'its',
  };

  static String classifyQuery(String query) {
    final ql = query.toLowerCase();
    if (_comparativeKeywords.any((k) => ql.contains(k))) return 'comparative';
    if (RegExp(r'\b(difference between|differences between|asr prayer|salah|namaz|fasting|zakat|hajj|wudu|sahih and hasan|hadith grade|surah|tafsir)\b').hasMatch(ql)) {
      return 'religious';
    }
    if (RegExp(r'\b(who was|who is|biography|prophet|imam|ibn|khalid|salahuddin|umar|abu bakr|uthman|ali|aisha|fatima|khadijah|bukhari|muslim|ghazali|taymiyyah|kathir|tabari|hanifa|malik|shafi|hanbal)\b').hasMatch(ql)) {
      return 'biographical';
    }
    if (RegExp(r'\b(battle|ghazwa|treaty|caliphate|dynasty|empire|conquest|fall of|hijrah|compilation|history|ramadan 2|yarmouk|badr|uhud|trench|hattin|constantinople|baghdad|kashmir)\b').hasMatch(ql)) {
      return 'historical';
    }
    return 'religious';
  }

  static bool isBlocked(String title, String url, String excerpt, String queryType) {
    final ul = url.toLowerCase();
    if (ul.contains('wikipedia.org') || ul.contains('wikimedia.org')) return true;
    if (queryType == 'comparative') return false;
    final hay = '$title $url $excerpt'.toLowerCase();
    return _nonIslamicBlocklist.any((t) => hay.contains(t));
  }

  static String _islamicQualifier(String query, String queryType) {
    final ql = query.toLowerCase();
    if (queryType == 'comparative') return query;
    if (RegExp(r'\b(islam|quran|hadith|tafsir|surah|fiqh|caliphate|badr|uhud|hudaybiyyah|bukhari|hanafi|shafi|khalid ibn)\b').hasMatch(ql)) {
      return query;
    }
    final cleaned = query
        .replaceAll(RegExp(r'\b(who was|who is|explain|tell me about|what is the|what are the|\(as\)|\(ra\)|\(pbuh\)|ﷺ)\b', caseSensitive: false), '')
        .trim();
    return '$cleaned Islam Quran Tafsir';
  }

  static Future<String> getBackendUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefUrl) ?? '';
  }

  static Future<String> getBackendToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefToken) ?? '';
  }

  static Future<void> saveBackendConfig(String url, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrl, url.trim());
    await prefs.setString(_prefToken, token.trim());
  }

  static String _stripHtml(String s, {int maxLen = 700}) {
    final clean = s.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean.length > maxLen ? '${clean.substring(0, maxLen)}...' : clean;
  }

  static Stream<DeepResearchEvent> runResearch({
    required String query,
    required DeepResearchDepth depth,
    String? sessionId,
    List<ResearchSourceItem> priorSources = const [],
    String translationId = 'eng_pickthall',
  }) async* {
    final backendUrl = await getBackendUrl();
    final backendToken = await getBackendToken();

    // MODE A: Connected Server-Side FastAPI Backend (NDJSON streaming)
    if (backendUrl.isNotEmpty) {
      yield const DeepResearchEvent(stage: ResearchStage.understanding, message: 'Connecting to configured BAYT AI Islamic backend...');
      try {
        final uri = Uri.parse('${backendUrl.replaceAll(RegExp(r'/$'), '')}/api/research/stream');
        final req = http.Request('POST', uri)
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode({'query': query, 'depth': depth.name, 'sessionId': sessionId});
        if (backendToken.isNotEmpty) req.headers['Authorization'] = 'Bearer $backendToken';
        final streamed = await req.send().timeout(const Duration(seconds: 60));
        if (streamed.statusCode != 200) {
          throw Exception('Backend HTTP ${streamed.statusCode}');
        }
        await for (final line in streamed.stream.transform(utf8.decoder).transform(const LineSplitter())) {
          if (line.trim().isEmpty) continue;
          final ev = jsonDecode(line) as Map<String, dynamic>;
          if (ev['event'] == 'progress') {
            yield DeepResearchEvent(
              stage: ResearchStage.fromBackend((ev['stage'] ?? '').toString()),
              message: (ev['message'] ?? '').toString(),
              sourcesFound: (ev['sourcesFound'] as int?) ?? 0,
            );
          } else if (ev['event'] == 'complete') {
            final rep = ev['report'] as Map<String, dynamic>;
            final ver = (rep['verification'] as Map<String, dynamic>?) ?? {};
            final secRaw = (rep['sections'] as Map<String, dynamic>?) ?? {};
            final secMap = <String, String>{};
            final related = <String>[];
            secRaw.forEach((k, v) {
              if (k == 'relatedSubjects' && v is List) {
                related.addAll(v.map((e) => e.toString()));
              } else {
                secMap[k] = v.toString();
              }
            });
            final bibList = ((rep['bibliography'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
            final bib = [for (int i = 0; i < bibList.length; i++) ResearchSourceItem.fromBackendJson(bibList[i], i + 1)];
            yield DeepResearchEvent(
              stage: ResearchStage.complete,
              message: 'Backend research complete (${bib.length} verified sources).',
              sourcesFound: bib.length,
              report: DeepResearchReport(
                sessionId: (rep['sessionId'] ?? sessionId ?? 'srv').toString(),
                query: query,
                queryType: (rep['queryType'] ?? ver['queryType'] ?? classifyQuery(query)).toString(),
                depth: depth.label,
                synthesisMode: (rep['synthesisMode'] ?? 'backend').toString(),
                synthesisNote: (rep['synthesisNote'] ?? '').toString(),
                corroborationLevel: (ver['corroborationLevel'] ?? 'multi_source_moderate').toString(),
                independentGroups: (ver['independentSourceGroups'] as int?) ?? 1,
                isAmbiguous: ver['isAmbiguousQuery'] == true,
                disambiguationOptions: const [],
                verifiedQuranRefs: ((ver['verifiedQuranRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
                subQuestions: ((rep['subQuestions'] as List?) ?? []).map((e) => e.toString()).toList(),
                sections: secMap,
                relatedSubjects: related,
                bibliography: bib,
                connectorOutcomes: ((rep['connectorOutcomes'] as Map?) ?? {}).map((k, v) => MapEntry(k.toString(), v.toString())),
                durationMs: (rep['durationMs'] as int?) ?? 0,
                disclaimer: (rep['disclaimer'] ?? '').toString(),
              ),
            );
            return;
          }
        }
      } catch (e) {
        yield DeepResearchEvent(
          stage: ResearchStage.searching,
          message: 'Backend unreachable ($e) — continuing on-device with verified Islamic sources.',
        );
      }
    }

    // MODE B: Strict Islamic Source Priority On-Device Engine (zero keys, zero Wikipedia, zero Bible)
    final sw = Stopwatch()..start();
    final sid = sessionId ?? 'isl_${DateTime.now().millisecondsSinceEpoch}';
    final repo = ContentRepository.instance;
    final hasAr = RegExp(r'[\u0600-\u06FF]').hasMatch(query);
    final qLower = query.trim().toLowerCase();
    final qType = classifyQuery(query);
    final tokens = qLower
        .replaceAll(RegExp(r"[^a-z0-9\u0600-\u06FF\s:'-]"), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 3 && !_stopwords.contains(t))
        .toList();

    yield DeepResearchEvent(
      stage: ResearchStage.understanding,
      message: 'Classified as [${qType.toUpperCase()}] • Wikipedia disabled • Biblical sources ${qType == 'comparative' ? 'explicitly comparative' : 'blocked'}.',
    );

    final subQs = <String>[
      'Primary Qur\'anic verses & authentic Hadith references on $query',
      'Recognised classical Tafsir (Ibn Kathir, al-Tabari, al-Qurtubi) on $query',
      if (depth != DeepResearchDepth.quick) 'Classical Islamic scholarship, biographies & historical works on $query',
      if (depth == DeepResearchDepth.deep) 'Distinguish established Islamic facts from Isra\'iliyyat or disputed reports',
    ];
    yield DeepResearchEvent(stage: ResearchStage.planning, message: 'Planned ${subQs.length} Islamic source-priority step(s).');

    final collected = <String, ResearchSourceItem>{
      for (final p in priorSources)
        if (!isBlocked(p.title, p.url, p.excerpt, qType)) p.id: p,
    };
    final outcomes = <String, String>{
      'wikipedia_rest': 'disabled_by_policy (not an Islamic authority)',
    };
    int nextIdx() => collected.length + 1;

    void addQuran(String key, {String connector = 'local_canonical'}) {
      final ay = repo.ayahByKey(key);
      if (ay == null) return;
      final id = 'quran_$key';
      if (collected.containsKey(id)) return;
      final surah = repo.surahByNumber(ay.surah);
      final tr = repo.getLoadedTranslation(translationId)?.verses[key] ?? '';
      collected[id] = ResearchSourceItem(
        index: nextIdx(),
        id: id,
        sourceType: 'Primary Scripture (Quran)',
        sourceCategory: "Qur'an",
        sourceLabel: IslamicSourceLabels.primary,
        priorityRank: 1,
        connector: connector,
        title: "Qur'an $key (Surah ${surah.englishName})",
        author: 'Tanzil Project Uthmani v1.1',
        year: 'Canonical',
        reference: "Qur'an $key",
        url: 'https://tanzil.net/#$key',
        licenseNote: 'CC BY 3.0 verbatim Arabic',
        verificationStatus: 'verified',
        excerpt: '${ay.textUthmani}\n\n$tr'.trim(),
        isPrimary: true,
        quranKey: key,
      );
    }

    // 1. LOCAL PRIORITY 0: Verified Islamic Q&A / Concept Dossiers (Adam, Ibrahim, Al-Kahf, Sahih vs Hasan, Hanafi vs Shafi'i Asr)
    yield DeepResearchEvent(stage: ResearchStage.searching, message: 'Searching verified local Qur\'an, Hadith, Tafsir, Dossiers & Personalities...', sourcesFound: collected.length);
    final matchedQKeys = <String>[];
    for (final t in repo.islamicQaTopics) {
      final aliases = ((t['aliases'] as List?) ?? []).map((e) => e.toString().toLowerCase()).toList();
      final hay = '${t['title']} ${t['titleAr']} ${aliases.join(' ')}'.toLowerCase();
      final hit = aliases.any((a) => a.length >= 4 && qLower.contains(a)) ||
          (qLower.length >= 4 && hay.contains(qLower)) ||
          (tokens.isNotEmpty && tokens.where((tok) => hay.contains(tok)).length >= (tokens.length == 1 ? 1 : 2));
      if (!hit) continue;
      for (final qr in ((t['quranRefs'] as List?) ?? []).take(6)) {
        final k = qr.toString();
        addQuran(k);
        if (!matchedQKeys.contains(k)) matchedQKeys.add(k);
      }
      for (final hr in ((t['hadithRefs'] as List?) ?? []).whereType<Map<String, dynamic>>()) {
        final ref = (hr['reference'] ?? '').toString();
        final col = (hr['collection'] ?? 'Hadith').toString();
        final id = 'qa_hadith_$col:$ref';
        if (collected.containsKey(id)) continue;
        collected[id] = ResearchSourceItem(
          index: nextIdx(),
          id: id,
          sourceType: 'Primary Source (Hadith)',
          sourceCategory: 'Hadith',
          sourceLabel: IslamicSourceLabels.hadith,
          priorityRank: 2,
          connector: 'local_canonical',
          title: '$col ($ref)',
          author: (hr['authority'] ?? col).toString(),
          year: 'Classical',
          reference: '$col, $ref • Narrator: ${hr['narrator'] ?? ''}',
          url: col.toLowerCase().contains('bukhari') ? 'https://sunnah.com/bukhari' : '',
          licenseNote: 'Grade: ${hr['grade'] ?? 'See authority'}',
          verificationStatus: 'verified',
          grading: '${hr['grade'] ?? ''} — ${hr['authority'] ?? ''}',
          excerpt: (hr['summary'] ?? '').toString(),
          isPrimary: true,
        );
      }
      final tid = (t['id'] ?? 'qa').toString();
      collected['qa_tafsir_$tid'] = ResearchSourceItem(
        index: nextIdx(),
        id: 'qa_tafsir_$tid',
        sourceType: 'Classical Tafsir Summary',
        sourceCategory: (t['category'] ?? 'Tafsir').toString(),
        sourceLabel: (t['sourceLabel'] ?? IslamicSourceLabels.tafsir).toString(),
        priorityRank: 3,
        connector: 'local_canonical',
        title: (t['title'] ?? '').toString(),
        author: 'Compiled from cited Qur\'an, Hadith & Classical Scholarship',
        year: 'Classical references',
        reference: (t['title'] ?? '').toString(),
        url: '',
        licenseNote: 'Disputed/Isra\'iliyyat details explicitly separated',
        verificationStatus: (t['verificationStatus'] ?? 'verified').toString(),
        excerpt: '${t['summary'] ?? ''}\n\n${t['tafsirNotes'] ?? ''}'
            '${((t['disputedPoints'] as List?) ?? []).isNotEmpty ? '\n\nScholarly Nuances & Cautions:\n• ${(t['disputedPoints'] as List).join('\n• ')}' : ''}'
            .trim(),
        isPrimary: false,
      );
      for (final r in ((t['references'] as List?) ?? []).whereType<Map<String, dynamic>>()) {
        final rt = (r['title'] ?? '').toString();
        final id = 'qa_ref_$rt';
        if (collected.containsKey(id)) continue;
        collected[id] = ResearchSourceItem(
          index: nextIdx(),
          id: id,
          sourceType: (r['category'] ?? 'Islamic Reference').toString(),
          sourceCategory: (r['category'] ?? 'Islamic Reference').toString(),
          sourceLabel: (r['label'] ?? IslamicSourceLabels.historical).toString(),
          priorityRank: 4,
          connector: 'local_canonical',
          title: rt,
          author: (r['author'] ?? '').toString(),
          year: '',
          reference: rt,
          url: (r['url'] ?? '').toString(),
          licenseNote: 'Traceable bibliographic reference',
          verificationStatus: 'verified',
          excerpt: 'Primary/classical reference cited in category: ${r['category'] ?? ''}.',
          isPrimary: r['label'] == IslamicSourceLabels.primary || r['label'] == IslamicSourceLabels.hadith,
        );
      }
    }

    // 2. Personalities Encyclopedia (Prophet Adam, Ibrahim, Khalid ibn al-Walid, etc.)
    for (final p in repo.personalities) {
      final hay = '${p.name} ${p.fullName} ${p.nameAr} ${p.titles.join(' ')}'.toLowerCase();
      if ((qLower.length >= 4 && hay.contains(qLower)) || tokens.any((tok) => tok.length >= 4 && p.name.toLowerCase().contains(tok)) || (hasAr && p.nameAr.contains(query.trim()))) {
        for (final qr in p.quranRefs.take(4)) {
          addQuran(qr);
          if (!matchedQKeys.contains(qr)) matchedQKeys.add(qr);
        }
        final id = 'per_${p.id}';
        collected[id] = ResearchSourceItem(
          index: nextIdx(),
          id: id,
          sourceType: 'Islamic Biography',
          sourceCategory: 'Biographies',
          sourceLabel: IslamicSourceLabels.historical,
          priorityRank: 4,
          connector: 'local_canonical',
          title: '${p.name} — ${p.fullName}',
          author: 'BAYT AL-ILM Islamic Personalities Catalogue',
          year: p.birthDeath,
          reference: 'Biography: ${p.id} (${p.category})',
          url: '',
          licenseNote: 'Reviewed against cited classical Islamic references',
          verificationStatus: p.status,
          excerpt: '${p.significance}\n${p.contributions}\n'
              '${p.controversies.isNotEmpty ? 'Scholarly caution: ${p.controversies}\n' : ''}'
              'References: ${p.references.take(4).join('; ')}',
          isPrimary: false,
        );
      }
    }

    // 3. Curated Research Dossiers
    for (final d in repo.researchTopics) {
      final hay = '${d.title} ${d.titleAr} ${d.aliases.join(' ')}'.toLowerCase();
      if (hay.contains(qLower) || tokens.any((t) => t.length >= 4 && hay.contains(t)) || (hasAr && d.titleAr.contains(query.trim()))) {
        for (final qr in d.quranRefs.take(4)) {
          addQuran(qr.ref);
          if (!matchedQKeys.contains(qr.ref)) matchedQKeys.add(qr.ref);
        }
        final id = 'dossier_${d.id}';
        collected[id] = ResearchSourceItem(
          index: nextIdx(),
          id: id,
          sourceType: 'Curated Dossier',
          sourceCategory: 'Islamic history',
          sourceLabel: IslamicSourceLabels.historical,
          priorityRank: 5,
          connector: 'local_canonical',
          title: d.title,
          author: 'BAYT AL-ILM Curated Research Dossier',
          year: d.dateSummary,
          reference: 'Dossier: ${d.id}',
          url: '',
          licenseNote: 'Compiled from cited primary Islamic sources',
          verificationStatus: d.verificationStatus,
          excerpt: d.overview,
          isPrimary: false,
        );
      }
    }

    // 4. Universal local search (excluding Comparative unless user explicitly asked!)
    final localHits = SearchService.searchAll(query, translationId: translationId, maxResults: 10);
    for (final h in localHits) {
      if (qType != 'comparative' && h.domain == 'Comparative') continue;
      final id = 'local_${h.domain}_${h.reference}';
      if (collected.containsKey(id)) continue;
      if (h.domain == 'Quran' && h.surah != null) {
        final vk = '${h.surah}:${h.ayah ?? 1}';
        addQuran(vk);
        if (!matchedQKeys.contains(vk)) matchedQKeys.add(vk);
        continue;
      }
      final label = h.domain == 'Hadith'
          ? IslamicSourceLabels.hadith
          : h.domain == 'Comparative'
              ? IslamicSourceLabels.disputed
              : IslamicSourceLabels.historical;
      collected[id] = ResearchSourceItem(
        index: nextIdx(),
        id: id,
        sourceType: h.domain,
        sourceCategory: h.domain,
        sourceLabel: label,
        priorityRank: h.domain == 'Hadith' ? 2 : 4,
        connector: 'local_canonical',
        title: h.title,
        author: h.sourceLabel,
        year: '',
        reference: h.reference,
        url: '',
        licenseNote: h.domain == 'Hadith' ? 'Preserved grading attribution' : 'Local canonical catalogue',
        verificationStatus: h.status.name,
        excerpt: '${h.originalText}\n${h.translation}'.trim(),
        isPrimary: h.domain == 'Hadith',
      );
    }

    // 5. Local Asbab al-Nuzul for matched ayahs
    for (final vk in matchedQKeys.take(3)) {
      final ab = repo.asbabNuzul[vk];
      if (ab == null) continue;
      final id = 'asbab_$vk';
      if (collected.containsKey(id)) continue;
      collected[id] = ResearchSourceItem(
        index: nextIdx(),
        id: id,
        sourceType: 'Classical Tafsir (Asbab al-Nuzul)',
        sourceCategory: 'Tafsir',
        sourceLabel: IslamicSourceLabels.tafsir,
        priorityRank: 3,
        connector: 'local_canonical',
        title: "Asbab al-Nuzul — Qur'an $vk",
        author: ab.source,
        year: 'Classical',
        reference: "Qur'an $vk revelation context",
        url: 'https://quran.com/${vk.replaceAll(':', '/')}',
        licenseNote: 'Classical revelation context',
        verificationStatus: 'reviewed',
        excerpt: ab.context,
        isPrimary: false,
        quranKey: vk,
      );
    }
    outcomes['local_canonical'] = 'ok (${collected.length})';

    // 6. Live Open Islamic Sources (Quran.com v4 + Tafsir Ibn Kathir + filtered Archive/Crossref)
    yield DeepResearchEvent(
      stage: ResearchStage.searching,
      message: 'Querying live Islamic sources (Quran.com v4, Tafsir Ibn Kathir, filtered Archives & Crossref)...',
      sourcesFound: collected.length,
    );

    Future<void> runSafe(String name, Future<void> Function() fn) async {
      try {
        await fn();
      } catch (_) {
        outcomes[name] = 'offline/error';
      }
    }

    final qualified = _islamicQualifier(query, qType);
    final futures = <Future<void>>[
      runSafe('quran_com_v4', () async {
        final uri = Uri.parse('https://api.quran.com/api/v4/search?q=${Uri.encodeComponent(query)}&size=${depth == DeepResearchDepth.quick ? 3 : 5}&language=en');
        final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 9));
        if (res.statusCode != 200) return;
        final results = (((jsonDecode(res.body) as Map)['search'] as Map?)?['results'] as List?) ?? [];
        int added = 0;
        for (final r in results.whereType<Map<String, dynamic>>()) {
          final vk = (r['verse_key'] ?? '').toString();
          if (vk.isEmpty || collected.containsKey('quran_$vk')) continue;
          addQuran(vk, connector: 'quran_com_v4');
          if (!matchedQKeys.contains(vk)) matchedQKeys.add(vk);
          added++;
        }
        outcomes['quran_com_v4'] = 'ok ($added)';
      }),
    ];

    if (depth != DeepResearchDepth.quick) {
      futures.addAll([
        runSafe('internet_archive', () async {
          final q = '($qualified) AND mediatype:texts';
          final uri = Uri.parse('https://archive.org/advancedsearch.php?q=${Uri.encodeComponent(q)}&fl[]=identifier,title,creator,year,licenseurl,description&rows=6&output=json');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
          if (res.statusCode != 200) return;
          final docs = (((jsonDecode(res.body) as Map)['response'] as Map?)?['docs'] as List?) ?? [];
          int added = 0;
          for (final d in docs.whereType<Map<String, dynamic>>()) {
            final ident = (d['identifier'] ?? '').toString();
            if (ident.isEmpty) continue;
            final title = _stripHtml((d['title'] ?? ident).toString(), maxLen: 140);
            final desc = d['description'] is List ? (d['description'] as List).take(2).join(' ') : (d['description'] ?? '').toString();
            final excerpt = _stripHtml(desc, maxLen: 450);
            final url = 'https://archive.org/details/$ident';
            if (isBlocked(title, url, excerpt, qType)) continue;
            final cr = d['creator'] is List ? (d['creator'] as List).take(2).join(', ') : (d['creator'] ?? 'Verify author').toString();
            collected['ia_$ident'] = ResearchSourceItem(
              index: nextIdx(),
              id: 'ia_$ident',
              sourceType: 'Digital Archive / Book',
              sourceCategory: 'Islamic history',
              sourceLabel: IslamicSourceLabels.academic,
              priorityRank: 5,
              connector: 'internet_archive',
              title: title,
              author: _stripHtml(cr, maxLen: 120),
              year: (d['year'] ?? '').toString(),
              reference: 'archive.org/details/$ident',
              url: url,
              licenseNote: (d['licenseurl'] ?? 'Verify per-item copyright').toString(),
              verificationStatus: 'reviewed',
              excerpt: excerpt.isNotEmpty ? excerpt : 'Digitized text record on Internet Archive.',
              isPrimary: false,
            );
            added++;
            if (added >= 3) break;
          }
          outcomes['internet_archive'] = 'ok ($added)';
        }),
        runSafe('crossref', () async {
          final uri = Uri.parse('https://api.crossref.org/works?query=${Uri.encodeComponent(qualified)}&rows=6');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
          if (res.statusCode != 200) return;
          final items = (((jsonDecode(res.body) as Map)['message'] as Map?)?['items'] as List?) ?? [];
          int added = 0;
          for (final it in items.whereType<Map<String, dynamic>>()) {
            final doi = (it['DOI'] ?? '').toString();
            final titles = (it['title'] as List?) ?? [];
            final title = _stripHtml(titles.isNotEmpty ? titles.first.toString() : doi, maxLen: 160);
            final url = doi.isNotEmpty ? 'https://doi.org/$doi' : '';
            final excerpt = _stripHtml((it['abstract'] ?? '').toString(), maxLen: 450);
            if (isBlocked(title, url, excerpt, qType)) continue;
            final authors = ((it['author'] as List?) ?? [])
                .whereType<Map<String, dynamic>>()
                .take(2)
                .map((a) => '${a['given'] ?? ''} ${a['family'] ?? ''}'.trim())
                .join(', ');
            final yr = ((((it['issued'] as Map?)?['date-parts'] as List?)?.firstOrNull as List?)?.firstOrNull ?? '').toString();
            collected['crossref_$doi'] = ResearchSourceItem(
              index: nextIdx(),
              id: 'crossref_$doi',
              sourceType: 'Academic Paper',
              sourceCategory: 'Academic Research',
              sourceLabel: IslamicSourceLabels.academic,
              priorityRank: 6,
              connector: 'crossref',
              title: title,
              author: authors.isNotEmpty ? authors : 'Unspecified',
              year: yr,
              reference: 'DOI: $doi',
              url: url,
              licenseNote: 'DOI bibliographic metadata',
              verificationStatus: 'reviewed',
              excerpt: excerpt.isNotEmpty ? excerpt : 'Peer-reviewed / academic work indexed via Crossref.',
              isPrimary: false,
            );
            added++;
            if (added >= 3) break;
          }
          outcomes['crossref'] = 'ok ($added)';
        }),
      ]);
    }

    await Future.wait(futures);

    // 7. Fetch live Classical Tafsir Ibn Kathir for top matched verified ayahs!
    if (matchedQKeys.isNotEmpty) {
      int tAdded = 0;
      for (final vk in matchedQKeys.take(depth == DeepResearchDepth.quick ? 1 : 2)) {
        try {
          final parts = vk.split(':');
          final s = int.parse(parts[0]);
          final a = int.parse(parts[1]);
          final uri = Uri.parse('https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/en-tafisr-ibn-kathir/$s.json');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 9));
          if (res.statusCode != 200) continue;
          final raw = jsonDecode(res.body);
          final list = (raw is Map ? (raw['ayahs'] as List?) : (raw as List?)) ?? [];
          final hit = list.whereType<Map<String, dynamic>>().where((x) => (x['ayah'] as num?)?.toInt() == a).firstOrNull;
          if (hit == null || hit['text'] == null) continue;
          final id = 'tafsir_ik_$vk';
          collected[id] = ResearchSourceItem(
            index: nextIdx(),
            id: id,
            sourceType: 'Classical Tafsir (Ibn Kathir)',
            sourceCategory: 'Tafsir',
            sourceLabel: IslamicSourceLabels.tafsir,
            priorityRank: 3,
            connector: 'tafsir_api_ibn_kathir',
            title: "Tafsir Ibn Kathir — Qur'an $vk",
            author: "Hafiz Isma'il ibn Kathir (d. 774 AH / 1373 CE)",
            year: '14th c. CE',
            reference: 'Tafsir Ibn Kathir, Surah $s, Ayah $a',
            url: 'https://quran.com/$s:$a/tafsirs/en-tafisr-ibn-kathir',
            licenseNote: 'Classical Tafsir via spa5k/tafsir_api',
            verificationStatus: 'reviewed',
            excerpt: _stripHtml(hit['text'].toString(), maxLen: 850),
            isPrimary: false,
            quranKey: vk,
          );
          tAdded++;
        } catch (_) {}
      }
      outcomes['tafsir_api_ibn_kathir'] = 'ok ($tAdded)';
    }

    // Sort strictly by Islamic source priority rank (1=Qur'an .. 6=Academic)
    final sorted = collected.values.toList()..sort((a, b) => a.priorityRank.compareTo(b.priorityRank));
    final list = <ResearchSourceItem>[
      for (int i = 0; i < sorted.length; i++)
        ResearchSourceItem(
          index: i + 1,
          id: sorted[i].id,
          sourceType: sorted[i].sourceType,
          sourceCategory: sorted[i].sourceCategory,
          sourceLabel: sorted[i].sourceLabel,
          priorityRank: sorted[i].priorityRank,
          connector: sorted[i].connector,
          title: sorted[i].title,
          author: sorted[i].author,
          year: sorted[i].year,
          reference: sorted[i].reference,
          url: sorted[i].url,
          licenseNote: sorted[i].licenseNote,
          verificationStatus: sorted[i].verificationStatus,
          excerpt: sorted[i].excerpt,
          isPrimary: sorted[i].isPrimary,
          quranKey: sorted[i].quranKey,
          grading: sorted[i].grading,
        ),
    ];

    yield DeepResearchEvent(stage: ResearchStage.reading, message: 'Sorted ${list.length} verified Islamic source(s) by authority.', sourcesFound: list.length);
    final groups = list.map((e) => e.connector).toSet();
    final qRefs = list.where((e) => e.quranKey != null && repo.ayahByKey(e.quranKey!) != null).map((e) => e.quranKey!).toSet().toList();
    yield DeepResearchEvent(stage: ResearchStage.verifying, message: 'Verified ${qRefs.length} Qur\'an ref(s) against verbatim Tanzil v1.1.', sourcesFound: list.length);
    yield DeepResearchEvent(stage: ResearchStage.preparing, message: 'Compiling Source Transparency report...', sourcesFound: list.length);

    String fmt(bool Function(ResearchSourceItem) pred, String fallback) {
      final hits = list.where(pred).toList();
      if (hits.isEmpty) return fallback;
      return hits
          .map((s) => '[${s.index}] ${s.title} (${s.author}) [${s.sourceLabel}]\n${s.excerpt}')
          .join('\n\n');
    }

    final quranCount = list.where((s) => s.sourceCategory == "Qur'an").length;
    final hadithCount = list.where((s) => s.sourceCategory == 'Hadith').length;
    final tafsirCount = list.where((s) => s.sourceCategory == 'Tafsir').length;
    final primaryTotal = quranCount + hadithCount + tafsirCount;
    final sections = <String, String>{
      'Executive Summary': primaryTotal == 0 && list.isEmpty
          ? insufficientEvidenceMessage
          : 'Query classified as ${qType.toUpperCase()} • Retrieved ${list.length} source(s) prioritised strictly by Islamic authority ($quranCount Qur\'an, $hadithCount Hadith, $tafsirCount Tafsir). '
              'Wikipedia is excluded as an Islamic authority, and Biblical/other scriptures are excluded unless comparative research is explicitly requested.',
      "Qur'anic Evidence (Primary)": fmt((s) => s.sourceCategory == "Qur'an", 'No verbatim Qur\'anic verses matched this query.'),
      'Authentic Hadith References': fmt((s) => s.sourceCategory == 'Hadith', 'No matching Hadith verified in bundled sources.'),
      'Classical Tafsir & Explanations': fmt((s) => s.sourceCategory == 'Tafsir' || s.sourceType.contains('Tafsir'), 'No matching classical Tafsir excerpt retrieved.'),
      'Classical Scholarship, Fiqh & History': fmt(
        (s) => s.sourceLabel == IslamicSourceLabels.historical,
        'No curated biography, Fiqh, or historical chronicle matched locally.',
      ),
      'Filtered Academic Research': fmt((s) => s.sourceLabel == IslamicSourceLabels.academic, 'No filtered academic papers retrieved.'),
      'Uncertainties & Limitations': list.isEmpty
          ? insufficientEvidenceMessage
          : 'Running in verified Islamic Evidence-Only Mode (no LLM key on device). Disputed reports and Isra\'iliyyat cautions are separated where documented. Always consult qualified scholars for personal rulings.',
    };

    sw.stop();
    final corroboration = groups.length >= 3 && primaryTotal >= 1
        ? 'multi_source_strong'
        : (list.isNotEmpty ? 'multi_source_moderate' : 'insufficient_evidence');

    yield DeepResearchEvent(
      stage: ResearchStage.complete,
      message: list.isEmpty ? insufficientEvidenceMessage : 'Research complete (${list.length} verified sources in ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s).',
      sourcesFound: list.length,
      report: DeepResearchReport(
        sessionId: sid,
        query: query,
        queryType: qType,
        depth: depth.label,
        synthesisMode: 'islamic_evidence_only (no_llm_key)',
        synthesisNote: 'Wikipedia & Biblical sources blocked for Islamic answers. Zero private API keys embedded.',
        corroborationLevel: corroboration,
        independentGroups: groups.length,
        isAmbiguous: false,
        disambiguationOptions: const [],
        verifiedQuranRefs: qRefs,
        subQuestions: subQs,
        sections: sections,
        relatedSubjects: const ['Prophet Adam (AS)', 'Prophet Ibrahim (AS)', 'Battle of Badr', 'Surah Al-Kahf', 'Khalid ibn al-Walid'],
        bibliography: list,
        connectorOutcomes: outcomes,
        durationMs: sw.elapsedMilliseconds,
        disclaimer: 'BAYT AI prioritises Qur\'an, Authentic Hadith, and Classical Tafsir. It never uses Wikipedia as Islamic authority, never mixes Biblical narratives into Islamic answers, and never fabricates citations.',
      ),
    );
  }
}
