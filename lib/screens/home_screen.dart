import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../l10n/app_languages.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/hijri_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_icon.dart';
import '../widgets/bayt_patterns.dart';
import 'bayt_ai_screen.dart';
import 'classic_mushaf_screen.dart';
import 'comparative_screen.dart';
import 'knowledge_graph_screen.dart';
import 'personalities_screen.dart';
import 'quran_reader_screen.dart';
import 'search_screen.dart';
import 'tools_screen.dart';
import 'topic_research_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;
  const HomeScreen({super.key, required this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final lastSurah = repo.surahByNumber(state.lastSurah);
    final hijri = HijriService.fromGregorian(DateTime.now());
    final prayers = state.currentPrayerTimes();
    final goalPct = (state.todayQuranCount / state.dailyAyahGoal).clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    String fmtTime(DateTime d) {
      final hh = d.hour.toString().padLeft(2, '0');
      final mm = d.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }

    return IslamicPatternBackground(
      opacity: 0.035,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Welcome Hero Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [BaytColors.darkForest, BaytColors.deepEmerald],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'السَّلَامُ عَلَيْكُمْ',
                          style: TextStyle(fontFamily: 'Amiri', fontSize: 22, color: BaytColors.lightGold),
                        ),
                        Text(
                          AppLanguages.tr(state.uiLang, 'tagline'),
                          style: const TextStyle(color: Color(0xFFDDE3DE), fontSize: 13),
                        ),
                      ],
                    ),
                    const StatusBadge(status: ContentStatus.verified, compact: true),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${hijri.formatEn()}  •  ${state.selectedCity.name.split(',').first}',
                  style: const TextStyle(color: Color(0xFFBAC8C2), fontSize: 12),
                ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded, color: BaytColors.lightGold, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppLanguages.tr(state.uiLang, 'search_hint'),
                            style: const TextStyle(color: Color(0xFFDCE5DF), fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Continue Reading Card (preserves last mode & page!)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(
                backgroundColor: BaytColors.deepEmerald.withValues(alpha: 0.12),
                child: Text('${lastSurah.number}', style: TextStyle(fontWeight: FontWeight.w700, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
              ),
              title: Text(AppLanguages.tr(state.uiLang, 'continue_reading'), style: const TextStyle(fontSize: 12, color: BaytColors.neutralGrey)),
              subtitle: Text(
                '${lastSurah.englishName} • ${state.quranMode == 'mushaf' ? 'Mushaf p.${state.lastMushafPage}' : 'Ayah ${state.lastAyah}'}',
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
              trailing: FilledButton.tonal(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => state.quranMode == 'mushaf'
                        ? ClassicMushafScreen(initialPage: state.lastMushafPage)
                        : QuranReaderScreen(surahNumber: state.lastSurah, initialAyah: state.lastAyah),
                  ),
                ),
                child: Text(state.quranMode == 'mushaf' ? 'Mushaf' : 'Study'),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Featured: Explore a Topic Research Engine
          Card(
            color: isDark ? BaytColors.forestCard : BaytColors.parchment,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: const CircleAvatar(
                backgroundColor: BaytColors.deepEmerald,
                child: Icon(Icons.travel_explore_rounded, color: BaytColors.lightGold, size: 22),
              ),
              title: const Text('Explore a Topic — Research Engine', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(
                'Badr, Uhud, Hudaybiyyah, Seerah, Quran compilation & more (${repo.researchTopics.length} dossiers)',
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopicResearchScreen())),
            ),
          ),
          const SizedBox(height: 8),

          // Daily Goal + Prayer Snapshot Row
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Daily Goal', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Text('${state.currentStreakDays}d streak', style: const TextStyle(fontSize: 11, color: BaytColors.antiqueGold, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('${state.todayQuranCount} / ${state.dailyAyahGoal} ayahs', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: goalPct,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(8),
                          color: isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald,
                          backgroundColor: BaytColors.antiqueGold.withValues(alpha: 0.18),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolsScreen())),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Prayer Times', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          const SizedBox(height: 6),
                          Text('Fajr ${fmtTime(prayers.fajr)} • Dhuhr ${fmtTime(prayers.dhuhr)}', style: const TextStyle(fontSize: 11.5)),
                          Text('Asr ${fmtTime(prayers.asr)} • Maghrib ${fmtTime(prayers.maghrib)}', style: const TextStyle(fontSize: 11.5)),
                          const SizedBox(height: 2),
                          Text(
                            state.locationConfigured
                                ? '${state.selectedCity.name.split(",").first} • ${state.hanafiAsr ? "Hanafi" : "Std"}'
                                : 'Tap to set your location',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10, color: state.locationConfigured ? BaytColors.neutralGrey : BaytColors.pending, fontWeight: state.locationConfigured ? FontWeight.w400 : FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Quick Access Grid
          const Text('Explore the Institution', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _QuickCard(
                icon: Icons.menu_book_rounded,
                title: 'Holy Quran',
                subtitle: '114 Surahs • 6,236 Ayahs\n12 offline translations',
                onTap: () => onNavigateTab(1),
              ),
              _QuickCard(
                icon: Icons.library_books_rounded,
                title: 'Hadith Library',
                subtitle: '10 collections • Gradings\nSunnah.com metadata',
                onTap: () => onNavigateTab(2),
              ),
              _QuickCard(
                icon: Icons.people_alt_rounded,
                title: 'Personalities',
                subtitle: '${repo.personalities.length} biographies\nProphets, Sahabah & more',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonalitiesScreen())),
              ),
              _QuickCard(
                icon: Icons.history_edu_rounded,
                title: 'Islamic History',
                subtitle: '${repo.historyPeriods.length} eras & timeline\nIncl. Kashmir & Andalusia',
                onTap: () => onNavigateTab(3),
              ),
              _QuickCard(
                icon: Icons.hub_rounded,
                title: 'Knowledge Graph',
                subtitle: 'Connected people, eras,\nbattles, books & Quran',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KnowledgeGraphScreen())),
              ),
              _QuickCard(
                icon: Icons.auto_awesome_rounded,
                title: 'Bayt AI Research',
                subtitle: 'Live multi-source RAG\nCited & grounded',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BaytAiScreen())),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Daily Knowledge Recommendation
          Builder(
            builder: (_) {
              final dayIdx = DateTime.now().day % repo.personalities.length;
              final daily = repo.personalities[dayIdx];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: BaytColors.deepEmerald,
                    child: Icon(Icons.lightbulb_outline_rounded, color: BaytColors.lightGold, size: 20),
                  ),
                  title: const Text('Daily Knowledge Recommendation', style: TextStyle(fontSize: 11.5, color: BaytColors.antiqueGold, fontWeight: FontWeight.w700)),
                  subtitle: Text('${daily.name} (${daily.birthDeath}) — ${daily.category}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: daily))),
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Verified Library Coverage Summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 18, color: BaytColors.verified),
                      SizedBox(width: 8),
                      Text('Authenticity & Coverage Transparency', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• Quran Uthmani: Verbatim Tanzil Project v1.1 (CC BY 3.0) — 114/114 Surahs, 6,236/6,236 Ayahs.\n'
                    '• Translations: 12 verified languages bundled offline; Kashmiri honestly marked unavailable pending licensed text.\n'
                    '• Hadith: Complete 40-Hadith editions (Nawawi, Dehlawi, Qudsi) + Book 1 previews of major Six & Muwatta; full collections downloadable.',
                    style: TextStyle(fontSize: 12, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.public_rounded, size: 16),
                      label: const Text('Comparative Scriptures'),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ComparativeScreen())),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              BaytIcon(icon, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald, size: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey, height: 1.25)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
