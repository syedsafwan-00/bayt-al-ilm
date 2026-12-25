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
import 'events_screen.dart';
import 'knowledge_graph_screen.dart';

class PersonalitiesScreen extends StatefulWidget {
  final String? initialId;
  const PersonalitiesScreen({super.key, this.initialId});

  @override
  State<PersonalitiesScreen> createState() => _PersonalitiesScreenState();
}

class _PersonalitiesScreenState extends State<PersonalitiesScreen> {
  String _query = '';
  String _category = 'All';

  @override
  void initState() {
    super.initState();
    if (widget.initialId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final found = ContentRepository.instance.personalities.where((p) => p.id == widget.initialId).firstOrNull;
        if (found != null && mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: found)));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ContentRepository.instance.personalities;
    final filtered = all.where((p) {
      if (_category != 'All' && !p.category.toLowerCase().contains(_category.toLowerCase())) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.fullName.toLowerCase().contains(q) ||
          p.nameAr.contains(_query.trim()) ||
          p.titles.any((t) => t.toLowerCase().contains(q));
    }).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Islamic Personalities'),
        actions: [
          IconButton(
            tooltip: 'Interactive Knowledge Graph',
            icon: const Icon(Icons.hub_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KnowledgeGraphScreen(initialNodeId: 'salahuddin'))),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search Prophets, Sahabah, Ashara Mubashara, Scholars, Scientists...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Prophets', 'Sahabah', 'Sahabiyat', 'Ahl al-Bayt', 'Caliphs', 'Commanders', 'Sultans', 'Scientists', 'Historians'].map((c) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(c, style: const TextStyle(fontSize: 11.5)),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final p = filtered[i];
                final tier = SourceTier.fromString(p.sourceTier);
                return Card(
                  child: ListTile(
                    onTap: () {
                      context.read<AppState>().recordRecentlyViewed('Personality: ${p.name}');
                      Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: p)));
                    },
                    title: Row(
                      children: [
                        Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                        Text(p.nameAr, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Amiri', fontSize: 16, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p.category} • ${p.birthDeath}', style: const TextStyle(fontSize: 11.5)),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StatusBadge(status: ContentStatus.fromString(p.status), compact: true),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: tier.color.withValues(alpha: 0.12)),
                              child: Text(tier.label, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: tier.color)),
                            ),
                          ],
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PersonalityDetailScreen extends StatelessWidget {
  final PersonalityProfile profile;
  const PersonalityDetailScreen({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final repo = ContentRepository.instance;
    final tier = SourceTier.fromString(p.sourceTier);
    final saved = context.watch<AppState>().isBookmarked('personality', p.id);

    Widget section(String title, String body) => body.trim().isEmpty
        ? const SizedBox.shrink()
        : Card(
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
        title: Text(p.name, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Bookmark',
            icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? BaytColors.lightGold : null),
            onPressed: () => context.read<AppState>().toggleBookmark(
                  itemType: 'personality',
                  itemRef: p.id,
                  title: p.name,
                  snippet: '${p.category} • ${p.birthDeath}',
                ),
          ),
          IconButton(
            tooltip: 'Open in Knowledge Graph',
            icon: const Icon(Icons.hub_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KnowledgeGraphScreen(initialNodeId: p.id))),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(p.nameAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 28, color: BaytColors.antiqueGold)),
          Text(p.fullName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          Text('${p.birthDeath}  •  ${p.birthplace}', style: const TextStyle(fontSize: 12.5, color: BaytColors.neutralGrey)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusBadge(status: ContentStatus.fromString(p.status), compact: true),
              Chip(visualDensity: VisualDensity.compact, label: Text(tier.label, style: const TextStyle(fontSize: 10.5))),
              ...p.titles.map((t) => Chip(visualDensity: VisualDensity.compact, label: Text(t, style: const TextStyle(fontSize: 10.5)))),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.hub_rounded, size: 17),
                label: const Text('Explore Connections'),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KnowledgeGraphScreen(initialNodeId: p.id))),
              ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                label: const Text('Deep Research'),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BaytAiScreen(initialQuery: p.name))),
              ),
            ],
          ),
          const SizedBox(height: 8),
          section('Family Background', p.family),
          section('Education & Teachers', p.teachers.join(' • ')),
          section('Students & Key Relationships', p.students.join(' • ')),
          section('Major Achievements', p.achievements.map((a) => '• $a').join('\n')),
          section('Contributions to Islam', p.contributions),
          section('Books & Writings', p.books.join('\n• ')),
          section('Scholarly Influence', p.influence),
          section('Historical Significance', p.significance),
          section('Controversies & Disputed Reports', p.controversies),
          if (p.events.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Connected Historical Events', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: BaytColors.antiqueGold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: p.events.map((eid) {
                        final ev = repo.historicalEvents.where((e) => e.id == eid).firstOrNull;
                        if (ev == null) return const SizedBox.shrink();
                        return ActionChip(
                          label: Text(ev.title, style: const TextStyle(fontSize: 11.5)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailScreen(event: ev))),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          if (p.quranRefs.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Linked Quranic Verses (Tanzil v1.1)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: BaytColors.antiqueGold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: p.quranRefs.map((qr) {
                        final parts = qr.split(':');
                        final s = int.tryParse(parts[0]) ?? 1;
                        final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
                        return ActionChip(
                          label: Text('Quran $qr', style: const TextStyle(fontSize: 11.5)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: repo.pageForAyah(s, a)))),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          section('References & Source Citations', p.references.map((r) => '• $r').join('\n')),
        ],
      ),
    );
  }
}
