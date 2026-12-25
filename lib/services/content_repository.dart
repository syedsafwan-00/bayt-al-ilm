import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import '../models/encyclopedia_models.dart';
import '../models/hadith_models.dart';
import '../models/library_models.dart';
import '../models/provenance.dart';
import '../models/quran_models.dart';
import '../models/research_models.dart';
import 'db_service.dart';

class ContentRepository {
  ContentRepository._();
  static final ContentRepository instance = ContentRepository._();

  bool _initialized = false;
  Map<String, dynamic> manifest = {};
  String tanzilCopyrightHeader = '';

  List<SurahInfo> surahs = [];
  List<JuzBoundary> juzs = [];
  List<Map<String, dynamic>> sajdas = [];
  final Map<int, List<Ayah>> _ayahsBySurah = {};
  final Map<String, Ayah> _ayahByKey = {};
  List<Ayah> allAyahs = [];

  // Canonical 604-page Madinah Mushaf layout metadata (verbatim Tanzil text untouched!)
  int totalMushafPages = 604;
  Map<int, List<String>> mushafPageKeys = {};
  Map<int, int> surahStartPage = {};
  Map<int, List<int>> juzStarts = {};   // juz -> [surah, ayah, page]
  Map<int, List<int>> hizbStarts = {};  // hizb -> [surah, ayah, page]
  Map<String, List<int>> ayahMeta = {}; // "s:a" -> [page, juz, hizbQuarter, ruku]

  // Verified English transliteration (6,236 ayahs)
  Map<String, String> transliterationMap = {};

  // Curated Islamic Topic Research Dossiers
  List<ResearchTopic> researchTopics = [];

  // v1.3.0 Islamic Encyclopedia Collections
  List<PersonalityProfile> personalities = [];
  List<HistoryPeriod> historyPeriods = [];
  List<HistoricalEventItem> historicalEvents = [];
  List<BookRecord> booksCatalog = [];
  Map<String, AsbabNuzulEntry> asbabNuzul = {};
  List<Map<String, dynamic>> islamicQaTopics = [];
  int failedSourceRetrievals = 0;

  List<TranslationEditionMeta> translationCatalog = [];
  final Map<String, LoadedTranslation> _loadedTranslations = {};

  final Map<String, List<WbwWord>> _wbwCache = {};
  List<TafsirEditionMeta> tafsirCatalog = [];
  final Map<String, Map<String, String>> _tafsirCache = {};

  List<HadithCollectionData> hadithCollections = [];
  List<Scholar> scholars = [];
  Map<String, dynamic> schoolsRaw = {};
  List<FiqhTopic> fiqhTopics = [];
  List<WorldTradition> comparativeTraditions = [];
  String comparativePolicy = '';
  List<ArabicRoot> arabicRoots = [];
  List<ArabicLetter> arabicAlphabet = [];

  Future<void> initialize() async {
    if (_initialized) return;

    // 1. Load provenance manifest
    manifest = jsonDecode(await rootBundle.loadString('assets/data/manifest.json')) as Map<String, dynamic>;
    translationCatalog = ((manifest['translations'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(TranslationEditionMeta.fromJson)
        .toList();
    tafsirCatalog = ((manifest['tafsir'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(TafsirEditionMeta.fromJson)
        .toList();

    // 2. Load verbatim Tanzil Uthmani Quran v1.1 (114 Surahs, 6,236 Ayahs)
    final tanzilRaw = await rootBundle.loadString('assets/data/quran_uthmani.txt');
    final headerLines = <String>[];
    for (final line in const LineSplitter().convert(tanzilRaw)) {
      if (line.isEmpty) continue;
      if (line.startsWith('#')) {
        headerLines.add(line);
        continue;
      }
      final parts = line.split('|');
      if (parts.length < 3) continue;
      final sNum = int.parse(parts[0]);
      final aNum = int.parse(parts[1]);
      final text = parts.sublist(2).join('|');
      final ayah = Ayah(surah: sNum, number: aNum, textUthmani: text);
      allAyahs.add(ayah);
      _ayahByKey[ayah.key] = ayah;
      _ayahsBySurah.putIfAbsent(sNum, () => []).add(ayah);
    }
    tanzilCopyrightHeader = headerLines.join('\n');

    // 2b. Load canonical 604-page Madinah Mushaf layout metadata (verbatim Tanzil text untouched)
    final layoutJson = await _loadGzJson('assets/data/mushaf_layout.json.gz');
    totalMushafPages = layoutJson['totalPages'] as int? ?? 604;
    final rawPages = (layoutJson['pageAyahs'] as Map<String, dynamic>?) ?? {};
    mushafPageKeys = {
      for (final e in rawPages.entries)
        int.parse(e.key): (e.value as List).map((x) => x.toString()).toList(),
    };
    final rawSp = (layoutJson['surahStartPage'] as Map<String, dynamic>?) ?? {};
    surahStartPage = {for (final e in rawSp.entries) int.parse(e.key): e.value as int};
    final rawJs = (layoutJson['juzStarts'] as Map<String, dynamic>?) ?? {};
    juzStarts = {
      for (final e in rawJs.entries)
        int.parse(e.key): (e.value as List).map((x) => x as int).toList(),
    };
    final rawHs = (layoutJson['hizbStarts'] as Map<String, dynamic>?) ?? {};
    hizbStarts = {
      for (final e in rawHs.entries)
        int.parse(e.key): (e.value as List).map((x) => x as int).toList(),
    };
    final rawAm = (layoutJson['ayahMeta'] as Map<String, dynamic>?) ?? {};
    ayahMeta = {
      for (final e in rawAm.entries)
        e.key: (e.value as List).map((x) => x as int).toList(),
    };

    // 2c. Load verified English transliteration (study aid only)
    final translitJson = await _loadGzJson('assets/data/translations/en_transliteration.json.gz');
    final rawTr = (translitJson['verses'] as Map<String, dynamic>?) ?? {};
    transliterationMap = {for (final e in rawTr.entries) e.key: e.value.toString()};

    // 3. Load Quran structural metadata
    final metaRaw = jsonDecode(await rootBundle.loadString('assets/data/quran_meta.json')) as Map<String, dynamic>;
    surahs = ((metaRaw['surahs'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SurahInfo.fromJson)
        .toList();
    final juzList = (metaRaw['juzs'] as List?) ?? [];
    for (int i = 0; i < juzList.length; i++) {
      final m = juzList[i] as Map<String, dynamic>;
      juzs.add(JuzBoundary(juz: i + 1, surah: m['surah'] as int, ayah: m['ayah'] as int));
    }
    sajdas = ((metaRaw['sajdas'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();

    // 4. Load word-by-word starter pack (gzipped)
    final wbwJson = await _loadGzJson('assets/data/wbw_starter.json.gz');
    final wbwVerses = (wbwJson['verses'] as Map<String, dynamic>?) ?? {};
    for (final e in wbwVerses.entries) {
      _wbwCache[e.key] = (e.value as List)
          .whereType<Map<String, dynamic>>()
          .map(WbwWord.fromJson)
          .toList();
    }

    // 5. Load bundled Hadith collections (gzipped)
    final hIds = ((manifest['hadith'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map((h) => h['id'] as String)
        .toList();
    for (final hid in hIds) {
      final cachedFull = await DbService.instance.getCache('hadith_full_$hid');
      if (cachedFull != null) {
        hadithCollections.add(HadithCollectionData.fromJson(
          jsonDecode(cachedFull) as Map<String, dynamic>,
          fullDownloaded: true,
        ));
      } else {
        final hJson = await _loadGzJson('assets/data/hadith/$hid.json.gz');
        hadithCollections.add(HadithCollectionData.fromJson(hJson));
      }
    }

    // 6. Load Scholars, Schools, Comparative, Arabic Learning & Research Topics
    final schJson = jsonDecode(await rootBundle.loadString('assets/data/scholars.json')) as Map<String, dynamic>;
    scholars = ((schJson['scholars'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Scholar.fromJson)
        .toList();

    schoolsRaw = jsonDecode(await rootBundle.loadString('assets/data/schools_differences.json')) as Map<String, dynamic>;
    fiqhTopics = ((schoolsRaw['topics'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FiqhTopic.fromJson)
        .toList();

    final compJson = jsonDecode(await rootBundle.loadString('assets/data/comparative_scriptures.json')) as Map<String, dynamic>;
    comparativePolicy = compJson['policy'] as String? ?? '';
    comparativeTraditions = ((compJson['traditions'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(WorldTradition.fromJson)
        .toList();

    final arJson = jsonDecode(await rootBundle.loadString('assets/data/arabic_learning.json')) as Map<String, dynamic>;
    arabicRoots = ((arJson['roots'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ArabicRoot.fromJson)
        .toList();
    arabicAlphabet = ((arJson['alphabet'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ArabicLetter.fromJson)
        .toList();

    final rtJson = jsonDecode(await rootBundle.loadString('assets/data/research_topics.json')) as Map<String, dynamic>;
    researchTopics = ((rtJson['topics'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ResearchTopic.fromJson)
        .toList();

    // 6b. Load v1.3.0 Encyclopedia collections
    final perJson = jsonDecode(await rootBundle.loadString('assets/data/personalities.json')) as Map<String, dynamic>;
    personalities = ((perJson['personalities'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PersonalityProfile.fromJson)
        .toList();

    final hpJson = jsonDecode(await rootBundle.loadString('assets/data/history_periods.json')) as Map<String, dynamic>;
    historyPeriods = ((hpJson['periods'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(HistoryPeriod.fromJson)
        .toList();

    final evJson = jsonDecode(await rootBundle.loadString('assets/data/historical_events.json')) as Map<String, dynamic>;
    historicalEvents = ((evJson['events'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(HistoricalEventItem.fromJson)
        .toList();

    final bkJson = jsonDecode(await rootBundle.loadString('assets/data/books_catalog.json')) as Map<String, dynamic>;
    booksCatalog = ((bkJson['books'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(BookRecord.fromJson)
        .toList();

    final anJson = jsonDecode(await rootBundle.loadString('assets/data/asbab_nuzul.json')) as Map<String, dynamic>;
    final anMap = (anJson['entries'] as Map<String, dynamic>?) ?? {};
    asbabNuzul = {
      for (final e in anMap.entries) e.key: AsbabNuzulEntry.fromJson(e.value as Map<String, dynamic>),
    };

    try {
      final qaJson = jsonDecode(await rootBundle.loadString('assets/data/islamic_qa_knowledge.json')) as Map<String, dynamic>;
      islamicQaTopics = ((qaJson['topics'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      islamicQaTopics = [];
    }

    // Load any admin-added local verified records from SQLite kv_cache
    final customBooks = await DbService.instance.getCache('admin_custom_books');
    if (customBooks != null) {
      booksCatalog.addAll((jsonDecode(customBooks) as List).whereType<Map<String, dynamic>>().map(BookRecord.fromJson));
    }
    final customPer = await DbService.instance.getCache('admin_custom_personalities');
    if (customPer != null) {
      personalities.addAll((jsonDecode(customPer) as List).whereType<Map<String, dynamic>>().map(PersonalityProfile.fromJson));
    }
    final customEv = await DbService.instance.getCache('admin_custom_events');
    if (customEv != null) {
      historicalEvents.addAll((jsonDecode(customEv) as List).whereType<Map<String, dynamic>>().map(HistoricalEventItem.fromJson));
    }

    // 7. Preload default English translation for instant startup
    await loadTranslation('eng_pickthall');
    _initialized = true;
  }

  Future<void> addAdminBook(BookRecord book) async {
    booksCatalog.add(book);
    final raw = await DbService.instance.getCache('admin_custom_books');
    final list = raw != null ? (jsonDecode(raw) as List) : [];
    list.add(book.toJson());
    await DbService.instance.setCache('admin_custom_books', jsonEncode(list));
    await DbService.instance.addAudit(AuditEntry(
      actor: 'Administrator',
      action: 'ADD_BOOK',
      targetRef: book.id,
      details: 'Added book "${book.title}" by ${book.author}',
      timestamp: DateTime.now().toUtc().toIso8601String(),
    ));
  }

  Future<void> addAdminPersonality(PersonalityProfile p) async {
    personalities.add(p);
    final raw = await DbService.instance.getCache('admin_custom_personalities');
    final list = raw != null ? (jsonDecode(raw) as List) : [];
    list.add(p.toJson());
    await DbService.instance.setCache('admin_custom_personalities', jsonEncode(list));
    await DbService.instance.addAudit(AuditEntry(
      actor: 'Administrator',
      action: 'ADD_BIOGRAPHY',
      targetRef: p.id,
      details: 'Added biography "${p.name}" (${p.status})',
      timestamp: DateTime.now().toUtc().toIso8601String(),
    ));
  }

  Future<void> addAdminEvent(HistoricalEventItem ev) async {
    historicalEvents.add(ev);
    final raw = await DbService.instance.getCache('admin_custom_events');
    final list = raw != null ? (jsonDecode(raw) as List) : [];
    list.add(ev.toJson());
    await DbService.instance.setCache('admin_custom_events', jsonEncode(list));
    await DbService.instance.addAudit(AuditEntry(
      actor: 'Administrator',
      action: 'ADD_EVENT',
      targetRef: ev.id,
      details: 'Added historical event "${ev.title}" (${ev.date})',
      timestamp: DateTime.now().toUtc().toIso8601String(),
    ));
  }

  Ayah? ayahByKey(String key) => _ayahByKey[key];

  List<Ayah> ayahsOnPage(int page) {
    final keys = mushafPageKeys[page] ?? const [];
    return keys.map((k) => _ayahByKey[k]).whereType<Ayah>().toList();
  }

  int pageForAyah(int surah, int ayah) => ayahMeta['$surah:$ayah']?[0] ?? surahStartPage[surah] ?? 1;
  int juzForAyah(int surah, int ayah) => ayahMeta['$surah:$ayah']?[1] ?? 1;
  int hizbForAyah(int surah, int ayah) {
    final hq = ayahMeta['$surah:$ayah']?[2] ?? 1;
    return ((hq - 1) ~/ 4) + 1;
  }

  Future<Map<String, dynamic>> _loadGzJson(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final compressed = byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
    final decodedBytes = const GZipDecoder().decodeBytes(compressed);
    return jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
  }

  SurahInfo surahByNumber(int n) {
    return surahs.firstWhere((s) => s.number == n, orElse: () => surahs.first);
  }

  List<Ayah> ayahsForSurah(int surahNumber) => _ayahsBySurah[surahNumber] ?? [];

  Future<LoadedTranslation?> loadTranslation(String editionId) async {
    if (editionId.isEmpty || editionId == 'none' || editionId == 'kas_unavailable') return null;
    if (_loadedTranslations.containsKey(editionId)) return _loadedTranslations[editionId];

    final meta = translationCatalog.where((t) => t.id == editionId && t.bundledOffline).firstOrNull;
    if (meta == null) return null;

    final json = await _loadGzJson('assets/data/translations/$editionId.json.gz');
    final rawVerses = (json['verses'] as Map<String, dynamic>?) ?? {};
    final verses = <String, String>{for (final e in rawVerses.entries) e.key: e.value.toString()};
    final loaded = LoadedTranslation(meta: meta, verses: verses);
    _loadedTranslations[editionId] = loaded;
    return loaded;
  }

  LoadedTranslation? getLoadedTranslation(String editionId) => _loadedTranslations[editionId];

  /// Returns bundled or cached Word-by-Word data for an ayah. If missing and online,
  /// fetches from api.quran.com/api/v4 and caches offline in SQLite.
  Future<List<WbwWord>> getWordByWord(int surah, int ayah) async {
    final key = '$surah:$ayah';
    if (_wbwCache.containsKey(key)) return _wbwCache[key]!;

    final cached = await DbService.instance.getCache('wbw_surah_$surah');
    if (cached != null) {
      final decoded = jsonDecode(cached) as Map<String, dynamic>;
      for (final e in decoded.entries) {
        _wbwCache[e.key] = (e.value as List).whereType<Map<String, dynamic>>().map(WbwWord.fromJson).toList();
      }
      if (_wbwCache.containsKey(key)) return _wbwCache[key]!;
    }

    // Fetch live from api.quran.com/api/v4
    try {
      final uri = Uri.parse(
        'https://api.quran.com/api/v4/verses/by_chapter/$surah?words=true&word_fields=text_uthmani,transliteration,translation&per_page=300',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final toCache = <String, dynamic>{};
        for (final v in (data['verses'] as List? ?? [])) {
          final vm = v as Map<String, dynamic>;
          final vk = vm['verse_key'] as String;
          final words = ((vm['words'] as List?) ?? [])
              .whereType<Map<String, dynamic>>()
              .where((w) => w['char_type_name'] == 'word')
              .map((w) => {
                    'pos': w['position'],
                    'ar': w['text_uthmani'] ?? '',
                    'tr': (w['transliteration'] as Map?)?['text'] ?? '',
                    'en': (w['translation'] as Map?)?['text'] ?? '',
                  })
              .toList();
          toCache[vk] = words;
          _wbwCache[vk] = words.map(WbwWord.fromJson).toList();
        }
        await DbService.instance.setCache('wbw_surah_$surah', jsonEncode(toCache));
        return _wbwCache[key] ?? [];
      }
    } catch (_) {}
    return [];
  }

  /// Fetches Tafsir for a specific Surah/Ayah — checks offline bundled asset,
  /// then SQLite cache, then spa5k/tafsir_api CDN.
  Future<String?> getTafsirEntry(String slug, int surah, int ayah) async {
    final key = '$surah:$ayah';
    if (!_tafsirCache.containsKey(slug)) {
      try {
        final gz = await _loadGzJson('assets/data/tafsir/$slug.json.gz');
        final rawEntries = (gz['entries'] as Map<String, dynamic>?) ?? {};
        _tafsirCache[slug] = {for (final e in rawEntries.entries) e.key: e.value.toString()};
      } catch (_) {
        _tafsirCache[slug] = {};
      }
    }
    if (_tafsirCache[slug]!.containsKey(key)) return _tafsirCache[slug]![key];

    final cacheKey = 'tafsir_${slug}_$surah';
    final cached = await DbService.instance.getCache(cacheKey);
    if (cached != null) {
      final map = jsonDecode(cached) as Map<String, dynamic>;
      map.forEach((k, v) => _tafsirCache[slug]![k] = v.toString());
      if (_tafsirCache[slug]!.containsKey(key)) return _tafsirCache[slug]![key];
    }

    try {
      final uri = Uri.parse('https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/$slug/$surah.json');
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final list = decoded is List ? decoded : ((decoded as Map<String, dynamic>)['ayahs'] as List? ?? []);
        final map = <String, String>{};
        for (final item in list) {
          final m = item as Map<String, dynamic>;
          final an = m['ayah'];
          final tx = (m['text'] ?? '').toString().trim();
          if (an != null && tx.isNotEmpty) {
            map['$surah:$an'] = tx;
            _tafsirCache[slug]!['$surah:$an'] = tx;
          }
        }
        await DbService.instance.setCache(cacheKey, jsonEncode(map));
        return _tafsirCache[slug]![key];
      }
    } catch (_) {}
    return null;
  }

  /// Replaces a Hadith collection with its freshly downloaded full edition.
  void replaceHadithCollection(HadithCollectionData updated) {
    final idx = hadithCollections.indexWhere((c) => c.id == updated.id);
    if (idx >= 0) {
      hadithCollections[idx] = updated;
    } else {
      hadithCollections.add(updated);
    }
  }
}
