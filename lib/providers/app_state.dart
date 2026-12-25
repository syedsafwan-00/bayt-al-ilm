import 'dart:async';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/learning_models.dart';
import '../models/provenance.dart';
import '../services/content_repository.dart';
import '../services/db_service.dart';
import '../services/prayer_qibla_service.dart';

class AppState extends ChangeNotifier {
  // Onboarding & Theme
  bool onboardingComplete = false;
  ThemeMode themeMode = ThemeMode.light;

  // Independent Language Preferences (Part 3 — CORE REQUIREMENT)
  String uiLang = 'en';
  String quranTrans1 = 'eng_pickthall';
  String quranTrans2 = 'none'; // e.g. 'urd_jalandhry' for simultaneous triple view!
  String wbwLang = 'en';
  String hadithLang = 'en';
  String tafsirSlug = 'en-tafisr-ibn-kathir';
  String scholarLang = 'en';
  String comparativeLang = 'en';
  String searchLang = 'all';
  String audioLang = 'ar';

  // Typography & Reader Controls
  String quranMode = 'mushaf'; // 'mushaf' or 'study'
  int lastMushafPage = 1;
  double mushafFontSize = 25.0;
  double mushafLineHeight = 2.05;
  double arabicFontSize = 26.0;
  double translationFontSize = 15.0;
  double lineSpacing = 1.8;
  bool showArabic = true;
  bool showTransliteration = false;
  bool showWbwInline = false;
  bool showRootHints = true;
  Set<int> bookmarkedPages = {};

  // Continue Reading & Goals
  int lastSurah = 1;
  int lastAyah = 1;
  int dailyAyahGoal = 10;
  bool trackingEnabled = true;
  bool trackQuran = true;
  bool trackHadith = true;
  bool trackLibrary = true;

  // Prayer/Qibla location settings
  CityPreset selectedCity = PrayerQiblaService.presets[2]; // Srinagar default (Kashmir/India)
  PrayerCalcMethod prayerMethod = PrayerCalcMethod.karachi;
  bool hanafiAsr = false;

  // Persisted Personal Library & Verification Data
  List<BookmarkItem> bookmarks = [];
  List<UserNote> notes = [];
  List<ReadingSession> sessions = [];
  Map<int, MemorizationEntry> memorization = {};
  List<CorrectionReport> reports = [];
  List<AuditEntry> auditLog = [];
  List<String> recentlyViewed = [];
  List<String> savedResearchTitles = [];

  // Active Reading Session Timer (pauses when backgrounded or paused manually)
  bool _timerRunning = false;
  bool _timerPaused = false;
  int activeSessionSeconds = 0;
  String activeSessionCategory = 'quran';
  String activeSessionRef = '';
  Timer? _sessionTimer;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    onboardingComplete = prefs.getBool('onboarding_complete') ?? false;
    final dark = prefs.getBool('dark_mode') ?? false;
    themeMode = dark ? ThemeMode.dark : ThemeMode.light;

    uiLang = prefs.getString('ui_lang') ?? 'en';
    quranTrans1 = prefs.getString('quran_t1') ?? 'eng_pickthall';
    quranTrans2 = prefs.getString('quran_t2') ?? 'none';
    wbwLang = prefs.getString('wbw_lang') ?? 'en';
    hadithLang = prefs.getString('hadith_lang') ?? 'en';
    tafsirSlug = prefs.getString('tafsir_slug') ?? 'en-tafisr-ibn-kathir';
    scholarLang = prefs.getString('scholar_lang') ?? 'en';
    comparativeLang = prefs.getString('comparative_lang') ?? 'en';
    searchLang = prefs.getString('search_lang') ?? 'all';
    audioLang = prefs.getString('audio_lang') ?? 'ar';

    quranMode = prefs.getString('quran_mode') ?? 'mushaf';
    lastMushafPage = (prefs.getInt('last_mushaf_page') ?? 1).clamp(1, 604);
    mushafFontSize = prefs.getDouble('mushaf_font_size') ?? 25.0;
    mushafLineHeight = prefs.getDouble('mushaf_line_height') ?? 2.05;
    arabicFontSize = prefs.getDouble('ar_font_size') ?? 26.0;
    translationFontSize = prefs.getDouble('tr_font_size') ?? 15.0;
    lineSpacing = prefs.getDouble('line_spacing') ?? 1.8;
    showArabic = prefs.getBool('show_arabic') ?? true;
    showTransliteration = prefs.getBool('show_transliteration') ?? false;
    showWbwInline = prefs.getBool('show_wbw_inline') ?? false;
    showRootHints = prefs.getBool('show_root_hints') ?? true;
    bookmarkedPages = (prefs.getStringList('bookmarked_pages') ?? [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();

    lastSurah = prefs.getInt('last_surah') ?? 1;
    lastAyah = prefs.getInt('last_ayah') ?? 1;
    dailyAyahGoal = prefs.getInt('daily_ayah_goal') ?? 10;
    trackingEnabled = prefs.getBool('tracking_enabled') ?? true;
    trackQuran = prefs.getBool('track_quran') ?? true;
    trackHadith = prefs.getBool('track_hadith') ?? true;
    trackLibrary = prefs.getBool('track_library') ?? true;

    final cityIdx = prefs.getInt('city_idx') ?? 2;
    selectedCity = PrayerQiblaService.presets[cityIdx.clamp(0, PrayerQiblaService.presets.length - 1)];
    final mIdx = prefs.getInt('prayer_method') ?? 4;
    prayerMethod = PrayerCalcMethod.values[mIdx.clamp(0, PrayerCalcMethod.values.length - 1)];
    hanafiAsr = prefs.getBool('hanafi_asr') ?? false;
    recentlyViewed = prefs.getStringList('recently_viewed') ?? [];
    savedResearchTitles = prefs.getStringList('saved_research_titles') ?? [];

    await ContentRepository.instance.loadTranslation(quranTrans1);
    if (quranTrans2 != 'none') {
      await ContentRepository.instance.loadTranslation(quranTrans2);
    }
    await refreshPersonalData();
  }

  Future<void> recordRecentlyViewed(String entry) async {
    recentlyViewed.remove(entry);
    recentlyViewed.insert(0, entry);
    if (recentlyViewed.length > 25) recentlyViewed = recentlyViewed.take(25).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('recently_viewed', recentlyViewed);
    notifyListeners();
  }

  Future<void> refreshPersonalData() async {
    bookmarks = await DbService.instance.getBookmarks();
    notes = await DbService.instance.getNotes();
    sessions = await DbService.instance.getSessions();
    memorization = await DbService.instance.getMemorization();
    reports = await DbService.instance.getReports();
    auditLog = await DbService.instance.getAuditLog();
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    onboardingComplete = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    themeMode = themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', themeMode == ThemeMode.dark);
    notifyListeners();
  }

  Future<void> setUiLang(String code) async {
    uiLang = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ui_lang', code);
    notifyListeners();
  }

  Future<void> setQuranTrans1(String id) async {
    quranTrans1 = id;
    await ContentRepository.instance.loadTranslation(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_t1', id);
    notifyListeners();
  }

  Future<void> setQuranTrans2(String id) async {
    quranTrans2 = id;
    if (id != 'none') {
      await ContentRepository.instance.loadTranslation(id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_t2', id);
    notifyListeners();
  }

  Future<void> setLanguagePref(String key, String value) async {
    switch (key) {
      case 'wbw_lang':
        wbwLang = value;
        break;
      case 'hadith_lang':
        hadithLang = value;
        break;
      case 'tafsir_slug':
        tafsirSlug = value;
        break;
      case 'scholar_lang':
        scholarLang = value;
        break;
      case 'comparative_lang':
        comparativeLang = value;
        break;
      case 'search_lang':
        searchLang = value;
        break;
      case 'audio_lang':
        audioLang = value;
        break;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
    notifyListeners();
  }

  Future<void> updateReaderTypography({
    double? arabic,
    double? translation,
    double? spacing,
    bool? showAr,
    bool? showTranslit,
    bool? showWbw,
    bool? showRoots,
  }) async {
    if (arabic != null) arabicFontSize = arabic.clamp(18.0, 44.0);
    if (translation != null) translationFontSize = translation.clamp(12.0, 26.0);
    if (spacing != null) lineSpacing = spacing.clamp(1.2, 2.8);
    if (showAr != null) showArabic = showAr;
    if (showTranslit != null) showTransliteration = showTranslit;
    if (showWbw != null) showWbwInline = showWbw;
    if (showRoots != null) showRootHints = showRoots;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ar_font_size', arabicFontSize);
    await prefs.setDouble('tr_font_size', translationFontSize);
    await prefs.setDouble('line_spacing', lineSpacing);
    await prefs.setBool('show_arabic', showArabic);
    await prefs.setBool('show_transliteration', showTransliteration);
    await prefs.setBool('show_wbw_inline', showWbwInline);
    await prefs.setBool('show_root_hints', showRootHints);
    notifyListeners();
  }

  Future<void> setQuranMode(String mode) async {
    quranMode = mode == 'study' ? 'study' : 'mushaf';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_mode', quranMode);
    notifyListeners();
  }

  Future<void> updateMushafTypography({double? fontSize, double? lineHeight}) async {
    if (fontSize != null) mushafFontSize = fontSize.clamp(20.0, 40.0);
    if (lineHeight != null) mushafLineHeight = lineHeight.clamp(1.5, 2.8);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('mushaf_font_size', mushafFontSize);
    await prefs.setDouble('mushaf_line_height', mushafLineHeight);
    notifyListeners();
  }

  Future<void> updateLastMushafPage(int page, {int? surah, int? ayah}) async {
    lastMushafPage = page.clamp(1, 604);
    if (surah != null) lastSurah = surah;
    if (ayah != null) lastAyah = ayah;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_mushaf_page', lastMushafPage);
    if (surah != null) await prefs.setInt('last_surah', lastSurah);
    if (ayah != null) await prefs.setInt('last_ayah', lastAyah);
    notifyListeners();
  }

  Future<void> togglePageBookmark(int page) async {
    if (bookmarkedPages.contains(page)) {
      bookmarkedPages.remove(page);
    } else {
      bookmarkedPages.add(page);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('bookmarked_pages', bookmarkedPages.map((p) => '$p').toList());
    // Also mirror into Personal Library bookmarks so it appears in My Learning
    final ayahs = ContentRepository.instance.ayahsOnPage(page);
    final first = ayahs.isNotEmpty ? ayahs.first : null;
    final title = first != null
        ? 'Mushaf Page $page (${ContentRepository.instance.surahByNumber(first.surah).englishName})'
        : 'Mushaf Page $page';
    await toggleBookmark(
      itemType: 'mushaf_page',
      itemRef: 'page:$page',
      title: title,
      snippet: first?.textUthmani ?? '',
    );
  }

  Future<void> updateLastRead(int surah, int ayah) async {
    lastSurah = surah;
    lastAyah = ayah;
    lastMushafPage = ContentRepository.instance.pageForAyah(surah, ayah).clamp(1, 604);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_surah', surah);
    await prefs.setInt('last_ayah', ayah);
    await prefs.setInt('last_mushaf_page', lastMushafPage);
    notifyListeners();
  }

  Future<void> setDailyGoal(int goal) async {
    dailyAyahGoal = goal.clamp(1, 200);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_ayah_goal', dailyAyahGoal);
    notifyListeners();
  }

  Future<void> setTrackingPref({bool? global, bool? quran, bool? hadith, bool? library}) async {
    if (global != null) trackingEnabled = global;
    if (quran != null) trackQuran = quran;
    if (hadith != null) trackHadith = hadith;
    if (library != null) trackLibrary = library;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tracking_enabled', trackingEnabled);
    await prefs.setBool('track_quran', trackQuran);
    await prefs.setBool('track_hadith', trackHadith);
    await prefs.setBool('track_library', trackLibrary);
    notifyListeners();
  }

  Future<void> setPrayerSettings({CityPreset? city, PrayerCalcMethod? method, bool? hanafi}) async {
    final prefs = await SharedPreferences.getInstance();
    if (city != null) {
      selectedCity = city;
      await prefs.setInt('city_idx', PrayerQiblaService.presets.indexOf(city));
    }
    if (method != null) {
      prayerMethod = method;
      await prefs.setInt('prayer_method', method.index);
    }
    if (hanafi != null) {
      hanafiAsr = hanafi;
      await prefs.setBool('hanafi_asr', hanafi);
    }
    notifyListeners();
  }

  // ---- Active reading timer (pauses on app pause / manual toggle) ----
  bool get isTimerRunning => _timerRunning && !_timerPaused;

  void startStudyTimer(String category, String ref) {
    if (!trackingEnabled) return;
    activeSessionCategory = category;
    activeSessionRef = ref;
    _timerRunning = true;
    _timerPaused = false;
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_timerPaused) {
        activeSessionSeconds++;
        if (activeSessionSeconds % 5 == 0) notifyListeners();
      }
    });
    notifyListeners();
  }

  void pauseStudyTimer() {
    _timerPaused = true;
    notifyListeners();
  }

  void resumeStudyTimer() {
    if (_timerRunning) {
      _timerPaused = false;
      notifyListeners();
    }
  }

  Future<void> stopAndSaveStudyTimer({int itemsCount = 1}) async {
    _sessionTimer?.cancel();
    final secs = activeSessionSeconds;
    _timerRunning = false;
    _timerPaused = false;
    activeSessionSeconds = 0;
    if (trackingEnabled && secs >= 5) {
      final now = DateTime.now();
      await DbService.instance.logSession(ReadingSession(
        category: activeSessionCategory,
        reference: activeSessionRef,
        durationSeconds: secs,
        itemsCount: itemsCount,
        dateIso: now.toIso8601String().substring(0, 10),
        createdAt: now.toUtc().toIso8601String(),
      ));
      await refreshPersonalData();
    } else {
      notifyListeners();
    }
  }

  Future<void> logQuickReading(String category, String ref, {int itemsCount = 1, int seconds = 30}) async {
    if (!trackingEnabled) return;
    if (category == 'quran' && !trackQuran) return;
    if (category == 'hadith' && !trackHadith) return;
    if ((category == 'scholar' || category == 'comparative' || category == 'arabic') && !trackLibrary) return;
    final now = DateTime.now();
    await DbService.instance.logSession(ReadingSession(
      category: category,
      reference: ref,
      durationSeconds: seconds,
      itemsCount: itemsCount,
      dateIso: now.toIso8601String().substring(0, 10),
      createdAt: now.toUtc().toIso8601String(),
    ));
    await refreshPersonalData();
  }

  int get todayQuranCount {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return sessions
        .where((s) => s.dateIso == today && s.category == 'quran')
        .fold(0, (sum, s) => sum + s.itemsCount);
  }

  int get totalStudySeconds => sessions.fold(0, (sum, s) => sum + s.durationSeconds);

  int get currentStreakDays {
    final dates = sessions.map((s) => s.dateIso).toSet();
    int streak = 0;
    var cursor = DateTime.now();
    for (int i = 0; i < 365; i++) {
      final iso = cursor.toIso8601String().substring(0, 10);
      if (dates.contains(iso)) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else if (i == 0) {
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  // ---- Bookmarks / Notes / Hifz / Reports ----
  bool isBookmarked(String itemType, String itemRef) {
    return bookmarks.any((b) => b.itemType == itemType && b.itemRef == itemRef);
  }

  Future<void> toggleBookmark({
    required String itemType,
    required String itemRef,
    required String title,
    required String snippet,
    String folder = 'General',
    String? highlightColor,
  }) async {
    final existing = bookmarks.where((b) => b.itemType == itemType && b.itemRef == itemRef).firstOrNull;
    if (existing != null && existing.id != null) {
      await DbService.instance.deleteBookmark(existing.id!);
    } else {
      await DbService.instance.addBookmark(BookmarkItem(
        itemType: itemType,
        itemRef: itemRef,
        title: title,
        snippet: snippet,
        folder: folder,
        highlightColor: highlightColor,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ));
    }
    await refreshPersonalData();
  }

  Future<void> saveNote({
    required String itemType,
    required String itemRef,
    required String title,
    required String content,
    String folder = 'General',
  }) async {
    await DbService.instance.saveNote(UserNote(
      itemType: itemType,
      itemRef: itemRef,
      title: title,
      content: content,
      folder: folder,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    ));
    await refreshPersonalData();
  }

  Future<void> deleteNote(int id) async {
    await DbService.instance.deleteNote(id);
    await refreshPersonalData();
  }

  Future<void> setSurahMemorization(int surahNum, String status, {bool incrementRevision = false}) async {
    final existing = memorization[surahNum];
    await DbService.instance.upsertMemorization(MemorizationEntry(
      surahNumber: surahNum,
      status: status,
      revisions: (existing?.revisions ?? 0) + (incrementRevision ? 1 : 0),
      lastRevised: DateTime.now().toIso8601String().substring(0, 10),
    ));
    await refreshPersonalData();
  }

  Future<void> submitCorrection({
    required String contentType,
    required String reference,
    required String issueDescription,
    required String suggestedSource,
  }) async {
    await DbService.instance.submitReport(CorrectionReport(
      contentType: contentType,
      reference: reference,
      issueDescription: issueDescription,
      suggestedSource: suggestedSource,
      createdAt: DateTime.now().toUtc().toIso8601String(),
    ));
    await refreshPersonalData();
  }

  Future<void> updateReportStatus(int id, String status) async {
    await DbService.instance.updateReportStatus(id, status);
    await refreshPersonalData();
  }

  Future<void> wipePersonalData() async {
    await DbService.instance.clearPersonalData();
    await refreshPersonalData();
  }
}
