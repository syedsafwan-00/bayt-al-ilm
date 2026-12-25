import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/encyclopedia_models.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'events_screen.dart';
import 'knowledge_graph_screen.dart';
import 'personalities_screen.dart';

class HistoryExplorerScreen extends StatelessWidget {
  const HistoryExplorerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: BaytColors.deepEmerald,
            child: const TabBar(
              labelColor: BaytColors.lightGold,
              unselectedLabelColor: Color(0xFFBAC8C2),
              indicatorColor: BaytColors.antiqueGold,
              tabs: [
                Tab(text: '17 Periods'),
                Tab(text: 'Timeline'),
                Tab(text: 'Key Events'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                // 17 Periods
                ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: repo.historyPeriods.length,
                  itemBuilder: (_, i) {
                    final h = repo.historyPeriods[i];
                    return Card(
                      child: ListTile(
                        onTap: () {
                          context.read<AppState>().recordRecentlyViewed('History: ${h.title}');
                          Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryPeriodDetailScreen(period: h)));
                        },
                        title: Row(
                          children: [
                            Expanded(child: Text(h.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                            Text(h.titleAr, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Amiri', fontSize: 16, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${h.span} • ${h.region}', style: const TextStyle(fontSize: 11.5, color: BaytColors.antiqueGold, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(h.intro, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                    );
                  },
                ),

                // Interactive Chronological Timeline
                ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: repo.historyPeriods.length,
                  itemBuilder: (_, i) {
                    final h = repo.historyPeriods[i];
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 30,
                            child: Column(
                              children: [
                                Container(
                                  width: 14,
                                  height: 14,
                                  margin: const EdgeInsets.only(top: 16),
                                  decoration: const BoxDecoration(shape: BoxShape.circle, color: BaytColors.antiqueGold),
                                ),
                                Expanded(
                                  child: Container(width: 2, color: BaytColors.antiqueGold.withValues(alpha: 0.4)),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Card(
                              child: ListTile(
                                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryPeriodDetailScreen(period: h))),
                                title: Text(h.span, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BaytColors.antiqueGold)),
                                subtitle: Text('${h.title}\n${h.region}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                // Key Events
                const EventsListBody(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HistoryPeriodDetailScreen extends StatelessWidget {
  final HistoryPeriod period;
  const HistoryPeriodDetailScreen({super.key, required this.period});

  @override
  Widget build(BuildContext context) {
    final h = period;
    final repo = ContentRepository.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(h.title, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Open in Knowledge Graph',
            icon: const Icon(Icons.hub_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KnowledgeGraphScreen(initialNodeId: h.id))),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(h.titleAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 28, color: BaytColors.antiqueGold)),
          Text('${h.span}  •  ${h.region}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          StatusBadge(status: ContentStatus.fromString(h.status)),
          const SizedBox(height: 10),
          _HCard('Introduction', h.intro),
          _HCard('Historical Background', h.background),
          _HCard('Causes & Consequences', h.causesConsequences),
          _HCard('Historical Significance', h.significance),
          if (h.keyPeople.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Important Personalities', style: TextStyle(fontWeight: FontWeight.w700, color: BaytColors.antiqueGold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: h.keyPeople.map((pid) {
                        final p = repo.personalities.where((x) => x.id == pid).firstOrNull;
                        if (p == null) return const SizedBox.shrink();
                        return ActionChip(
                          label: Text(p.name, style: const TextStyle(fontSize: 11.5)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: p))),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          if (h.keyEvents.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Landmark Events', style: TextStyle(fontWeight: FontWeight.w700, color: BaytColors.antiqueGold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: h.keyEvents.map((eid) {
                        final e = repo.historicalEvents.where((x) => x.id == eid).firstOrNull;
                        if (e == null) return const SizedBox.shrink();
                        return ActionChip(
                          label: Text(e.title, style: const TextStyle(fontSize: 11.5)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailScreen(event: e))),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          Card(
            color: BaytColors.disputed.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Disputed Accounts & Nuances', style: TextStyle(fontWeight: FontWeight.w700)),
                      StatusBadge(status: ContentStatus.disputed, compact: true),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(h.disputed, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                ],
              ),
            ),
          ),
          _HCard('Primary & Secondary References', h.references.map((r) => '• $r').join('\n')),
        ],
      ),
    );
  }
}

class _HCard extends StatelessWidget {
  final String title;
  final String body;
  const _HCard(this.title, this.body);
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: BaytColors.antiqueGold)),
              const SizedBox(height: 4),
              Text(body, style: const TextStyle(fontSize: 13, height: 1.5)),
            ],
          ),
        ),
      );
}
