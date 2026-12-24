import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/search_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'hadith_detail_screen.dart';
import 'quran_reader_screen.dart';
import 'scholars_screen.dart';
import 'topic_research_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String? _domain;
  List<SearchHit> _hits = [];

  void _run() {
    final tr = context.read<AppState>().quranTrans1;
    setState(() {
      _hits = SearchService.searchAll(_ctrl.text, domainFilter: _domain, translationId: tr);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Universal Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Column(
              children: [
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  onChanged: (_) => _run(),
                  onSubmitted: (_) => _run(),
                  decoration: InputDecoration(
                    hintText: 'Battle of Badr, Arabic, verse ref (2:255), Hadith, scholar...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _ctrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _ctrl.clear();
                              _run();
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [null, 'Topics', 'Quran', 'Hadith', 'Scholar', 'Comparative', 'Arabic Root'].map((d) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(d ?? 'All Domains', style: const TextStyle(fontSize: 12)),
                          selected: _domain == d,
                          onSelected: (_) {
                            setState(() => _domain = d);
                            _run();
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _ctrl.text.trim().isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Search across 6,236 Quranic ayahs, 12 translations, 460+ offline Hadith, 8 research dossiers (e.g. "Battle of Badr", "غزوة بدر"), 16 scholars, comparative scriptures, and Arabic roots.\n\nSupports diacritic-insensitive Arabic search and direct refs like "2:255".',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: BaytColors.neutralGrey, height: 1.5),
                      ),
                    ),
                  )
                : _hits.isEmpty
                    ? const Center(child: Text('No verified matches found.'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _hits.length,
                        itemBuilder: (ctx, i) {
                          final h = _hits[i];
                          return Card(
                            child: ListTile(
                              onTap: () {
                                if (h.topicId != null) {
                                  final t = ContentRepository.instance.researchTopics
                                      .where((x) => x.id == h.topicId)
                                      .firstOrNull;
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TopicResearchScreen(initialTopic: t, initialQuery: h.title),
                                    ),
                                  );
                                } else if (h.surah != null) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => QuranReaderScreen(surahNumber: h.surah!, initialAyah: h.ayah ?? 1),
                                    ),
                                  );
                                } else if (h.collectionId != null) {
                                  final col = ContentRepository.instance.hadithCollections
                                      .where((c) => c.id == h.collectionId)
                                      .firstOrNull;
                                  if (col != null) {
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => HadithDetailScreen(collection: col)));
                                  }
                                } else if (h.scholarId != null) {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ScholarsScreen()));
                                }
                              },
                              title: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text('${h.domain} • ${h.title}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                                  StatusBadge(status: h.status, compact: true),
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (h.originalText.isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      h.originalText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.rtl,
                                      style: const TextStyle(fontFamily: 'Amiri', fontSize: 18),
                                    ),
                                  ],
                                  if (h.translation.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(h.translation, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                                  ],
                                  const SizedBox(height: 4),
                                  Text('${h.reference} • ${h.sourceLabel}', style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey)),
                                ],
                              ),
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
