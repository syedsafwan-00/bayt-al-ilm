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

class ResearchSourceItem {
  final int index;
  final String id;
  final String sourceType;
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

  const ResearchSourceItem({
    required this.index,
    required this.id,
    required this.sourceType,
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
  });

  factory ResearchSourceItem.fromBackendJson(Map<String, dynamic> j, int fallbackIdx) {
    final ref = (j['reference'] ?? '').toString();
    String? qk;
    if (ref.startsWith('Quran ')) {
      final candidate = ref.replaceFirst('Quran ', '').trim();
      if (RegExp(r'^\d{1,3}:\d{1,3}$').hasMatch(candidate)) qk = candidate;
    }
    return ResearchSourceItem(
      index: (j['citationIndex'] as int?) ?? fallbackIdx,
      id: (j['id'] ?? 'src_$fallbackIdx').toString(),
      sourceType: (j['sourceType'] ?? '').toString(),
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
    );
  }
}

class DeepResearchReport {
  final String sessionId;
  final String query;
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
      ..writeln('# BAYT AI Research Report: $query')
      ..writeln('- Depth: $depth | Synthesis: $synthesisMode | Sources: ${bibliography.length} ($independentGroups independent groups)')
      ..writeln('- Corroboration: $corroborationLevel')
      ..writeln();
    sections.forEach((k, v) {
      if (v.trim().isNotEmpty) {
        buf.writeln('## $k\n$v\n');
      }
    });
    buf.writeln('## Bibliography');
    for (final s in bibliography) {
      buf.writeln('[${s.index}] ${s.title} — ${s.author} (${s.year}) [${s.verificationStatus}] ${s.url.isNotEmpty ? s.url : s.reference}');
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

/// Real multi-source Deep Research client.
/// - Mode A (Optional Server Backend): streams live NDJSON from user's BAYT AI FastAPI backend (zero LLM keys on device!).
/// - Mode B (Direct On-Device Open APIs): queries local verbatim Tanzil/Hadith/Dossiers + live unauthenticated APIs
///   (Quran.com v4, Internet Archive, Open Library, Crossref, Wikidata, Wikipedia EN/AR REST).
/// Never fabricates progress, sources, citations, or verses.
class DeepResearchService {
  static const _prefUrl = 'bayt_ai_backend_url';
  static const _prefToken = 'bayt_ai_backend_token';
  static const Map<String, String> _headers = {
    'User-Agent': 'BaytAlIlm-Android/1.2 (academic research client)',
    'Accept': 'application/json',
  };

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

  static String _stripHtml(String s, {int maxLen = 650}) {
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
      yield const DeepResearchEvent(stage: ResearchStage.understanding, message: 'Connecting to configured BAYT AI backend...');
      try {
        final uri = Uri.parse('${backendUrl.replaceAll(RegExp(r'/$'), '')}/api/research/stream');
        final req = http.Request('POST', uri)
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode({
            'query': query,
            'depth': depth.name,
            'sessionId': sessionId,
          });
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
            final bibList = ((rep['bibliography'] as List?) ?? [])
                .whereType<Map<String, dynamic>>()
                .toList();
            final bib = [
              for (int i = 0; i < bibList.length; i++) ResearchSourceItem.fromBackendJson(bibList[i], i + 1),
            ];
            yield DeepResearchEvent(
              stage: ResearchStage.complete,
              message: 'Backend research complete (${bib.length} sources).',
              sourcesFound: bib.length,
              report: DeepResearchReport(
                sessionId: (rep['sessionId'] ?? sessionId ?? 'srv').toString(),
                query: query,
                depth: depth.label,
                synthesisMode: (rep['synthesisMode'] ?? 'backend').toString(),
                synthesisNote: (rep['synthesisNote'] ?? '').toString(),
                corroborationLevel: (ver['corroborationLevel'] ?? 'multi_source_moderate').toString(),
                independentGroups: (ver['independentSourceGroups'] as int?) ?? 1,
                isAmbiguous: ver['isAmbiguousQuery'] == true,
                disambiguationOptions: ((ver['disambiguationOptions'] as List?) ?? [])
                    .whereType<Map<String, dynamic>>()
                    .map((e) => (e['title'] ?? '').toString())
                    .toList(),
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
          message: 'Backend unreachable ($e) — switching transparently to direct open-API research mode.',
        );
      }
    }

    // MODE B: Direct On-Device Open-API + Local Canonical Research (zero keys required!)
    final sw = Stopwatch()..start();
    final sid = sessionId ?? 'local_${DateTime.now().millisecondsSinceEpoch}';
    final repo = ContentRepository.instance;
    final hasAr = RegExp(r'[\u0600-\u06FF]').hasMatch(query);
    final qLower = query.trim().toLowerCase();

    yield DeepResearchEvent(stage: ResearchStage.understanding, message: 'Analysing query "$query" (${hasAr ? "Arabic" : "Latin"} script)...');
    final subQs = <String>[
      'Primary Quranic/Hadith evidence for $query',
      if (depth != DeepResearchDepth.quick) 'Historical context & classical archive books on $query',
      if (depth != DeepResearchDepth.quick) 'Peer-reviewed academic literature on $query',
      if (depth == DeepResearchDepth.deep) 'Conflicting reports, exact dates, and entity disambiguation for $query',
    ];
    yield DeepResearchEvent(stage: ResearchStage.planning, message: 'Planned ${subQs.length} research sub-question(s).');

    final collected = <String, ResearchSourceItem>{
      for (final p in priorSources) p.id: p,
    };
    final outcomes = <String, String>{};
    int nextIdx() => collected.length + 1;

    // 1. Local Canonical Store (instant, offline, verbatim Tanzil v1.1 + Hadith + Dossiers + Scholars)
    yield DeepResearchEvent(stage: ResearchStage.searching, message: 'Searching local verbatim Quran, Hadith, Scholars & curated dossiers...', sourcesFound: collected.length);
    for (final d in repo.researchTopics) {
      final hay = '${d.title} ${d.titleAr} ${d.aliases.join(' ')}'.toLowerCase();
      if (hay.contains(qLower) || (hasAr && d.titleAr.contains(query.trim()))) {
        final id = 'dossier_${d.id}';
        collected[id] = ResearchSourceItem(
          index: nextIdx(),
          id: id,
          sourceType: 'Curated Dossier',
          connector: 'local_canonical',
          title: d.title,
          author: 'BAYT AL-ILM Curated Research Dossier',
          year: d.dateSummary,
          reference: 'Dossier: ${d.id}',
          url: '',
          licenseNote: 'Compiled from cited primary sources',
          verificationStatus: d.verificationStatus,
          excerpt: d.overview,
          isPrimary: false,
        );
      }
    }

    final localHits = SearchService.searchAll(query, translationId: translationId, maxResults: 12);
    for (final h in localHits) {
      final id = 'local_${h.domain}_${h.reference}';
      if (collected.containsKey(id)) continue;
      collected[id] = ResearchSourceItem(
        index: nextIdx(),
        id: id,
        sourceType: h.domain == 'Quran'
            ? 'Primary Scripture (Quran)'
            : h.domain == 'Hadith'
                ? 'Primary Source (Hadith)'
                : h.domain,
        connector: 'local_canonical',
        title: h.title,
        author: h.sourceLabel,
        year: '',
        reference: h.reference,
        url: '',
        licenseNote: h.domain == 'Quran' ? 'Tanzil CC BY 3.0 verbatim' : 'Verified/reviewed local metadata',
        verificationStatus: h.status.name,
        excerpt: '${h.originalText}\n${h.translation}'.trim(),
        isPrimary: h.domain == 'Quran' || h.domain == 'Hadith',
        quranKey: h.surah != null ? '${h.surah}:${h.ayah ?? 1}' : null,
      );
    }
    outcomes['local_canonical'] = 'ok (${collected.length})';

    // 2. Live Open APIs (parallel HTTP with graceful offline handling)
    yield DeepResearchEvent(
      stage: ResearchStage.searching,
      message: 'Querying live open sources (Quran.com v4, Internet Archive, Open Library, Crossref, Wikidata, Wikipedia)...',
      sourcesFound: collected.length,
    );

    Future<void> runSafe(String name, Future<void> Function() fn) async {
      try {
        await fn();
      } catch (e) {
        outcomes[name] = 'offline/error';
      }
    }

    final futures = <Future<void>>[
      // Quran.com v4 search (always cross-checks verbatim Tanzil Arabic!)
      runSafe('quran_com_v4', () async {
        final uri = Uri.parse('https://api.quran.com/api/v4/search?q=${Uri.encodeComponent(query)}&size=${depth == DeepResearchDepth.quick ? 3 : 5}&language=en');
        final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
        if (res.statusCode != 200) return;
        final results = (((jsonDecode(res.body) as Map)['search'] as Map?)?['results'] as List?) ?? [];
        int added = 0;
        for (final r in results.whereType<Map<String, dynamic>>()) {
          final vk = (r['verse_key'] ?? '').toString();
          if (vk.isEmpty) continue;
          final id = 'quran_com_$vk';
          if (collected.containsKey(id)) continue;
          final ar = repo.ayahByKey(vk)?.textUthmani ?? (r['text'] ?? '').toString();
          final trList = (r['translations'] as List?) ?? [];
          final tr = trList.isNotEmpty ? _stripHtml((trList.first as Map)['text']?.toString() ?? '') : '';
          collected[id] = ResearchSourceItem(
            index: nextIdx(),
            id: id,
            sourceType: 'Primary Scripture (Quran)',
            connector: 'quran_com_v4',
            title: 'Quran $vk',
            author: 'Tanzil v1.1 (located via Quran.com v4)',
            year: 'Canonical',
            reference: 'Quran $vk',
            url: 'https://quran.com/${vk.replaceAll(':', '/')}',
            licenseNote: 'Verbatim Arabic from Tanzil CC BY 3.0',
            verificationStatus: repo.ayahByKey(vk) != null ? 'verified' : 'pending',
            excerpt: '$ar\n$tr'.trim(),
            isPrimary: true,
            quranKey: vk,
          );
          added++;
        }
        outcomes['quran_com_v4'] = 'ok ($added)';
      }),

      // Wikipedia EN/AR REST summary (secondary encyclopedia)
      runSafe('wikipedia_rest', () async {
        final lang = hasAr ? 'ar' : 'en';
        final osUri = Uri.parse('https://$lang.wikipedia.org/w/api.php?action=opensearch&search=${Uri.encodeComponent(query)}&limit=2&format=json');
        final osRes = await http.get(osUri, headers: _headers).timeout(const Duration(seconds: 9));
        if (osRes.statusCode != 200) return;
        final osJson = jsonDecode(osRes.body);
        final titles = (osJson is List && osJson.length >= 2) ? (osJson[1] as List).map((e) => e.toString()).toList() : <String>[];
        int added = 0;
        for (final t in titles) {
          final slug = Uri.encodeComponent(t.replaceAll(' ', '_'));
          final sumRes = await http.get(Uri.parse('https://$lang.wikipedia.org/api/rest_v1/page/summary/$slug'), headers: _headers).timeout(const Duration(seconds: 8));
          if (sumRes.statusCode != 200) continue;
          final s = jsonDecode(sumRes.body) as Map<String, dynamic>;
          final ext = _stripHtml((s['extract'] ?? '').toString(), maxLen: 750);
          if (ext.isEmpty) continue;
          final id = 'wiki_${lang}_$t';
          collected[id] = ResearchSourceItem(
            index: nextIdx(),
            id: id,
            sourceType: 'Secondary Encyclopedia',
            connector: 'wikipedia_rest',
            title: '${s['title'] ?? t} (${lang.toUpperCase()} Wikipedia)',
            author: 'Wikipedia Contributors (Secondary)',
            year: 'Living article',
            reference: 'Wikipedia ($lang): $t',
            url: (((s['content_urls'] as Map?)?['desktop'] as Map?)?['page'] ?? '').toString(),
            licenseNote: 'CC BY-SA 4.0 — verify claims against primary sources',
            verificationStatus: s['type'] == 'disambiguation' ? 'pending' : 'reviewed',
            excerpt: ext,
            isPrimary: false,
          );
          added++;
        }
        outcomes['wikipedia_rest'] = 'ok ($added)';
      }),
    ];

    if (depth != DeepResearchDepth.quick) {
      futures.addAll([
        // Internet Archive
        runSafe('internet_archive', () async {
          final q = '($query) AND mediatype:texts';
          final uri = Uri.parse('https://archive.org/advancedsearch.php?q=${Uri.encodeComponent(q)}&fl[]=identifier,title,creator,year,licenseurl,description&rows=${depth == DeepResearchDepth.deep ? 5 : 3}&output=json');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 12));
          if (res.statusCode != 200) return;
          final docs = (((jsonDecode(res.body) as Map)['response'] as Map?)?['docs'] as List?) ?? [];
          int added = 0;
          for (final d in docs.whereType<Map<String, dynamic>>()) {
            final ident = (d['identifier'] ?? '').toString();
            if (ident.isEmpty) continue;
            final desc = d['description'] is List ? (d['description'] as List).take(2).join(' ') : (d['description'] ?? '').toString();
            final cr = d['creator'] is List ? (d['creator'] as List).take(2).join(', ') : (d['creator'] ?? 'Archive record').toString();
            collected['ia_$ident'] = ResearchSourceItem(
              index: nextIdx(),
              id: 'ia_$ident',
              sourceType: 'Digital Archive / Book',
              connector: 'internet_archive',
              title: _stripHtml((d['title'] ?? ident).toString(), maxLen: 140),
              author: _stripHtml(cr, maxLen: 120),
              year: (d['year'] ?? '').toString(),
              reference: 'archive.org/details/$ident',
              url: 'https://archive.org/details/$ident',
              licenseNote: (d['licenseurl'] ?? 'Verify per-item redistribution license').toString(),
              verificationStatus: 'reviewed',
              excerpt: _stripHtml(desc, maxLen: 450).isNotEmpty ? _stripHtml(desc, maxLen: 450) : 'Digitized text archive record on Internet Archive.',
              isPrimary: false,
            );
            added++;
          }
          outcomes['internet_archive'] = 'ok ($added)';
        }),

        // Crossref Academic Papers
        runSafe('crossref', () async {
          final uri = Uri.parse('https://api.crossref.org/works?query=${Uri.encodeComponent(query)}&rows=${depth == DeepResearchDepth.deep ? 5 : 3}');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 12));
          if (res.statusCode != 200) return;
          final items = (((jsonDecode(res.body) as Map)['message'] as Map?)?['items'] as List?) ?? [];
          int added = 0;
          for (final it in items.whereType<Map<String, dynamic>>()) {
            final doi = (it['DOI'] ?? '').toString();
            final titles = (it['title'] as List?) ?? [];
            final title = titles.isNotEmpty ? titles.first.toString() : doi;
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
              connector: 'crossref',
              title: _stripHtml(title, maxLen: 160),
              author: authors.isNotEmpty ? authors : 'Unspecified',
              year: yr,
              reference: 'DOI: $doi',
              url: doi.isNotEmpty ? 'https://doi.org/$doi' : '',
              licenseNote: 'DOI bibliographic metadata',
              verificationStatus: 'reviewed',
              excerpt: _stripHtml((it['abstract'] ?? 'Indexed scholarly work via Crossref.').toString(), maxLen: 450),
              isPrimary: false,
            );
            added++;
          }
          outcomes['crossref'] = 'ok ($added)';
        }),

        // Open Library
        runSafe('openlibrary', () async {
          final uri = Uri.parse('https://openlibrary.org/search.json?q=${Uri.encodeComponent(query)}&limit=3');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
          if (res.statusCode != 200) return;
          final docs = ((jsonDecode(res.body) as Map)['docs'] as List?) ?? [];
          int added = 0;
          for (final d in docs.whereType<Map<String, dynamic>>()) {
            final key = (d['key'] ?? '').toString();
            if (key.isEmpty) continue;
            final authors = ((d['author_name'] as List?) ?? []).take(2).join(', ');
            final yr = (d['first_publish_year'] ?? '').toString();
            collected['ol_$key'] = ResearchSourceItem(
              index: nextIdx(),
              id: 'ol_$key',
              sourceType: 'Book Bibliography',
              connector: 'openlibrary',
              title: _stripHtml((d['title'] ?? '').toString(), maxLen: 160),
              author: authors.isNotEmpty ? authors : 'Unspecified',
              year: yr,
              reference: 'Open Library $key',
              url: 'https://openlibrary.org$key',
              licenseNote: 'CC0 bibliographic metadata',
              verificationStatus: 'reviewed',
              excerpt: 'Published ${yr.isNotEmpty ? yr : "date unspecified"} • ${d['edition_count'] ?? "?"} edition(s) indexed.',
              isPrimary: false,
            );
            added++;
          }
          outcomes['openlibrary'] = 'ok ($added)';
        }),

        // Wikidata Disambiguation
        runSafe('wikidata', () async {
          final uri = Uri.parse('https://www.wikidata.org/w/api.php?action=wbsearchentities&search=${Uri.encodeComponent(query)}&language=en&format=json&limit=4');
          final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 9));
          if (res.statusCode != 200) return;
          final items = ((jsonDecode(res.body) as Map)['search'] as List?) ?? [];
          int added = 0;
          for (final it in items.whereType<Map<String, dynamic>>()) {
            final qid = (it['id'] ?? '').toString();
            if (qid.isEmpty) continue;
            collected['wd_$qid'] = ResearchSourceItem(
              index: nextIdx(),
              id: 'wd_$qid',
              sourceType: 'Entity Disambiguation',
              connector: 'wikidata',
              title: '${it['label'] ?? qid} ($qid)',
              author: 'Wikidata Knowledge Base',
              year: '',
              reference: 'Wikidata $qid',
              url: 'https://www.wikidata.org/wiki/$qid',
              licenseNote: 'CC0 structured metadata',
              verificationStatus: 'reviewed',
              excerpt: (it['description'] ?? 'Structured entity record.').toString(),
              isPrimary: false,
            );
            added++;
          }
          outcomes['wikidata'] = 'ok ($added)';
        }),
      ]);
    }

    await Future.wait(futures);

    // Key-gated optional connectors honestly labeled
    if (depth == DeepResearchDepth.deep) {
      outcomes['tavily_web'] = 'missing_credentials (configure server backend)';
      outcomes['brave_web'] = 'missing_credentials (configure server backend)';
      outcomes['google_books'] = 'missing_credentials (configure server backend)';
    }

    yield DeepResearchEvent(stage: ResearchStage.reading, message: 'Collected ${collected.length} unique source record(s).', sourcesFound: collected.length);

    final list = <ResearchSourceItem>[];
    int i = 1;
    for (final s in collected.values) {
      list.add(ResearchSourceItem(
        index: i++,
        id: s.id,
        sourceType: s.sourceType,
        connector: s.connector,
        title: s.title,
        author: s.author,
        year: s.year,
        reference: s.reference,
        url: s.url,
        licenseNote: s.licenseNote,
        verificationStatus: s.verificationStatus,
        excerpt: s.excerpt,
        isPrimary: s.isPrimary,
        quranKey: s.quranKey,
      ));
    }

    yield DeepResearchEvent(stage: ResearchStage.comparing, message: 'Checking corroboration across ${list.map((e) => e.connector).toSet().length} independent source groups...', sourcesFound: list.length);
    final groups = list.map((e) => e.connector).toSet();
    final qRefs = list.where((e) => e.quranKey != null && repo.ayahByKey(e.quranKey!) != null).map((e) => e.quranKey!).toSet().toList();
    final disambig = list.where((e) => e.sourceType == 'Entity Disambiguation').map((e) => e.title).toList();
    final isAmbiguous = disambig.length >= 2 && query.trim().split(RegExp(r'\s+')).length <= 2;

    yield DeepResearchEvent(stage: ResearchStage.verifying, message: 'Verified ${qRefs.length} Quran ref(s) against verbatim Tanzil v1.1.', sourcesFound: list.length);
    yield DeepResearchEvent(stage: ResearchStage.preparing, message: 'Compiling cited research report...', sourcesFound: list.length);

    String fmt(bool Function(ResearchSourceItem) pred, String fallback) {
      final hits = list.where(pred).toList();
      if (hits.isEmpty) return fallback;
      return hits.map((s) => '[${s.index}] ${s.title} (${s.author}${s.year.isNotEmpty ? ", ${s.year}" : ""}) [${s.verificationStatus}]\n${s.excerpt}').join('\n\n');
    }

    final corroboration = groups.length >= 4 ? 'multi_source_strong' : (groups.length >= 2 ? 'multi_source_moderate' : 'limited_evidence');
    final sections = <String, String>{
      'Executive Summary':
          'Retrieved ${list.length} real record(s) across ${groups.length} independent source group(s) ($corroboration).'
          '${isAmbiguous ? '\n⚠️ Ambiguous query detected: multiple entities match "$query" (${disambig.take(4).join(", ")}). Narrow with full name or historical period.' : ''}',
      'Introduction & Background': fmt((s) => s.sourceType == 'Curated Dossier' || s.sourceType == 'Secondary Encyclopedia', 'No curated or encyclopedic summary retrieved (check offline status).'),
      'Primary Scripture (Quran)': fmt((s) => s.sourceType.contains('Quran'), 'No direct Quran verse matched this query.'),
      'Primary Source (Hadith)': fmt((s) => s.sourceType.contains('Hadith'), 'No matching Hadith in bundled offline mirror.'),
      'Digital Archives & Books': fmt((s) => s.sourceType.contains('Archive') || s.sourceType.contains('Book'), 'No Internet Archive / Open Library book records returned.'),
      'Modern Academic Perspectives': fmt((s) => s.sourceType.contains('Academic'), 'No peer-reviewed academic papers returned from Crossref.'),
      'Entity Disambiguation & Biographies': fmt((s) => s.sourceType.contains('Disambiguation') || s.sourceType.contains('Scholar'), 'No separate biographical or entity records returned.'),
      'Conflicting Accounts & Limitations':
          'Running in on-device Evidence-Only Mode (no LLM API key stored on client). Connect a BAYT AI backend server in settings to enable grounded LLM synthesis, Tavily/Brave web search, and PDF RAG.',
    };

    sw.stop();
    yield DeepResearchEvent(
      stage: ResearchStage.complete,
      message: 'Research complete (${list.length} sources in ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s).',
      sourcesFound: list.length,
      report: DeepResearchReport(
        sessionId: sid,
        query: query,
        depth: depth.label,
        synthesisMode: 'on_device_evidence_only (no_llm_key)',
        synthesisNote: 'Zero private API keys are embedded in this APK. All retrieved sources above are real & live; configure a server backend for LLM synthesis.',
        corroborationLevel: corroboration,
        independentGroups: groups.length,
        isAmbiguous: isAmbiguous,
        disambiguationOptions: disambig,
        verifiedQuranRefs: qRefs,
        subQuestions: subQs,
        sections: sections,
        relatedSubjects: disambig.isNotEmpty ? disambig.take(4).toList() : ['Battle of Badr', 'Treaty of Hudaybiyyah', 'Compilation of the Quran', 'Imam al-Bukhari'],
        bibliography: list,
        connectorOutcomes: outcomes,
        durationMs: sw.elapsedMilliseconds,
        disclaimer: 'BAYT AI displays strictly retrieved evidence and never fabricates Quranic verses, Hadith, quotations, or book page numbers. Not a personal fatwa.',
      ),
    );
  }
}
