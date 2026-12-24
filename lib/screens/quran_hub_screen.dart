import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'audio_centre_screen.dart';
import 'quran_reader_screen.dart';

class QuranHubScreen extends StatefulWidget {
  const QuranHubScreen({super.key});

  @override
  State<QuranHubScreen> createState() => _QuranHubScreenState();
}

class _QuranHubScreenState extends State<QuranHubScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  String _filter = '';

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      StatusBadge(status: ContentStatus.verified, compact: true),
                      SizedBox(width: 8),
                      Text('Tanzil Uthmani v1.1 • 6,236 Ayahs', style: TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AudioCentreScreen())),
                    icon: const Icon(Icons.headphones_rounded, size: 16),
                    label: const Text('Audio', style: TextStyle(fontSize: 12)),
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
          labelColor: isDark ? BaytColors.lightGold : BaytColors.deepEmerald,
          indicatorColor: BaytColors.antiqueGold,
          tabs: const [
            Tab(text: '114 Surahs'),
            Tab(text: '30 Juz'),
            Tab(text: '15 Sajdahs'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                itemCount: filteredSurahs.length,
                itemBuilder: (ctx, i) {
                  final s = filteredSurahs[i];
                  final mem = state.memorization[s.number];
                  return Card(
                    child: ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => QuranReaderScreen(surahNumber: s.number)),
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
                        '${s.englishTranslation} • ${s.revelationType} • ${s.ayahCount} ayahs'
                        '${mem != null && mem.status != 'not_started' ? ' • Hifz: ${mem.status}' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  );
                },
              ),
              ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: repo.juzs.length,
                itemBuilder: (ctx, i) {
                  final j = repo.juzs[i];
                  final startSurah = repo.surahByNumber(j.surah);
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: BaytColors.antiqueGold.withValues(alpha: 0.2),
                        child: Text('${j.juz}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      title: Text('Juz ${j.juz}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('Starts at ${startSurah.englishName} (${j.surah}:${j.ayah})'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => QuranReaderScreen(surahNumber: j.surah, initialAyah: j.ayah),
                        ),
                      ),
                    ),
                  );
                },
              ),
              ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: repo.sajdas.length,
                itemBuilder: (ctx, i) {
                  final sj = repo.sajdas[i];
                  final sNum = sj['surah'] as int? ?? 7;
                  final aNum = sj['ayah'] as int? ?? 206;
                  final oblig = sj['obligatory'] == true;
                  final surah = repo.surahByNumber(sNum);
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.mosque_outlined, color: BaytColors.antiqueGold),
                      title: Text('${surah.englishName} $sNum:$aNum', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(oblig ? 'Obligatory (per Hanafi) / Recommended (others)' : 'Recommended Sajdah al-Tilawah'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => QuranReaderScreen(surahNumber: sNum, initialAyah: aNum)),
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
