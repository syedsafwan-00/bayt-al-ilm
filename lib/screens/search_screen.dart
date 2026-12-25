import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/search_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'book_library_screen.dart';
import 'events_screen.dart';
import 'hadith_detail_screen.dart';
import 'history_explorer_screen.dart';
import 'personalities_screen.dart';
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
    final repo = ContentRepository.instance;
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
                    hintText: 'Roman Urdu, Arabic, English, Khalid, Yarmouk, 18:1...',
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
                    children: [
                      null,
                      'Personalities',
                      'Events',
                      'History',
                      'Books',
                      'Topics',
                      'Quran',
                      'Hadith',
                      'Scholar',
                      'Comparative',
                      'Arabic Root',
                    ].map((d) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(d ?? 'All', style: const TextStyle(fontSize: 11.5)),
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
                        'Search across Personalities, 17 History Eras, 13 Landmark Events, 16 Classical Books, 8 Research Dossiers, 6,236 Quranic Ayahs, Hadith, Scholars, Comparative Scriptures & Arabic Roots.\n\nSupports Arabic (diacritic-insensitive), English, Urdu, Hindi, and Roman Urdu (e.g. "khalid bin waleed", "ashra mubashra", "surah kahf", "namaz", "ghazwa badr").',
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
                                context.read<AppState>().recordRecentlyViewed('${h.domain}: ${h.title}');
                                if (h.domain == 'Personalities' && h.scholarId != null) {
                                  final p = repo.personalities.where((x) => x.id == h.scholarId).firstOrNull;
                                  if (p != null) {
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: p)));
                                  }
                                } else if (h.domain == 'Events') {
                                  final id = h.reference.replaceFirst('event:', '');
                                  final e = repo.historicalEvents.where((x) => x.id == id).firstOrNull;
                                  if (e != null) {
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailScreen(event: e)));
                                  }
                                } else if (h.domain == 'History') {
                                  final id = h.reference.replaceFirst('period:', '');
                                  final p = repo.historyPeriods.where((x) => x.id == id).firstOrNull;
                                  if (p != null) {
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryPeriodDetailScreen(period: p)));
                                  }
                                } else if (h.domain == 'Books') {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const BookLibraryScreen()));
                                } else if (h.topicId != null) {
                                  final t = repo.researchTopics.where((x) => x.id == h.topicId).firstOrNull;
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => TopicResearchScreen(initialTopic: t, initialQuery: h.title)));
                                } else if (h.surah != null) {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => QuranReaderScreen(surahNumber: h.surah!, initialAyah: h.ayah ?? 1)));
                                } else if (h.collectionId != null) {
                                  final col = repo.hadithCollections.where((c) => c.id == h.collectionId).firstOrNull;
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
                                    const SizedBox(height: 4),
                                    Text(h.originalText, maxLines: 2, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 18)),
                                  ],
                                  if (h.translation.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(h.translation, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                  ],
                                  const SizedBox(height: 3),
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
