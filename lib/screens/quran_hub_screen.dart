import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'audio_centre_screen.dart';
import 'classic_mushaf_screen.dart';
import 'quran_reader_screen.dart';

class QuranHubScreen extends StatefulWidget {
  const QuranHubScreen({super.key});

  @override
  State<QuranHubScreen> createState() => _QuranHubScreenState();
}

class _QuranHubScreenState extends State<QuranHubScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  String _filter = '';

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _promptJumpToPage(BuildContext context) {
    final ctrl = TextEditingController(text: '${context.read<AppState>().lastMushafPage}');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to Mushaf Page'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Page number (1–604)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final p = int.tryParse(ctrl.text.trim());
              if (p != null && p >= 1 && p <= 604) {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: p)));
              }
            },
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filteredSurahs = repo.surahs.where((s) {
      if (_filter.trim().isEmpty) return true;
      final q = _filter.trim().toLowerCase();
      return s.englishName.toLowerCase().contains(q) ||
          s.englishTranslation.toLowerCase().contains(q) ||
          '${s.number}' == q ||
          s.nameAr.contains(_filter.trim());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Column(
            children: [
              // Dual Mode Launcher: Classic Mushaf Mode & Study Mode
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: state.lastMushafPage)),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: BaytColors.deepEmerald,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.65)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.menu_book_rounded, color: BaytColors.lightGold, size: 18),
                                SizedBox(width: 6),
                                Text('Classic Mushaf', style: TextStyle(color: BaytColors.warmIvory, fontWeight: FontWeight.w700, fontSize: 13)),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text('604 pages • p.${state.lastMushafPage}', style: const TextStyle(color: Color(0xFFBAC8C2), fontSize: 11)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => QuranReaderScreen(surahNumber: state.lastSurah, initialAyah: state.lastAyah)),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? BaytColors.forestCard : BaytColors.parchment,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.auto_stories_rounded, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald, size: 18),
                                const SizedBox(width: 6),
                                const Text('Study Mode', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text('${state.lastSurah}:${state.lastAyah} • Multi-lang', style: const TextStyle(color: BaytColors.neutralGrey, fontSize: 11)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      StatusBadge(status: ContentStatus.verified, compact: true),
                      SizedBox(width: 6),
                      Text('Tanzil v1.1 • 604p', style: TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
                    ],
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => _promptJumpToPage(context),
                        icon: const Icon(Icons.find_in_page_outlined, size: 15),
                        label: const Text('Page', style: TextStyle(fontSize: 11.5)),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AudioCentreScreen())),
                        icon: const Icon(Icons.headphones_rounded, size: 15),
                        label: const Text('Audio', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ],
              ),
              TextField(
                onChanged: (v) => setState(() => _filter = v),
                decoration: const InputDecoration(
                  hintText: 'Filter Surah by name, meaning, or number (1–114)...',
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tabs,
          isScrollable: true,
          labelColor: isDark ? BaytColors.lightGold : BaytColors.deepEmerald,
          indicatorColor: BaytColors.antiqueGold,
          tabs: const [
            Tab(text: '114 Surahs'),
            Tab(text: '30 Juz'),
            Tab(text: '60 Hizb'),
            Tab(text: '15 Sajdahs'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              // Surahs
              ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                itemCount: filteredSurahs.length,
                itemBuilder: (ctx, i) {
                  final s = filteredSurahs[i];
                  final mem = state.memorization[s.number];
                  final startPg = repo.surahStartPage[s.number] ?? 1;
                  return Card(
                    child: ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => state.quranMode == 'mushaf'
                              ? ClassicMushafScreen(initialPage: startPg)
                              : QuranReaderScreen(surahNumber: s.number),
                        ),
                      ),
                      leading: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          '${s.number}',
                          style: TextStyle(fontWeight: FontWeight.w700, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald),
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(child: Text(s.englishName, style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text(
                            s.nameAr,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 19,
                              color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald,
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        '${s.englishTranslation} • p.$startPg • ${s.ayahCount} ayahs'
                        '${mem != null && mem.status != 'not_started' ? ' • Hifz: ${mem.status}' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  );
                },
              ),
              // Juz
              ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: repo.juzs.length,
                itemBuilder: (ctx, i) {
                  final j = repo.juzs[i];
                  final startSurah = repo.surahByNumber(j.surah);
                  final pg = repo.pageForAyah(j.surah, j.ayah);
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: BaytColors.antiqueGold.withValues(alpha: 0.2),
                        child: Text('${j.juz}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      title: Text('Juz ${j.juz}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${startSurah.englishName} (${j.surah}:${j.ayah}) • Page $pg'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => state.quranMode == 'mushaf'
                              ? ClassicMushafScreen(initialPage: pg)
                              : QuranReaderScreen(surahNumber: j.surah, initialAyah: j.ayah),
                        ),
                      ),
                    ),
                  );
                },
              ),
              // 60 Hizb
              ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: 60,
                itemBuilder: (ctx, i) {
                  final h = i + 1;
                  final info = repo.hizbStarts[h];
                  final sNum = info != null ? info[0] : 1;
                  final aNum = info != null ? info[1] : 1;
                  final pg = info != null ? info[2] : 1;
                  final sName = repo.surahByNumber(sNum).englishName;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: BaytColors.deepEmerald.withValues(alpha: 0.14),
                        child: Text('$h', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                      title: Text('Hizb $h', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('Starts at $sName ($sNum:$aNum) • Page $pg'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => state.quranMode == 'mushaf'
                              ? ClassicMushafScreen(initialPage: pg)
                              : QuranReaderScreen(surahNumber: sNum, initialAyah: aNum),
                        ),
                      ),
                    ),
                  );
                },
              ),
              // Sajdahs
              ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: repo.sajdas.length,
                itemBuilder: (ctx, i) {
                  final sj = repo.sajdas[i];
                  final sNum = sj['surah'] as int? ?? 7;
                  final aNum = sj['ayah'] as int? ?? 206;
                  final oblig = sj['obligatory'] == true;
                  final surah = repo.surahByNumber(sNum);
                  final pg = repo.pageForAyah(sNum, aNum);
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.mosque_outlined, color: BaytColors.antiqueGold),
                      title: Text('${surah.englishName} $sNum:$aNum • p.$pg', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(oblig ? 'Obligatory (per Hanafi) / Recommended (others)' : 'Recommended Sajdah al-Tilawah'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => state.quranMode == 'mushaf'
                              ? ClassicMushafScreen(initialPage: pg)
                              : QuranReaderScreen(surahNumber: sNum, initialAyah: aNum),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
