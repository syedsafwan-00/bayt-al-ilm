import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'content_repository.dart';
import 'search_service.dart';

enum DeepResearchDepth {
  quick('Quick'),
  detailed('Detailed'),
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
  preparing('Writing answer'),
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

  Map<String, dynamic> toJson() => {
        'index': index,
        'id': id,
        'sourceType': sourceType,
        'sourceCategory': sourceCategory,
        'sourceLabel': sourceLabel,
        'priorityRank': priorityRank,
        'connector': connector,
        'title': title,
        'author': author,
        'year': year,
        'reference': reference,
        'url': url,
        'licenseNote': licenseNote,
        'verificationStatus': verificationStatus,
        'excerpt': excerpt,
        'isPrimary': isPrimary,
        'quranKey': quranKey,
        'grading': grading,
      };

  factory ResearchSourceItem.fromBackendJson(Map<String, dynamic> j, int fallbackIdx) {
    final ref = (j['reference'] ?? '').toString();
    String? qk = j['quranKey']?.toString();
    if (qk == null || qk.isEmpty) {
      final cleanRef = ref.replaceFirst("Qur'an ", '').replaceFirst('Quran ', '').trim();
      if (RegExp(r'^\d{1,3}:\d{1,3}$').hasMatch(cleanRef)) qk = cleanRef;
    }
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
      index: (j['citationIndex'] as int?) ?? (j['index'] as int?) ?? fallbackIdx,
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
  final String language;
  final String intent;
  final String? activeEntityId;
  final String? activeEntityName;
  final String depth;
  final String synthesisMode;
  final String answerMd;
  final List<String> verifiedQuranRefs;
  final List<String> suggestedFollowups;
  final List<ResearchSourceItem> bibliography;
  final Map<String, String> connectorOutcomes;
  final int durationMs;
  final String disclaimer;

  const DeepResearchReport({
    required this.sessionId,
    required this.query,
    this.queryType = 'religious',
    this.language = 'en',
    this.intent = 'explain',
    this.activeEntityId,
    this.activeEntityName,
    required this.depth,
    required this.synthesisMode,
    required this.answerMd,
    required this.verifiedQuranRefs,
    this.suggestedFollowups = const [],
    required this.bibliography,
    required this.connectorOutcomes,
    required this.durationMs,
    required this.disclaimer,
  });

  String toMarkdown() {
    final buf = StringBuffer()
      ..writeln('# $query')
      ..writeln(answerMd)
      ..writeln('\n## Sources & Citations');
    for (final s in bibliography) {
      buf.writeln('[${s.index}] [${s.sourceLabel}] ${s.title} — ${s.author} | ${s.reference} ${s.url}');
    }
    buf.writeln('\n---\n$disclaimer');
    return buf.toString();
  }
}

class ChatMessageModel {
  final String role; // 'user' | 'assistant'
  final String text;
  final String language;
  final String? queryType;
  final String? synthesisMode;
  final String? activeEntity;
  final List<ResearchSourceItem> sources;
  final List<String> verifiedQuranRefs;
  final List<String> followups;
  final String disclaimer;
  final String createdAt;

  ChatMessageModel({
    required this.role,
    required this.text,
    this.language = 'en',
    this.queryType,
    this.synthesisMode,
    this.activeEntity,
    this.sources = const [],
    this.verifiedQuranRefs = const [],
    this.followups = const [],
    this.disclaimer = '',
    String? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toJson() => {
        'role': role,
        'text': text,
        'language': language,
        'queryType': queryType,
        'synthesisMode': synthesisMode,
        'activeEntity': activeEntity,
        'sources': sources.map((s) => s.toJson()).toList(),
        'verifiedQuranRefs': verifiedQuranRefs,
        'followups': followups,
        'disclaimer': disclaimer,
        'createdAt': createdAt,
      };

  factory ChatMessageModel.fromJson(Map<String, dynamic> j) => ChatMessageModel(
        role: (j['role'] ?? 'user').toString(),
        text: (j['text'] ?? '').toString(),
        language: (j['language'] ?? 'en').toString(),
        queryType: j['queryType']?.toString(),
        synthesisMode: j['synthesisMode']?.toString(),
        activeEntity: j['activeEntity']?.toString(),
        sources: ((j['sources'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList()
            .asMap()
            .entries
            .map((e) => ResearchSourceItem.fromBackendJson(e.value, e.key + 1))
            .toList(),
        verifiedQuranRefs: ((j['verifiedQuranRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
        followups: ((j['followups'] as List?) ?? []).map((e) => e.toString()).toList(),
        disclaimer: (j['disclaimer'] ?? '').toString(),
        createdAt: j['createdAt']?.toString(),
      );
}

class ConversationModel {
  final String id;
  String title;
  String? activeEntityId;
  String? activeEntityName;
  String preferredLang;
  List<ChatMessageModel> messages;
  String updatedAt;

  ConversationModel({
    required this.id,
    required this.title,
    this.activeEntityId,
    this.activeEntityName,
    this.preferredLang = 'auto',
    List<ChatMessageModel>? messages,
    String? updatedAt,
  })  : messages = messages ?? [],
        updatedAt = updatedAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'activeEntityId': activeEntityId,
        'activeEntityName': activeEntityName,
        'preferredLang': preferredLang,
        'messages': messages.map((m) => m.toJson()).toList(),
        'updatedAt': updatedAt,
      };

  factory ConversationModel.fromJson(Map<String, dynamic> j) => ConversationModel(
        id: (j['id'] ?? 'conv_0').toString(),
        title: (j['title'] ?? 'New Research').toString(),
        activeEntityId: j['activeEntityId']?.toString(),
        activeEntityName: j['activeEntityName']?.toString(),
        preferredLang: (j['preferredLang'] ?? 'auto').toString(),
        messages: ((j['messages'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ChatMessageModel.fromJson)
            .toList(),
        updatedAt: j['updatedAt']?.toString(),
      );
}

class DeepResearchEvent {
  final ResearchStage stage;
  final String message;
  final int sourcesFound;
  final String? delta;
  final String? synthesisMode;
  final DeepResearchReport? report;

  const DeepResearchEvent({
    required this.stage,
    required this.message,
    this.sourcesFound = 0,
    this.delta,
    this.synthesisMode,
    this.report,
  });
}

/// BAYT AL-ILM Conversational Islamic AI & Verified Deep Research Client.
/// - Connects to free-tier backend (Gemini 3.5 Flash-Lite / Groq / Cerebras / Cloudflare / Ollama) with real SSE/NDJSON streaming.
/// - Falls back honestly offline to local Knowledge Graph + coreference + Tanzil/Hadith/Tafsir narrative synthesis.
/// - Zero API keys embedded in APK; Wikipedia excluded as Islamic authority; Bible excluded outside comparative mode.
class DeepResearchService {
  static const String insufficientEvidenceMessage = 'Reliable Islamic sources for a complete answer could not be verified.';
  static const _prefUrl = 'bayt_ai_backend_url';
  static const _prefToken = 'bayt_ai_backend_token';
  static const _prefConvs = 'bayt_ai_conversations_v2';
  static const Map<String, String> _headers = {
    'User-Agent': 'BaytAlIlm-Android/1.5 (Islamic conversational research)',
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
    'complete', 'kya', 'kaun', 'tha', 'thay', 'unke', 'uske',
  };

  static const Map<String, String> _multilingualAliases = {
    'abu hanifa': 'abu_hanifa',
    'abu hanifah': 'abu_hanifa',
    'imam azam': 'abu_hanifa',
    'ابو حنیفہ': 'abu_hanifa',
    'أبو حنيفة': 'abu_hanifa',
    'अबू हनीफा': 'abu_hanifa',
    'imam malik': 'imam_malik',
    'امام مالک': 'imam_malik',
    'imam shafi': 'imam_shafii',
    'امام شافعی': 'imam_shafii',
    'imam ahmad': 'ahmad_hanbal',
    'imam bukhari': 'al_bukhari',
    'امام بخاری': 'al_bukhari',
    'imam ghazali': 'al_ghazali',
    'prophet adam': 'prophet_adam',
    'adam': 'prophet_adam',
    'حضرت آدم': 'prophet_adam',
    'آدم': 'prophet_adam',
    'prophet ibrahim': 'prophet_ibrahim',
    'ibrahim': 'prophet_ibrahim',
    'إبراهيم': 'prophet_ibrahim',
    'khalid': 'khalid_walid',
    'salahuddin': 'salahuddin_ayyubi',
    'badr': 'badr',
  };

  static String detectLanguage(String text, {String preferred = 'auto'}) {
    if (preferred != 'auto' && ['en', 'ar', 'ur', 'hi', 'ur_Latn'].contains(preferred)) return preferred;
    if (RegExp(r'[\u0900-\u097F]').hasMatch(text)) return 'hi';
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(text)) {
      return RegExp(r'[ٹڈڑےپچژگںہ]').hasMatch(text) ? 'ur' : 'ar';
    }
    const romanUrdu = {'kya', 'kaun', 'kon', 'tha', 'thay', 'unke', 'uske', 'ustad', 'shagird', 'khidmat', 'batao', 'samjhao', 'farq', 'aur', 'mein', 'asan'};
    final words = RegExp(r"[a-z']+").allMatches(text.toLowerCase()).map((m) => m.group(0)!).toSet();
    return words.intersection(romanUrdu).length >= 2 ? 'ur_Latn' : 'en';
  }

  static String detectIntent(String query) {
    final ql = query.toLowerCase();
    if (RegExp(r'\b(teacher|teachers|ustad|ustaad|shuyukh)\b|اساتذہ|استاد|شيوخ|शिक्षक').hasMatch(ql)) return 'teachers';
    if (RegExp(r'\b(student|students|shagird|disciple)\b|شاگرد|تلاميذ|शिष्य').hasMatch(ql)) return 'students';
    if (RegExp(r'\b(book|books|works|kitab|authored)\b|کتاب|كتب').hasMatch(ql)) return 'works';
    if (RegExp(r'\b(contribute|contribution|contributions|legacy|khidmat)\b|خدمات|مساهمات').hasMatch(ql)) return 'contributions';
    if (RegExp(r'\b(simple|simpler|easy words|asan)\b|آسان').hasMatch(ql)) return 'simplify';
    if (RegExp(r'\b(continue|go on|mazeed|aage)\b|مزید').hasMatch(ql)) return 'continue';
    return 'explain';
  }

  static String classifyQuery(String query) {
    final ql = query.toLowerCase();
    if (_comparativeKeywords.any((k) => ql.contains(k))) return 'comparative';
    if (RegExp(r'\b(difference between|differences between|asr prayer|salah|namaz|fasting|zakat|hajj|wudu|sahih and hasan|hadith grade|surah|tafsir|four sunni schools|madhahib)\b').hasMatch(ql)) {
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

  static Future<String> getBackendUrl() async => (await SharedPreferences.getInstance()).getString(_prefUrl) ?? '';
  static Future<String> getBackendToken() async => (await SharedPreferences.getInstance()).getString(_prefToken) ?? '';

  static Future<void> saveBackendConfig(String url, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrl, url.trim());
    await prefs.setString(_prefToken, token.trim());
  }

  static Future<List<ConversationModel>> loadConversations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefConvs);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).whereType<Map<String, dynamic>>().map(ConversationModel.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveConversations(List<ConversationModel> convs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefConvs, jsonEncode(convs.take(30).map((c) => c.toJson()).toList()));
  }

  static String _stripHtml(String s, {int maxLen = 700}) {
    final clean = s.replaceAll(RegExp(r'<[^>]+>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean.length > maxLen ? '${clean.substring(0, maxLen)}...' : clean;
  }

  static String? _resolveEntityId(String query, String? activeEntityId) {
    final ql = query.toLowerCase();
    for (final e in _multilingualAliases.entries) {
      if (ql.contains(e.key) || query.contains(e.key)) return e.value;
    }
    return activeEntityId;
  }

  static Stream<DeepResearchEvent> runResearch({
    required String query,
    required DeepResearchDepth depth,
    String? sessionId,
    String? activeEntityId,
    String preferredLanguage = 'auto',
    List<ResearchSourceItem> priorSources = const [],
    String translationId = 'eng_pickthall',
  }) async* {
    final backendUrl = await getBackendUrl();
    final backendToken = await getBackendToken();

    // MODE A: Real Backend Streaming (Gemini 3.5 Flash-Lite / Groq / Cerebras / Cloudflare / Ollama)
    if (backendUrl.isNotEmpty) {
      yield const DeepResearchEvent(stage: ResearchStage.understanding, message: 'Connecting to BAYT AL-ILM AI backend...');
      try {
        final uri = Uri.parse('${backendUrl.replaceAll(RegExp(r'/$'), '')}/api/chat/stream');
        final req = http.Request('POST', uri)
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode({
            'query': query,
            'depth': depth.name,
            'sessionId': sessionId,
            'language': preferredLanguage,
          });
        if (backendToken.isNotEmpty) req.headers['Authorization'] = 'Bearer $backendToken';
        final streamed = await req.send().timeout(const Duration(seconds: 65));
        if (streamed.statusCode != 200) throw Exception('Backend HTTP ${streamed.statusCode}');
        String synthMode = 'backend';
        await for (final line in streamed.stream.transform(utf8.decoder).transform(const LineSplitter())) {
          if (line.trim().isEmpty) continue;
          final ev = jsonDecode(line) as Map<String, dynamic>;
          final kind = ev['event'];
          if (kind == 'progress') {
            yield DeepResearchEvent(
              stage: ResearchStage.fromBackend((ev['stage'] ?? '').toString()),
              message: (ev['message'] ?? '').toString(),
              sourcesFound: (ev['sourcesFound'] as int?) ?? 0,
            );
          } else if (kind == 'meta') {
            synthMode = (ev['synthesisMode'] ?? 'backend').toString();
            yield DeepResearchEvent(stage: ResearchStage.preparing, message: 'Streaming from $synthMode...', synthesisMode: synthMode);
          } else if (kind == 'delta') {
            yield DeepResearchEvent(stage: ResearchStage.preparing, message: 'Generating answer...', delta: (ev['text'] ?? '').toString(), synthesisMode: synthMode);
          } else if (kind == 'complete') {
            final rep = ev['report'] as Map<String, dynamic>;
            final ver = (rep['verification'] as Map<String, dynamic>?) ?? {};
            final bibList = ((rep['bibliography'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
            final bib = [for (int i = 0; i < bibList.length; i++) ResearchSourceItem.fromBackendJson(bibList[i], i + 1)];
            yield DeepResearchEvent(
              stage: ResearchStage.complete,
              message: 'Answer complete (${bib.length} verified sources).',
              sourcesFound: bib.length,
              synthesisMode: (rep['synthesisMode'] ?? synthMode).toString(),
              report: DeepResearchReport(
                sessionId: (rep['sessionId'] ?? sessionId ?? 'srv').toString(),
                query: query,
                queryType: (rep['queryType'] ?? ver['queryType'] ?? classifyQuery(query)).toString(),
                language: (rep['language'] ?? detectLanguage(query, preferred: preferredLanguage)).toString(),
                intent: (rep['intent'] ?? detectIntent(query)).toString(),
                activeEntityName: rep['activeEntity']?.toString(),
                depth: depth.label,
                synthesisMode: (rep['synthesisMode'] ?? synthMode).toString(),
                answerMd: (rep['answerMd'] ?? '').toString(),
                verifiedQuranRefs: ((ver['verifiedQuranRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
                suggestedFollowups: ((rep['suggestedFollowups'] as List?) ?? []).map((e) => e.toString()).toList(),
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
        yield DeepResearchEvent(stage: ResearchStage.searching, message: 'Backend offline ($e) — switching transparently to on-device Islamic Knowledge Engine.');
      }
    }

    // MODE B: On-Device Conversational Islamic Knowledge Engine (zero keys, zero Wikipedia, zero Bible)
    final sw = Stopwatch()..start();
    final sid = sessionId ?? 'chat_${DateTime.now().millisecondsSinceEpoch}';
    final repo = ContentRepository.instance;
    final lang = detectLanguage(query, preferred: preferredLanguage);
    final intent = detectIntent(query);
    final effEntId = _resolveEntityId(query, activeEntityId);
    final matchedScholar = effEntId != null ? repo.scholars.where((s) => s.id == effEntId).firstOrNull : null;
    final matchedPer = effEntId != null ? repo.personalities.where((p) => p.id == effEntId).firstOrNull : null;
    final entName = matchedScholar?.nameEn ?? matchedPer?.name;
    final effectiveQuery = (entName != null && (intent == 'teachers' || intent == 'students' || intent == 'works' || intent == 'contributions')) ? entName : query;
    final qType = classifyQuery(effectiveQuery);
    final qLower = effectiveQuery.toLowerCase();
    final tokens = qLower
        .replaceAll(RegExp(r"[^a-z0-9\u0600-\u06FF\s:'-]"), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 3 && !_stopwords.contains(t))
        .toList();

    yield DeepResearchEvent(
      stage: ResearchStage.understanding,
      message: '[$lang • ${qType.toUpperCase()} • ${intent.toUpperCase()}]${entName != null ? " Context: $entName" : ""}',
    );

    final collected = <String, ResearchSourceItem>{};
    final outcomes = <String, String>{'wikipedia_rest': 'disabled_by_policy (not an Islamic authority)'};
    int nextIdx() => collected.length + 1;
    final matchedQKeys = <String>[];

    void addQuran(String key, {String connector = 'local_canonical'}) {
      final ay = repo.ayahByKey(key);
      if (ay == null || collected.containsKey('quran_$key')) return;
      final surah = repo.surahByNumber(ay.surah);
      final tr = repo.getLoadedTranslation(translationId)?.verses[key] ?? '';
      collected['quran_$key'] = ResearchSourceItem(
        index: nextIdx(),
        id: 'quran_$key',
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
      if (!matchedQKeys.contains(key)) matchedQKeys.add(key);
    }

    yield DeepResearchEvent(stage: ResearchStage.searching, message: 'Searching verified local Qur\'an, Hadith, Tafsir, Scholars & Personalities...');

    // Local verified QA dossiers (Prophet Adam, Ibrahim, Al-Kahf, Sahih vs Hasan, Hanafi vs Shafi'i Asr, Four Sunni Schools)
    for (final t in repo.islamicQaTopics) {
      final aliases = ((t['aliases'] as List?) ?? []).map((e) => e.toString().toLowerCase()).toList();
      final hay = '${t['title']} ${t['titleAr']} ${aliases.join(' ')}'.toLowerCase();
      final hit = aliases.any((a) => a.length >= 4 && qLower.contains(a)) ||
          (qLower.length >= 4 && hay.contains(qLower)) ||
          (tokens.isNotEmpty && tokens.where((tok) => hay.contains(tok)).length >= (tokens.length == 1 ? 1 : 2));
      if (!hit) continue;
      for (final qr in ((t['quranRefs'] as List?) ?? []).take(6)) {
        addQuran(qr.toString());
      }
      for (final hr in ((t['hadithRefs'] as List?) ?? []).whereType<Map<String, dynamic>>()) {
        final ref = (hr['reference'] ?? '').toString();
        final col = (hr['collection'] ?? 'Hadith').toString();
        collected['qa_hadith_$col:$ref'] = ResearchSourceItem(
          index: nextIdx(),
          id: 'qa_hadith_$col:$ref',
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
          licenseNote: 'Grade: ${hr['grade'] ?? ''}',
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
        author: 'Compiled from verified Islamic primary sources',
        year: 'Classical',
        reference: (t['title'] ?? '').toString(),
        url: '',
        licenseNote: 'Disputed/Isra\'iliyyat details explicitly separated',
        verificationStatus: (t['verificationStatus'] ?? 'verified').toString(),
        excerpt: '${t['summary'] ?? ''}\n\n${t['tafsirNotes'] ?? ''}'
            '${((t['disputedPoints'] as List?) ?? []).isNotEmpty ? '\n\nScholarly Nuances:\n• ${(t['disputedPoints'] as List).join('\n• ')}' : ''}',
        isPrimary: false,
      );
    }

    if (matchedScholar != null) {
      collected['sch_${matchedScholar.id}'] = ResearchSourceItem(
        index: nextIdx(),
        id: 'sch_${matchedScholar.id}',
        sourceType: 'Classical Biography',
        sourceCategory: 'Biographies',
        sourceLabel: IslamicSourceLabels.historical,
        priorityRank: 4,
        connector: 'local_canonical',
        title: matchedScholar.nameEn,
        author: 'Scholars Catalogue',
        year: '${matchedScholar.birthHijri} – ${matchedScholar.deathHijri}',
        reference: 'Scholar: ${matchedScholar.id} (${matchedScholar.region})',
        url: '',
        licenseNote: 'Reviewed historical metadata',
        verificationStatus: matchedScholar.verificationStatus,
        excerpt: '${matchedScholar.bio}\nTeachers: ${matchedScholar.teachers.join(", ")}\nStudents: ${matchedScholar.students.join(", ")}',
        isPrimary: false,
      );
    }

    if (matchedPer != null) {
      for (final qr in matchedPer.quranRefs.take(4)) {
        addQuran(qr);
      }
      collected['per_${matchedPer.id}'] = ResearchSourceItem(
        index: nextIdx(),
        id: 'per_${matchedPer.id}',
        sourceType: 'Islamic Biography',
        sourceCategory: 'Biographies',
        sourceLabel: IslamicSourceLabels.historical,
        priorityRank: 4,
        connector: 'local_canonical',
        title: '${matchedPer.name} — ${matchedPer.fullName}',
        author: 'Personalities Catalogue',
        year: matchedPer.birthDeath,
        reference: 'Biography: ${matchedPer.id}',
        url: '',
        licenseNote: 'Reviewed Islamic references',
        verificationStatus: matchedPer.status,
        excerpt: '${matchedPer.significance}\n${matchedPer.contributions}\nTeachers: ${matchedPer.teachers.join(", ")}\nStudents: ${matchedPer.students.join(", ")}',
        isPrimary: false,
      );
    }

    // Dossiers & Universal Search
    for (final d in repo.researchTopics) {
      final hay = '${d.title} ${d.titleAr} ${d.aliases.join(' ')}'.toLowerCase();
      if (hay.contains(qLower) || tokens.any((t) => t.length >= 4 && hay.contains(t))) {
        for (final qr in d.quranRefs.take(4)) {
          addQuran(qr.ref);
        }
        collected['dos_${d.id}'] = ResearchSourceItem(
          index: nextIdx(),
          id: 'dos_${d.id}',
          sourceType: 'Curated Dossier',
          sourceCategory: 'Islamic history',
          sourceLabel: IslamicSourceLabels.historical,
          priorityRank: 5,
          connector: 'local_canonical',
          title: d.title,
          author: 'BAYT AL-ILM Research Dossier',
          year: d.dateSummary,
          reference: 'Dossier: ${d.id}',
          url: '',
          licenseNote: 'Primary-source compiled',
          verificationStatus: d.verificationStatus,
          excerpt: d.overview,
          isPrimary: false,
        );
      }
    }

    for (final h in SearchService.searchAll(effectiveQuery, translationId: translationId, maxResults: 8)) {
      if (qType != 'comparative' && h.domain == 'Comparative') continue;
      if (h.domain == 'Quran' && h.surah != null) {
        addQuran('${h.surah}:${h.ayah ?? 1}');
        continue;
      }
      final id = 'loc_${h.domain}_${h.reference}';
      if (collected.containsKey(id)) continue;
      collected[id] = ResearchSourceItem(
        index: nextIdx(),
        id: id,
        sourceType: h.domain,
        sourceCategory: h.domain,
        sourceLabel: h.domain == 'Hadith' ? IslamicSourceLabels.hadith : IslamicSourceLabels.historical,
        priorityRank: h.domain == 'Hadith' ? 2 : 4,
        connector: 'local_canonical',
        title: h.title,
        author: h.sourceLabel,
        year: '',
        reference: h.reference,
        url: '',
        licenseNote: 'Local canonical catalogue',
        verificationStatus: h.status.name,
        excerpt: '${h.originalText}\n${h.translation}'.trim(),
        isPrimary: h.domain == 'Hadith',
      );
    }

    // Live Tafsir Ibn Kathir for top matched Qur'an ayah (skip for pure teacher/student lookups!)
    if (matchedQKeys.isNotEmpty && !(entName != null && (intent == 'teachers' || intent == 'students'))) {
      try {
        final parts = matchedQKeys.first.split(':');
        final s = int.parse(parts[0]);
        final a = int.parse(parts[1]);
        final res = await http.get(Uri.parse('https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/en-tafisr-ibn-kathir/$s.json'), headers: _headers).timeout(const Duration(seconds: 7));
        if (res.statusCode == 200) {
          final raw = jsonDecode(res.body);
          final arr = (raw is Map ? (raw['ayahs'] as List?) : (raw as List?)) ?? [];
          final hit = arr.whereType<Map<String, dynamic>>().where((x) => (x['ayah'] as num?)?.toInt() == a).firstOrNull;
          if (hit != null && hit['text'] != null) {
            collected['tafsir_ik_${matchedQKeys.first}'] = ResearchSourceItem(
              index: nextIdx(),
              id: 'tafsir_ik_${matchedQKeys.first}',
              sourceType: 'Classical Tafsir (Ibn Kathir)',
              sourceCategory: 'Tafsir',
              sourceLabel: IslamicSourceLabels.tafsir,
              priorityRank: 3,
              connector: 'tafsir_api_ibn_kathir',
              title: "Tafsir Ibn Kathir — Qur'an ${matchedQKeys.first}",
              author: "Hafiz Isma'il ibn Kathir (d. 774 AH)",
              year: '14th c. CE',
              reference: 'Tafsir Ibn Kathir, Surah $s, Ayah $a',
              url: 'https://quran.com/$s:$a/tafsirs/en-tafisr-ibn-kathir',
              licenseNote: 'Classical Tafsir via spa5k/tafsir_api',
              verificationStatus: 'reviewed',
              excerpt: _stripHtml(hit['text'].toString(), maxLen: 850),
              isPrimary: false,
              quranKey: matchedQKeys.first,
            );
            outcomes['tafsir_api_ibn_kathir'] = 'ok (1)';
          }
        }
      } catch (_) {
        outcomes['tafsir_api_ibn_kathir'] = 'offline';
      }
    }

    outcomes['local_canonical'] = 'ok (${collected.length})';
    final sorted = collected.values.toList()..sort((a, b) => a.priorityRank.compareTo(b.priorityRank));
    final bib = <ResearchSourceItem>[
      for (int i = 0; i < sorted.length; i++)
        ResearchSourceItem(
          index: i + 1, id: sorted[i].id, sourceType: sorted[i].sourceType,
          sourceCategory: sorted[i].sourceCategory, sourceLabel: sorted[i].sourceLabel,
          priorityRank: sorted[i].priorityRank, connector: sorted[i].connector,
          title: sorted[i].title, author: sorted[i].author, year: sorted[i].year,
          reference: sorted[i].reference, url: sorted[i].url, licenseNote: sorted[i].licenseNote,
          verificationStatus: sorted[i].verificationStatus, excerpt: sorted[i].excerpt,
          isPrimary: sorted[i].isPrimary, quranKey: sorted[i].quranKey, grading: sorted[i].grading,
        ),
    ];

    // Compose intent-aware conversational narrative!
    final buf = StringBuffer();
    if (bib.isEmpty && matchedScholar == null && matchedPer == null) {
      buf.writeln(insufficientEvidenceMessage);
      buf.writeln('\nYour offline library did not contain verified Islamic sources for "$query". Connect your BAYT AI server with a free Google Gemini API key (`GEMINI_API_KEY`) for deeper conversational synthesis.');
    } else if ((matchedScholar != null || matchedPer != null) && (intent == 'teachers' || intent == 'students' || intent == 'works' || intent == 'contributions')) {
      final nm = matchedScholar?.nameEn ?? matchedPer!.name;
      final teachers = matchedScholar?.teachers ?? matchedPer!.teachers;
      final students = matchedScholar?.students ?? matchedPer!.students;
      if (intent == 'teachers') {
        buf.writeln('### Teachers of $nm');
        buf.writeln(teachers.isNotEmpty ? teachers.map((t) => '- **$t**').join('\n') : 'No specific teacher records stored locally.');
      } else if (intent == 'students') {
        buf.writeln('### Notable Students of $nm');
        buf.writeln(students.isNotEmpty ? students.map((t) => '- **$t**').join('\n') : 'No specific student records stored locally.');
      } else if (intent == 'works') {
        buf.writeln('### Major Works of $nm');
        if (matchedScholar != null && matchedScholar.works.isNotEmpty) {
          buf.writeln(matchedScholar.works.map((w) => '- **${w.title}** (${w.discipline}) — *${w.attribution}*').join('\n'));
        } else {
          buf.writeln((matchedPer?.books ?? []).map((b) => '- **$b**').join('\n'));
        }
      } else {
        buf.writeln('### Contributions of $nm');
        buf.writeln(matchedScholar?.bio ?? matchedPer?.contributions ?? '');
      }
      if (lang == 'ur_Latn') buf.writeln('\n*(Roman Urdu context kept for $nm — connect free GEMINI_API_KEY on server for full conversational Urdu/Roman Urdu prose.)*');
    } else {
      final quran = bib.where((s) => s.sourceCategory == "Qur'an").toList();
      final hadith = bib.where((s) => s.sourceCategory == 'Hadith').toList();
      final tafsir = bib.where((s) => s.sourceCategory == 'Tafsir' || s.sourceType.contains('Tafsir')).toList();
      final hist = bib.where((s) => s.sourceLabel == IslamicSourceLabels.historical).toList();
      if (matchedScholar != null) {
        buf.writeln('### ${matchedScholar.nameEn} (${matchedScholar.nameAr})');
        buf.writeln('**Period:** ${matchedScholar.birthHijri} – ${matchedScholar.deathHijri} (${matchedScholar.region})\n\n${matchedScholar.bio}');
        if (matchedScholar.teachers.isNotEmpty) buf.writeln('\n**Teachers:** ${matchedScholar.teachers.join(", ")}');
        if (matchedScholar.students.isNotEmpty) buf.writeln('**Students:** ${matchedScholar.students.join(", ")}');
      } else {
        buf.writeln('### $query');
      }
      if (tafsir.isNotEmpty) {
        buf.writeln('\n#### Classical Tafsir & Scholarly Summary');
        for (final s in tafsir.take(2)) {
          buf.writeln('**[${s.index}] ${s.title}**\n${s.excerpt}\n');
        }
      }
      if (quran.isNotEmpty) {
        buf.writeln("#### Primary Qur'anic Evidence");
        for (final s in quran.take(3)) {
          buf.writeln('**[${s.index}] ${s.title}**\n${s.excerpt}\n');
        }
      }
      if (hadith.isNotEmpty) {
        buf.writeln('#### Authentic Hadith References');
        for (final s in hadith.take(2)) {
          buf.writeln('**[${s.index}] ${s.title}**${s.grading != null ? " (${s.grading})" : ""}\n${s.excerpt}\n');
        }
      }
      if (hist.isNotEmpty && matchedScholar == null) {
        buf.writeln('#### Historical Context & Biographies');
        for (final s in hist.take(2)) {
          buf.writeln('**[${s.index}] ${s.title}**\n${s.excerpt}\n');
        }
      }
    }

    final answerText = buf.toString().trim();
    const synthMode = 'on_device_evidence_only (no_free_llm_key)';
    yield const DeepResearchEvent(stage: ResearchStage.preparing, message: 'Streaming verified narrative...', synthesisMode: synthMode);
    for (final chunk in answerText.split('\n\n')) {
      yield DeepResearchEvent(stage: ResearchStage.preparing, message: 'Writing...', delta: '$chunk\n\n', synthesisMode: synthMode);
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    final followups = entName != null
        ? (lang == 'ur_Latn'
            ? ['Unke ustad kaun thay?', 'Unke shagird kaun thay?', 'Unki khidmat kya thin?']
            : ['Who were his teachers?', 'Who were his students?', 'What were his contributions?', 'Explain in simpler language'])
        : ['Explain this in simpler language', 'Give me more historical context', 'Show supporting Qur\'an and Hadith'];

    sw.stop();
    final qRefs = bib.where((e) => e.quranKey != null && repo.ayahByKey(e.quranKey!) != null).map((e) => e.quranKey!).toSet().toList();
    yield DeepResearchEvent(
      stage: ResearchStage.complete,
      message: 'Complete (${bib.length} verified sources in ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s).',
      sourcesFound: bib.length,
      synthesisMode: synthMode,
      report: DeepResearchReport(
        sessionId: sid,
        query: query,
        queryType: qType,
        language: lang,
        intent: intent,
        activeEntityId: effEntId,
        activeEntityName: entName,
        depth: depth.label,
        synthesisMode: synthMode,
        answerMd: answerText,
        verifiedQuranRefs: qRefs,
        suggestedFollowups: followups,
        bibliography: bib,
        connectorOutcomes: outcomes,
        durationMs: sw.elapsedMilliseconds,
        disclaimer: 'Strict Islamic source priority. Wikipedia excluded; Bible excluded outside comparative queries. Connect a free GEMINI_API_KEY backend for full ChatGPT-style conversational generation.',
      ),
    );
  }
}
