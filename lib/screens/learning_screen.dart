import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/db_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'classic_mushaf_screen.dart';
import 'quran_reader_screen.dart';
import 'topic_research_screen.dart';

class LearningScreen extends StatelessWidget {
  const LearningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final mins = state.totalStudySeconds ~/ 60;

    // Build last 7 days activity chart
    final now = DateTime.now();
    final chartData = List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      final iso = d.toIso8601String().substring(0, 10);
      final total = state.sessions.where((s) => s.dateIso == iso).fold<int>(0, (sum, s) => sum + s.itemsCount);
      return MapEntry('${d.day}/${d.month}', total);
    });

    final memorizedCount = state.memorization.values.where((m) => m.status == 'memorized').length;

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Container(
            color: BaytColors.deepEmerald,
            child: const TabBar(
              isScrollable: true,
              labelColor: BaytColors.lightGold,
              unselectedLabelColor: Color(0xFFBAC8C2),
              indicatorColor: BaytColors.antiqueGold,
              tabs: [
                Tab(text: 'Overview'),
                Tab(text: 'Bookmarks'),
                Tab(text: 'Notes'),
                Tab(text: 'Memorisation'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                // 1. Overview & Reports
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Row(
                      children: [
                        Expanded(child: _StatCard('Streak', '${state.currentStreakDays} days', Icons.local_fire_department_outlined)),
                        const SizedBox(width: 8),
                        Expanded(child: _StatCard('Study Time', '$mins min', Icons.timer_outlined)),
                        const SizedBox(width: 8),
                        Expanded(child: _StatCard('Saved', '${state.bookmarks.length}', Icons.bookmark_outline_rounded)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('7-Day Study Activity', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                            const SizedBox(height: 12),
                            ActivityBarChart(data: chartData),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Daily Quran Goal: ${state.dailyAyahGoal} ayahs', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Slider(
                              min: 5,
                              max: 50,
                              divisions: 9,
                              value: state.dailyAyahGoal.clamp(5, 50).toDouble(),
                              onChanged: (v) => state.setDailyGoal(v.round()),
                            ),
                            Text('Today: ${state.todayQuranCount} / ${state.dailyAyahGoal} ayahs • Hifz marked memorized: $memorizedCount / 114 surahs', style: const TextStyle(fontSize: 12, color: BaytColors.neutralGrey)),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.download_outlined),
                            title: const Text('Export My Learning Data (JSON)'),
                            subtitle: const Text('Private local export — zero cloud upload required'),
                            onTap: () async {
                              final json = await DbService.instance.exportUserDataJson();
                              await Share.share(json, subject: 'BAYT AL-ILM Learning Data Export');
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.delete_outline_rounded, color: BaytColors.disputed),
                            title: const Text('Delete Personal Activity History'),
                            subtitle: const Text('Clears bookmarks, notes, sessions & memorisation'),
                            onTap: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Clear Personal Data?'),
                                  content: const Text('This permanently removes local bookmarks, notes, reading sessions, and memorisation tracking.'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                    FilledButton(
                                      style: FilledButton.styleFrom(backgroundColor: BaytColors.disputed),
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) await state.wipePersonalData();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // 2. Bookmarks
                state.bookmarks.isEmpty
                    ? const Center(child: Text('No bookmarks saved yet.\nBookmark any Quran verse or Hadith while reading.', textAlign: TextAlign.center, style: TextStyle(color: BaytColors.neutralGrey)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: state.bookmarks.length,
                        itemBuilder: (ctx, i) {
                          final b = state.bookmarks[i];
                          return Card(
                            child: ListTile(
                              title: Text('${b.title} (${b.itemType})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                              subtitle: Text(b.snippet, maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                                onPressed: () => state.toggleBookmark(
                                  itemType: b.itemType,
                                  itemRef: b.itemRef,
                                  title: b.title,
                                  snippet: b.snippet,
                                ),
                              ),
                              onTap: () {
                                if (b.itemType == 'quran') {
                                  final parts = b.itemRef.split(':');
                                  final s = int.tryParse(parts[0]) ?? 1;
                                  final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => QuranReaderScreen(surahNumber: s, initialAyah: a)));
                                } else if (b.itemType == 'mushaf_page') {
                                  final p = int.tryParse(b.itemRef.replaceAll('page:', '')) ?? 1;
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: p)));
                                } else if (b.itemType == 'research') {
                                  final t = repo.researchTopics.where((x) => x.id == b.itemRef).firstOrNull;
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => TopicResearchScreen(initialTopic: t, initialQuery: b.title)));
                                }
                              },
                            ),
                          );
                        },
                      ),

                // 3. Notes
                state.notes.isEmpty
                    ? const Center(child: Text('No personal notes saved yet.\nUse the menu on any Quran verse to add study reflections.', textAlign: TextAlign.center, style: TextStyle(color: BaytColors.neutralGrey)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: state.notes.length,
                        itemBuilder: (ctx, i) {
                          final n = state.notes[i];
                          return Card(
                            child: ListTile(
                              title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(n.content),
                              trailing: n.id == null
                                  ? null
                                  : IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded),
                                      onPressed: () => state.deleteNote(n.id!),
                                    ),
                            ),
                          );
                        },
                      ),

                // 4. Memorisation (Hifz) Tracker
                ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: repo.surahs.length,
                  itemBuilder: (ctx, i) {
                    final s = repo.surahs[i];
                    final entry = state.memorization[s.number];
                    final curStatus = entry?.status ?? 'not_started';
                    return Card(
                      child: ListTile(
                        title: Text('${s.number}. ${s.englishName} (${s.nameAr})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                        subtitle: Text('Revisions: ${entry?.revisions ?? 0}${entry != null ? ' • Last: ${entry.lastRevised}' : ''}', style: const TextStyle(fontSize: 11.5)),
                        trailing: DropdownButton<String>(
                          value: curStatus,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 'not_started', child: Text('Not started', style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(value: 'in_progress', child: Text('In progress', style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(value: 'needs_revision', child: Text('Revise', style: TextStyle(fontSize: 12))),
                            DropdownMenuItem(value: 'memorized', child: Text('Memorized', style: TextStyle(fontSize: 12))),
                          ],
                          onChanged: (v) {
                            if (v != null) state.setSurahMemorization(s.number, v, incrementRevision: v == 'memorized' || v == 'in_progress');
                          },
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _StatCard(this.label, this.value, this.icon);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, size: 20, color: BaytColors.antiqueGold),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            Text(label, style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
          ],
        ),
      ),
    );
  }
}
