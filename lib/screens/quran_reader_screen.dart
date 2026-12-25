import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../l10n/app_languages.dart';
import '../models/provenance.dart';
import '../models/quran_models.dart';
import '../providers/app_state.dart';
import '../services/audio_service.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'bayt_ai_screen.dart';
import 'classic_mushaf_screen.dart';

class QuranReaderScreen extends StatefulWidget {
  final int surahNumber;
  final int initialAyah;

  const QuranReaderScreen({super.key, required this.surahNumber, this.initialAyah = 1});

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> with WidgetsBindingObserver {
  late int _surahNumber;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _surahNumber = widget.surahNumber;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<AppState>();
      state.updateLastRead(_surahNumber, widget.initialAyah);
      state.startStudyTimer('quran', 'Surah $_surahNumber');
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
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _openTranslationSettings(BuildContext context) {
    final repo = ContentRepository.instance;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer<AppState>(
        builder: (_, state, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Reading & Language Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Arabic Uthmani Script'),
                  subtitle: const Text('Verbatim Tanzil Project v1.1'),
                  value: state.showArabic,
                  onChanged: (v) => state.updateReaderTypography(showAr: v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Transliteration'),
                  subtitle: const Text('Latin pronunciation aid (not sacred text)'),
                  value: state.showTransliteration,
                  onChanged: (v) => state.updateReaderTypography(showTranslit: v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show Arabic Root Hints'),
                  subtitle: const Text('Displays matched classical triliteral roots'),
                  value: state.showRootHints,
                  onChanged: (v) => state.updateReaderTypography(showRoots: v),
                ),
                const SizedBox(height: 8),
                const Text('Translation 1', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: state.quranTrans1,
                  isExpanded: true,
                  items: repo.translationCatalog
                      .map((t) => DropdownMenuItem(
                            value: t.id,
                            child: Text(
                              '${t.language} — ${t.translator}${t.bundledOffline ? '' : ' (Unavailable)'}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) state.setQuranTrans1(v);
                  },
                ),
                const SizedBox(height: 12),
                const Text('Translation 2 (Simultaneous Triple Display)', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: state.quranTrans2,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: 'none', child: Text('Off (single translation)')),
                    ...repo.translationCatalog.map((t) => DropdownMenuItem(
                          value: t.id,
                          child: Text(
                            '${t.language} — ${t.translator}${t.bundledOffline ? '' : ' (Unavailable)'}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        )),
                  ],
                  onChanged: (v) {
                    if (v != null) state.setQuranTrans2(v);
                  },
                ),
                const SizedBox(height: 16),
                Text('Arabic Font Size: ${state.arabicFontSize.round()}'),
                Slider(
                  min: 18,
                  max: 42,
                  value: state.arabicFontSize,
                  onChanged: (v) => state.updateReaderTypography(arabic: v),
                ),
                Text('Translation Font Size: ${state.translationFontSize.round()}'),
                Slider(
                  min: 12,
                  max: 24,
                  value: state.translationFontSize,
                  onChanged: (v) => state.updateReaderTypography(translation: v),
                ),
                Text('Line Spacing: ${state.lineSpacing.toStringAsFixed(1)}'),
                Slider(
                  min: 1.3,
                  max: 2.6,
                  value: state.lineSpacing,
                  onChanged: (v) => state.updateReaderTypography(spacing: v),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openWordByWord(BuildContext context, Ayah ayah) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        maxChildSize: 0.92,
        builder: (_, sc) => FutureBuilder<List<WbwWord>>(
          future: ContentRepository.instance.getWordByWord(ayah.surah, ayah.number),
          builder: (_, snap) {
            return ListView(
              controller: sc,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Word-by-Word Explorer • ${ayah.key}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const StatusBadge(status: ContentStatus.verified, compact: true),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Source: Quran Foundation API v4 (api.quran.com). Literal word glosses are distinct from contextual translations.',
                  style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey),
                ),
                const SizedBox(height: 14),
                if (snap.connectionState == ConnectionState.waiting)
                  const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                else if (snap.data == null || snap.data!.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Word-by-word data for this Surah is not bundled offline yet. Connect to the internet once to fetch and cache it locally from api.quran.com/api/v4. (Surahs 1 and 103–114 are pre-bundled offline.)',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    textDirection: TextDirection.rtl,
                    children: snap.data!.map((w) {
                      return Container(
                        width: 130,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.45)),
                          color: BaytColors.deepEmerald.withValues(alpha: 0.05),
                        ),
                        child: Column(
                          children: [
                            Text(
                              w.ar,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(fontFamily: 'Amiri', fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(w.translit, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: BaytColors.antiqueGold, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(w.glossEn, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5)),
                            Text('#${w.pos}', style: const TextStyle(fontSize: 9, color: BaytColors.neutralGrey)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openTafsir(BuildContext context, Ayah ayah) {
    final repo = ContentRepository.instance;
    String activeSlug = context.read<AppState>().tafsirSlug;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final meta = repo.tafsirCatalog.where((t) => t.slug == activeSlug).firstOrNull ?? repo.tafsirCatalog.first;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.94,
            builder: (_, sc) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Tafsir • ${ayah.key}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const StatusBadge(status: ContentStatus.verified, compact: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: meta.slug,
                    isExpanded: true,
                    items: repo.tafsirCatalog
                        .map((t) => DropdownMenuItem(value: t.slug, child: Text('${t.title} — ${t.author}', style: const TextStyle(fontSize: 12.5))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setSheetState(() => activeSlug = v);
                        context.read<AppState>().setLanguagePref('tafsir_slug', v);
                      }
                    },
                  ),
                  const SizedBox(height: 6),
                  Text('Author: ${meta.author} • Source: spa5k/tafsir_api mirror', style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
                  const Divider(height: 18),
                  Expanded(
                    child: FutureBuilder<String?>(
                      future: repo.getTafsirEntry(meta.slug, ayah.surah, ayah.number),
                      builder: (_, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final text = snap.data;
                        if (text == null || text.isEmpty) {
                          return const Center(
                            child: Text(
                              'Tafsir for this Ayah is not bundled offline yet. Connect once to fetch & cache it from the verified Tafsir mirror. (Surahs 1, 112 & 2:255 are pre-bundled offline.)',
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        final isRtl = meta.direction == 'rtl';
                        return SingleChildScrollView(
                          controller: sc,
                          child: SelectableText(
                            text,
                            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                            style: TextStyle(
                              fontFamily: isRtl ? 'Amiri' : 'Inter',
                              fontSize: isRtl ? 19 : 14.5,
                              height: 1.7,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openNoteDialog(BuildContext context, Ayah ayah, SurahInfo surah) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Note • ${surah.englishName} ${ayah.key}'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Write your personal reflection or study note...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              await context.read<AppState>().saveNote(
                    itemType: 'quran',
                    itemRef: ayah.key,
                    title: '${surah.englishName} ${ayah.key}',
                    content: ctrl.text.trim(),
                  );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Note saved privately to My Learning.')));
              }
            },
            child: const Text('Save Note'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final surah = repo.surahByNumber(_surahNumber);
    final ayahs = repo.ayahsForSurah(_surahNumber);
    final t1 = repo.getLoadedTranslation(state.quranTrans1);
    final t2 = state.quranTrans2 == 'none' ? null : repo.getLoadedTranslation(state.quranTrans2);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t1Unavailable = state.quranTrans1 == 'kas_unavailable';
    final t2Unavailable = state.quranTrans2 == 'kas_unavailable';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${surah.number}. ${surah.englishName}', style: const TextStyle(fontSize: 16)),
            Text('${surah.nameAr} • ${surah.ayahCount} Ayahs • ${surah.revelationType}', style: const TextStyle(fontSize: 11, color: BaytColors.lightGold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Switch to Classic Mushaf Mode',
            icon: const Icon(Icons.menu_book_rounded, color: BaytColors.lightGold),
            onPressed: () {
              final pg = repo.pageForAyah(surah.number, state.lastSurah == surah.number ? state.lastAyah : 1);
              state.setQuranMode('mushaf');
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: pg)),
              );
            },
          ),
          IconButton(
            tooltip: 'Mark Read Today',
            icon: const Icon(Icons.check_circle_outline_rounded),
            onPressed: () {
              state.logQuickReading('quran', 'Surah ${surah.number}', itemsCount: surah.ayahCount.clamp(1, 30), seconds: 120);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Logged ${surah.englishName} in My Learning.')));
            },
          ),
          IconButton(
            tooltip: 'Translation & Typography',
            icon: const Icon(Icons.translate_rounded),
            onPressed: () => _openTranslationSettings(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Active Translation & Attribution strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: isDark ? BaytColors.forestSurface : BaytColors.parchment,
            child: Row(
              children: [
                const StatusBadge(status: ContentStatus.verified, compact: true),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tanzil v1.1${t1 != null ? ' • T1: ${t1.meta.language} (${t1.meta.translator})' : ''}'
                    '${t2 != null ? ' • T2: ${t2.meta.language}' : ''}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5),
                  ),
                ),
                Text(
                  '${(state.activeSessionSeconds ~/ 60)}:${(state.activeSessionSeconds % 60).toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: BaytColors.antiqueGold),
                ),
              ],
            ),
          ),
          if (t1Unavailable || t2Unavailable)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              color: BaytColors.unavailable.withValues(alpha: 0.14),
              child: Text(
                AppLanguages.byCode('ks').availabilityNote ?? '',
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
              itemCount: ayahs.length + 1,
              itemBuilder: (ctx, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.5)),
                        color: (isDark ? BaytColors.forestCard : BaytColors.deepEmerald).withValues(alpha: isDark ? 1 : 0.06),
                      ),
                      child: Column(
                        children: [
                          Text(
                            surah.nameAr,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(fontFamily: 'Amiri', fontSize: 30, fontWeight: FontWeight.bold, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald),
                          ),
                          Text('${surah.englishName} — ${surah.englishTranslation}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          if (surah.number != 9 && surah.number != 1) ...[
                            const SizedBox(height: 10),
                            const Text(
                              'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                              textDirection: TextDirection.rtl,
                              style: TextStyle(fontFamily: 'Amiri', fontSize: 24),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }
                final ayah = ayahs[i - 1];
                final bookmarked = state.isBookmarked('quran', ayah.key);
                final tr1Text = t1?.verses[ayah.key];
                final tr2Text = t2?.verses[ayah.key];

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: BaytColors.antiqueGold.withValues(alpha: 0.16),
                              ),
                              child: Text(ayah.key, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Play Ayah Recitation',
                                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                                  onPressed: () => BaytAudioService.instance.playAyah(ayah.surah, ayah.number),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Word-by-Word Explorer',
                                  icon: const Icon(Icons.spellcheck_rounded, size: 19),
                                  onPressed: () => _openWordByWord(context, ayah),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Tafsir',
                                  icon: const Icon(Icons.auto_stories_outlined, size: 19),
                                  onPressed: () => _openTafsir(context, ayah),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Bookmark',
                                  icon: Icon(bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 20, color: bookmarked ? BaytColors.antiqueGold : null),
                                  onPressed: () => state.toggleBookmark(
                                    itemType: 'quran',
                                    itemRef: ayah.key,
                                    title: '${surah.englishName} ${ayah.key}',
                                    snippet: tr1Text ?? ayah.textUthmani,
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  iconSize: 19,
                                  onSelected: (act) {
                                    final attr = 'Quran ${ayah.key} (${surah.englishName})\n${ayah.textUthmani}'
                                        '${tr1Text != null ? '\n\n$tr1Text\n— ${t1!.meta.translator} (${t1.meta.language})' : ''}'
                                        '\nSource: Tanzil Uthmani v1.1 (tanzil.net) via Bayt al-Ilm';
                                    if (act == 'copy') {
                                      Clipboard.setData(ClipboardData(text: attr));
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied verse with source attribution.')));
                                    } else if (act == 'share') {
                                      Share.share(attr);
                                    } else if (act == 'note') {
                                      _openNoteDialog(context, ayah, surah);
                                    } else if (act == 'ai') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => BaytAiScreen(initialQuery: 'Surah ${surah.englishName} ${ayah.key}'),
                                        ),
                                      );
                                    } else if (act == 'report') {
                                      showCorrectionReportDialog(
                                        context,
                                        contentType: 'Quran',
                                        reference: ayah.key,
                                        onSubmit: (issue, src) => state.submitCorrection(
                                          contentType: 'Quran',
                                          reference: ayah.key,
                                          issueDescription: issue,
                                          suggestedSource: src,
                                        ),
                                      );
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'ai', child: Text('Ask Bayt AI about this Ayah')),
                                    PopupMenuItem(value: 'note', child: Text('Add Personal Note')),
                                    PopupMenuItem(value: 'copy', child: Text('Copy with Attribution')),
                                    PopupMenuItem(value: 'share', child: Text('Share with Reference')),
                                    PopupMenuItem(value: 'report', child: Text('Report Correction')),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (repo.asbabNuzul[ayah.key] != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: BaytColors.reviewed.withValues(alpha: 0.09),
                            ),
                            child: Text(
                              'Revelation Context (Asbab al-Nuzul): ${repo.asbabNuzul[ayah.key]!.context}\nSource: ${repo.asbabNuzul[ayah.key]!.source}',
                              style: const TextStyle(fontSize: 11, height: 1.4),
                            ),
                          ),
                        ],
                        if (state.showArabic) ...[
                          const SizedBox(height: 10),
                          SelectableText(
                            ayah.textUthmani,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: state.arabicFontSize,
                              height: state.lineSpacing,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                        if (state.showTransliteration && repo.transliterationMap[ayah.key] != null) ...[
                          const SizedBox(height: 8),
                          SelectableText(
                            repo.transliterationMap[ayah.key]!,
                            style: TextStyle(
                              fontSize: state.translationFontSize - 1,
                              color: BaytColors.antiqueGold,
                              fontStyle: FontStyle.italic,
                              height: 1.5,
                            ),
                          ),
                        ],
                        if (state.showRootHints) ...[
                          Builder(
                            builder: (_) {
                              final matchedRoots = repo.arabicRoots
                                  .where((r) => r.quranRef.split(',').map((s) => s.trim()).contains(ayah.key))
                                  .toList();
                              if (matchedRoots.isEmpty) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: matchedRoots
                                      .map((r) => Chip(
                                            visualDensity: VisualDensity.compact,
                                            label: Text(
                                              'Root ${r.root} (${r.translit}): ${r.coreMeaning}',
                                              style: const TextStyle(fontSize: 10.5),
                                            ),
                                          ))
                                      .toList(),
                                ),
                              );
                            },
                          ),
                        ],
                        if (tr1Text != null) ...[
                          const Divider(height: 20),
                          SelectableText(
                            tr1Text,
                            textDirection: t1!.meta.direction == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
                            textAlign: t1.meta.direction == 'rtl' ? TextAlign.right : TextAlign.left,
                            style: TextStyle(
                              fontFamily: BaytTheme.fontForLang(t1.meta.langCode),
                              fontSize: state.translationFontSize,
                              height: 1.65,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${t1.meta.language} • ${t1.meta.translator}',
                            style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic),
                          ),
                        ],
                        if (tr2Text != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: BaytColors.antiqueGold.withValues(alpha: 0.08),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SelectableText(
                                  tr2Text,
                                  textDirection: t2!.meta.direction == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
                                  textAlign: t2.meta.direction == 'rtl' ? TextAlign.right : TextAlign.left,
                                  style: TextStyle(
                                    fontFamily: BaytTheme.fontForLang(t2.meta.langCode),
                                    fontSize: state.translationFontSize,
                                    height: 1.7,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${t2.meta.language} • ${t2.meta.translator}',
                                  style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomSheet: ListenableBuilder(
        listenable: BaytAudioService.instance,
        builder: (_, _) {
          final audio = BaytAudioService.instance;
          if (audio.currentSurah == null) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? BaytColors.forestCard : BaytColors.deepEmerald,
              border: const Border(top: BorderSide(color: BaytColors.antiqueGold, width: 1)),
            ),
            child: Row(
              children: [
                IconButton(
                  color: BaytColors.lightGold,
                  icon: Icon(audio.isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded, size: 30),
                  onPressed: audio.togglePlayPause,
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Surah ${audio.currentSurah}:${audio.currentAyah} — ${audio.selectedReciter.name}',
                        style: const TextStyle(color: BaytColors.warmIvory, fontSize: 12, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        audio.errorMessage ?? audio.selectedReciter.sourceAttribution,
                        style: const TextStyle(color: Color(0xFFBAC8C2), fontSize: 10),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  color: BaytColors.warmIvory,
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => audio.stop(),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_surahNumber > 1)
            FloatingActionButton.small(
              heroTag: 'prevSurah',
              tooltip: 'Previous Surah',
              onPressed: () {
                setState(() => _surahNumber--);
                _scrollCtrl.jumpTo(0);
                state.updateLastRead(_surahNumber, 1);
              },
              child: const Icon(Icons.chevron_left_rounded),
            ),
          const SizedBox(width: 8),
          if (_surahNumber < 114)
            FloatingActionButton.small(
              heroTag: 'nextSurah',
              tooltip: 'Next Surah',
              onPressed: () {
                setState(() => _surahNumber++);
                _scrollCtrl.jumpTo(0);
                state.updateLastRead(_surahNumber, 1);
              },
              child: const Icon(Icons.chevron_right_rounded),
            ),
        ],
      ),
    );
  }
}
