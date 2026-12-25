import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/encyclopedia_models.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'bayt_ai_screen.dart';
import 'classic_mushaf_screen.dart';
import 'knowledge_graph_screen.dart';
import 'personalities_screen.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historical Events Database')),
      body: const EventsListBody(),
    );
  }
}

class EventsListBody extends StatelessWidget {
  const EventsListBody({super.key});
  @override
  Widget build(BuildContext context) {
    final events = ContentRepository.instance.historicalEvents;
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: events.length,
      itemBuilder: (_, i) {
        final e = events[i];
        return Card(
          child: ListTile(
            onTap: () {
              context.read<AppState>().recordRecentlyViewed('Event: ${e.title}');
              Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailScreen(event: e)));
            },
            title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            subtitle: Text('${e.date} • ${e.location}', style: const TextStyle(fontSize: 12, color: BaytColors.antiqueGold)),
            trailing: StatusBadge(status: ContentStatus.fromString(e.status), compact: true),
          ),
        );
      },
    );
  }
}

class EventDetailScreen extends StatelessWidget {
  final HistoricalEventItem event;
  const EventDetailScreen({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final e = event;
    final repo = ContentRepository.instance;
    final saved = context.watch<AppState>().isBookmarked('event', e.id);

    Widget sec(String title, String body) => Card(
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

    return Scaffold(
      appBar: AppBar(
        title: Text(e.title, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? BaytColors.lightGold : null),
            onPressed: () => context.read<AppState>().toggleBookmark(
                  itemType: 'event',
                  itemRef: e.id,
                  title: e.title,
                  snippet: '${e.date} • ${e.location}',
                ),
          ),
          IconButton(
            icon: const Icon(Icons.hub_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KnowledgeGraphScreen(initialNodeId: e.id))),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(e.titleAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 28, color: BaytColors.antiqueGold)),
          Text('${e.date}  •  ${e.location}', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              StatusBadge(status: ContentStatus.fromString(e.status), compact: true),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text('Deep Research', style: TextStyle(fontSize: 12)),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BaytAiScreen(initialQuery: e.title))),
              ),
            ],
          ),
          const SizedBox(height: 8),
          sec('Historical Background', e.background),
          sec('Causes', e.causes),
          sec('Chronological Account', e.chronology),
          sec('Historical Consequences', e.consequences),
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
                      Text('Different Historical Accounts', style: TextStyle(fontWeight: FontWeight.w700)),
                      StatusBadge(status: ContentStatus.disputed, compact: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(e.differentAccounts, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                ],
              ),
            ),
          ),
          if (e.keyPeople.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Key Personalities', style: TextStyle(fontWeight: FontWeight.w700, color: BaytColors.antiqueGold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: e.keyPeople.map((pid) {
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
          if (e.quranRefs.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 6,
                  children: e.quranRefs.map((qr) {
                    final parts = qr.split(':');
                    final s = int.tryParse(parts[0]) ?? 1;
                    final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
                    return ActionChip(
                      label: Text('Quran $qr', style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: repo.pageForAyah(s, a)))),
                    );
                  }).toList(),
                ),
              ),
            ),
          sec('Primary Sources', e.primarySources.map((s) => '• $s').join('\n')),
          sec('Scholarly References', e.scholarlyRefs.map((s) => '• $s').join('\n')),
        ],
      ),
    );
  }
}
