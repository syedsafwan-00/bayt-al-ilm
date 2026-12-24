import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:provider/provider.dart';
import '../models/quran_models.dart';
import '../providers/app_state.dart';
import '../services/audio_service.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import 'quran_reader_screen.dart';

/// Traditional, full-screen, distraction-free 604-page Classic Arabic Uthmani Mushaf Reader.
/// Displays ONLY verbatim Tanzil Project Uthmani v1.1 Arabic text, authentic Arabic-Indic
/// verse markers, Surah banners, and Basmalah — zero translations or commentary by default.
class ClassicMushafScreen extends StatefulWidget {
  final int initialPage;
  const ClassicMushafScreen({super.key, this.initialPage = 1});

  @override
  State<ClassicMushafScreen> createState() => _ClassicMushafScreenState();
}

class _ClassicMushafScreenState extends State<ClassicMushafScreen> with WidgetsBindingObserver {
  late PageController _pageCtrl;
  late int _currentPage;
  bool _showChrome = true;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, ContentRepository.instance.totalMushafPages);
    _pageCtrl = PageController(initialPage: _currentPage - 1);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<AppState>();
      state.setQuranMode('mushaf');
      _savePagePosition(_currentPage);
      state.startStudyTimer('quran', 'Mushaf p.$_currentPage');
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState life) {
    final state = context.read<AppState>();
    if (life == AppLifecycleState.paused || life == AppLifecycleState.inactive) {
      state.pauseStudyTimer();
    } else if (life == AppLifecycleState.resumed) {
      state.resumeStudyTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    context.read<AppState>().stopAndSaveStudyTimer(itemsCount: 1);
    _pageCtrl.dispose();
    super.dispose();
  }

  void _savePagePosition(int page) {
    final ayahs = ContentRepository.instance.ayahsOnPage(page);
    final first = ayahs.isNotEmpty ? ayahs.first : null;
    context.read<AppState>().updateLastMushafPage(
          page,
          surah: first?.surah,
          ayah: first?.number,
        );
  }

  void _jumpToPage(int page) {
    final target = page.clamp(1, ContentRepository.instance.totalMushafPages);
    setState(() => _currentPage = target);
    _pageCtrl.jumpToPage(target - 1);
    _savePagePosition(target);
  }

  static String _toArabicIndic(int n) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }

  void _openSwitchToStudyMode() {
    final repo = ContentRepository.instance;
    final ayahs = repo.ayahsOnPage(_currentPage);
    final first = ayahs.isNotEmpty ? ayahs.first : const Ayah(surah: 1, number: 1, textUthmani: '');
    context.read<AppState>().setQuranMode('study');
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen(surahNumber: first.surah, initialAyah: first.number),
      ),
    );
  }

  void _openJumpSheet() {
    final repo = ContentRepository.instance;
    final pageCtrl = TextEditingController(text: '$_currentPage');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DefaultTabController(
        length: 4,
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.68,
          child: Column(
            children: [
              const TabBar(
                isScrollable: true,
                indicatorColor: BaytColors.antiqueGold,
                tabs: [
                  Tab(text: 'Page (1–604)'),
                  Tab(text: 'Surah (1–114)'),
                  Tab(text: 'Juz (1–30)'),
                  Tab(text: 'Hizb (1–60)'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    // Page jump
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          TextField(
                            controller: pageCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Enter Mushaf page number (1–604)',
                            ),
                            onSubmitted: (v) {
                              final p = int.tryParse(v);
                              if (p != null) {
                                Navigator.pop(ctx);
                                _jumpToPage(p);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () {
                              final p = int.tryParse(pageCtrl.text);
                              if (p != null) {
                                Navigator.pop(ctx);
                                _jumpToPage(p);
                              }
                            },
                            child: const Text('Go to Page'),
                          ),
                          const SizedBox(height: 16),
                          if (context.read<AppState>().bookmarkedPages.isNotEmpty) ...[
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text('Bookmarked Pages', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: (context.read<AppState>().bookmarkedPages.toList()..sort())
                                  .map((bp) => ActionChip(
                                        label: Text('Page $bp'),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          _jumpToPage(bp);
                                        },
                                      ))
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Surah jump
                    ListView.builder(
                      itemCount: repo.surahs.length,
                      itemBuilder: (_, i) {
                        final s = repo.surahs[i];
                        final p = repo.surahStartPage[s.number] ?? 1;
                        return ListTile(
                          leading: Text('${s.number}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          title: Text('${s.englishName} (${s.nameAr})'),
                          trailing: Text('p. $p', style: const TextStyle(color: BaytColors.antiqueGold, fontWeight: FontWeight.w600)),
                          onTap: () {
                            Navigator.pop(ctx);
                            _jumpToPage(p);
                          },
                        );
                      },
                    ),
                    // Juz jump
                    ListView.builder(
                      itemCount: 30,
                      itemBuilder: (_, i) {
                        final j = i + 1;
                        final info = repo.juzStarts[j];
                        final p = info != null ? info[2] : 1;
                        final sName = info != null ? repo.surahByNumber(info[0]).englishName : '';
                        return ListTile(
                          leading: CircleAvatar(radius: 15, child: Text('$j', style: const TextStyle(fontSize: 12))),
                          title: Text('Juz $j — $sName'),
                          trailing: Text('p. $p', style: const TextStyle(color: BaytColors.antiqueGold, fontWeight: FontWeight.w600)),
                          onTap: () {
                            Navigator.pop(ctx);
                            _jumpToPage(p);
                          },
                        );
                      },
                    ),
                    // Hizb jump
                    ListView.builder(
                      itemCount: 60,
                      itemBuilder: (_, i) {
                        final h = i + 1;
                        final info = repo.hizbStarts[h];
                        final p = info != null ? info[2] : 1;
                        final sName = info != null ? repo.surahByNumber(info[0]).englishName : '';
                        return ListTile(
                          leading: CircleAvatar(radius: 15, child: Text('$h', style: const TextStyle(fontSize: 11))),
                          title: Text('Hizb $h — $sName'),
                          trailing: Text('p. $p', style: const TextStyle(color: BaytColors.antiqueGold, fontWeight: FontWeight.w600)),
                          onTap: () {
                            Navigator.pop(ctx);
                            _jumpToPage(p);
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPreferences() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Consumer<AppState>(
        builder: (_, state, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Classic Mushaf Preferences', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const Text('Adjust display comfort only — original Tanzil Uthmani script is never modified.', style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
              const SizedBox(height: 14),
              Text('Arabic Script Size: ${state.mushafFontSize.round()}'),
              Slider(
                min: 20,
                max: 38,
                value: state.mushafFontSize,
                onChanged: (v) => state.updateMushafTypography(fontSize: v),
              ),
              Text('Line Spacing: ${state.mushafLineHeight.toStringAsFixed(2)}'),
              Slider(
                min: 1.55,
                max: 2.75,
                value: state.mushafLineHeight,
                onChanged: (v) => state.updateMushafTypography(lineHeight: v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dark Reading Theme'),
                value: state.themeMode == ThemeMode.dark,
                onChanged: (_) => state.toggleTheme(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onVerseTap(Ayah ayah) {
    final state = context.read<AppState>();
    final surah = ContentRepository.instance.surahByNumber(ayah.surah);
    final saved = state.isBookmarked('quran', ayah.key);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${surah.englishName} (${surah.nameAr}) • ${ayah.key}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            Text(
              ayah.textUthmani,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Amiri', fontSize: 22, height: 1.8),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 18),
                  label: Text(saved ? 'Bookmarked' : 'Bookmark Verse'),
                  onPressed: () {
                    state.toggleBookmark(
                      itemType: 'quran',
                      itemRef: ayah.key,
                      title: '${surah.englishName} ${ayah.key}',
                      snippet: ayah.textUthmani,
                    );
                    Navigator.pop(ctx);
                  },
                ),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Recite'),
                  onPressed: () {
                    BaytAudioService.instance.playAyah(ayah.surah, ayah.number);
                    Navigator.pop(ctx);
                  },
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: const Text('Open in Study Mode'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    state.setQuranMode('study');
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuranReaderScreen(surahNumber: ayah.surah, initialAyah: ayah.number),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? const Color(0xFF0A1F18) : const Color(0xFFFBF6EA);
    final frameColor = isDark ? BaytColors.antiqueGold.withValues(alpha: 0.45) : BaytColors.antiqueGold.withValues(alpha: 0.72);
    final textColor = isDark ? const Color(0xFFF4EFE0) : const Color(0xFF1A221E);
    final pageBookmarked = state.bookmarkedPages.contains(_currentPage);

    final curAyahs = repo.ayahsOnPage(_currentPage);
    final first = curAyahs.isNotEmpty ? curAyahs.first : null;
    final curJuz = first != null ? repo.juzForAyah(first.surah, first.number) : 1;
    final curHizb = first != null ? repo.hizbForAyah(first.surah, first.number) : 1;
    final curSurah = first != null ? repo.surahByNumber(first.surah) : repo.surahs.first;

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: Stack(
          children: [
            // Natural RTL Mushaf PageView (swipe right-to-left turns to next page)
            Directionality(
              textDirection: TextDirection.rtl,
              child: PageView.builder(
                controller: _pageCtrl,
                itemCount: repo.totalMushafPages,
                onPageChanged: (idx) {
                  final p = idx + 1;
                  setState(() => _currentPage = p);
                  _savePagePosition(p);
                },
                itemBuilder: (_, idx) {
                  final pageNum = idx + 1;
                  final pageAyahs = repo.ayahsOnPage(pageNum);
                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => setState(() => _showChrome = !_showChrome),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(10, _showChrome ? 58 : 12, 10, _showChrome ? 56 : 14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: pageBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: frameColor, width: 1.6),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: frameColor.withValues(alpha: 0.5), width: 0.8),
                          ),
                          child: _MushafPageContent(
                            pageNumber: pageNum,
                            ayahs: pageAyahs,
                            fontSize: state.mushafFontSize,
                            lineHeight: state.mushafLineHeight,
                            textColor: textColor,
                            frameColor: frameColor,
                            isDark: isDark,
                            onVerseTap: _onVerseTap,
                            toArabicIndic: _toArabicIndic,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Floating Minimal Top Bar (toggles on tap for full distraction-free reading)
            if (_showChrome)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: (isDark ? BaytColors.darkForest : BaytColors.deepEmerald).withValues(alpha: 0.96),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded, color: BaytColors.warmIvory),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: _openJumpSheet,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${curSurah.nameAr} • ${curSurah.englishName}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: BaytColors.lightGold, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                'Page $_currentPage / 604  •  Juz $curJuz  •  Hizb $curHizb',
                                style: const TextStyle(color: Color(0xFFD5DCD7), fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bookmark Page',
                        icon: Icon(pageBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: pageBookmarked ? BaytColors.lightGold : BaytColors.warmIvory),
                        onPressed: () => state.togglePageBookmark(_currentPage),
                      ),
                      IconButton(
                        tooltip: 'Mushaf Preferences',
                        icon: const Icon(Icons.text_fields_rounded, color: BaytColors.warmIvory),
                        onPressed: _openPreferences,
                      ),
                      IconButton(
                        tooltip: 'Switch to Study Mode',
                        icon: const Icon(Icons.view_agenda_outlined, color: BaytColors.lightGold),
                        onPressed: _openSwitchToStudyMode,
                      ),
                    ],
                  ),
                ),
              ),

            // Floating Minimal Bottom Bar
            if (_showChrome)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: (isDark ? BaytColors.darkForest : BaytColors.deepEmerald).withValues(alpha: 0.96),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: BaytColors.lightGold),
                        icon: const Icon(Icons.explore_outlined, size: 17),
                        label: const Text('Navigate', style: TextStyle(fontSize: 12)),
                        onPressed: _openJumpSheet,
                      ),
                      Text(
                        '﴿${_toArabicIndic(_currentPage)}﴾',
                        style: const TextStyle(fontFamily: 'Amiri', fontSize: 18, color: BaytColors.warmIvory),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: BaytColors.lightGold),
                        icon: const Icon(Icons.auto_stories_rounded, size: 17),
                        label: const Text('Study Mode', style: TextStyle(fontSize: 12)),
                        onPressed: _openSwitchToStudyMode,
                      ),
                    ],
                  ),
                ),
              ),

            // Optional audio mini-bar (only when playing)
            ListenableBuilder(
              listenable: BaytAudioService.instance,
              builder: (_, _) {
                final audio = BaytAudioService.instance;
                if (audio.currentSurah == null || !audio.isPlaying) return const SizedBox.shrink();
                return Positioned(
                  bottom: _showChrome ? 54 : 8,
                  left: 16,
                  right: 16,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    color: BaytColors.deepEmerald,
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.graphic_eq_rounded, color: BaytColors.lightGold),
                      title: Text('Reciting ${audio.currentSurah}:${audio.currentAyah} — ${audio.selectedReciter.name}', style: const TextStyle(color: BaytColors.warmIvory, fontSize: 12)),
                      trailing: IconButton(
                        icon: const Icon(Icons.stop_circle_outlined, color: BaytColors.lightGold),
                        onPressed: audio.stop,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MushafPageContent extends StatelessWidget {
  final int pageNumber;
  final List<Ayah> ayahs;
  final double fontSize;
  final double lineHeight;
  final Color textColor;
  final Color frameColor;
  final bool isDark;
  final ValueChanged<Ayah> onVerseTap;
  final String Function(int) toArabicIndic;

  const _MushafPageContent({
    required this.pageNumber,
    required this.ayahs,
    required this.fontSize,
    required this.lineHeight,
    required this.textColor,
    required this.frameColor,
    required this.isDark,
    required this.onVerseTap,
    required this.toArabicIndic,
  });

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    if (ayahs.isEmpty) return const Center(child: Text('Loading page...'));

    // Group contiguous ayahs by Surah so every Surah start gets a traditional banner + Basmalah
    final sections = <Widget>[];
    final grouped = <int, List<Ayah>>{};
    final order = <int>[];
    for (final a in ayahs) {
      if (!grouped.containsKey(a.surah)) {
        order.add(a.surah);
        grouped[a.surah] = [];
      }
      grouped[a.surah]!.add(a);
    }

    for (final sNum in order) {
      final surah = repo.surahByNumber(sNum);
      final sAyahs = grouped[sNum]!;
      final startsHere = sAyahs.first.number == 1;

      if (startsHere) {
        sections.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 6, bottom: 8),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            decoration: BoxDecoration(
              color: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: frameColor, width: 1.0),
            ),
            child: Column(
              children: [
                Text(
                  surah.nameAr,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: fontSize + 1,
                    fontWeight: FontWeight.bold,
                    color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald,
                  ),
                ),
              ],
            ),
          ),
        );
        // Display Basmalah for every Surah except At-Tawbah (9) and Al-Fatihah (1, where it is Ayah 1)
        if (sNum != 9 && sNum != 1) {
          sections.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'Amiri', fontSize: fontSize - 1, color: textColor, height: 1.5),
              ),
            ),
          );
        }
      }

      // Continuous traditional Mushaf flow with Arabic-Indic verse markers
      final spans = <InlineSpan>[];
      for (final ayah in sAyahs) {
        spans.add(
          TextSpan(
            text: '${ayah.textUthmani} ',
            recognizer: TapGestureRecognizer()..onTap = () => onVerseTap(ayah),
          ),
        );
        spans.add(
          TextSpan(
            text: '﴿${toArabicIndic(ayah.number)}﴾  ',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: fontSize * 0.78,
              color: BaytColors.antiqueGold,
              fontWeight: FontWeight.bold,
            ),
            recognizer: TapGestureRecognizer()..onTap = () => onVerseTap(ayah),
          ),
        );
      }

      sections.add(
        RichText(
          textAlign: pageNumber <= 2 ? TextAlign.center : TextAlign.justify,
          textDirection: TextDirection.rtl,
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: fontSize,
              height: lineHeight,
              color: textColor,
            ),
            children: spans,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...sections,
          const SizedBox(height: 16),
          Center(
            child: Text(
              '— ${toArabicIndic(pageNumber)} —',
              style: TextStyle(fontFamily: 'Amiri', fontSize: 15, color: frameColor),
            ),
          ),
        ],
      ),
    );
  }
}
