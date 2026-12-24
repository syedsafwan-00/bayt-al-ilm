import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/ai_research_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'quran_reader_screen.dart';

class BaytAiScreen extends StatefulWidget {
  const BaytAiScreen({super.key});

  @override
  State<BaytAiScreen> createState() => _BaytAiScreenState();
}

class _BaytAiScreenState extends State<BaytAiScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final List<AiResearchResponse> _history = [];

  void _ask([String? preset]) {
    final q = (preset ?? _ctrl.text).trim();
    if (q.isEmpty) return;
    final res = AiResearchService.answer(q, translationId: context.read<AppState>().quranTrans1);
    setState(() {
      _history.insert(0, res);
      _ctrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BAYT AI — Research Assistant')),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: BaytColors.antiqueGold.withValues(alpha: 0.14),
            child: const Text(
              'Retrieval-First Safety Mode: Searches ONLY verified local records and cites every source. '
              'Refuses to fabricate verses, Hadith, citations, or personal fatwas.',
              style: TextStyle(fontSize: 11.5, height: 1.4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        onSubmitted: (_) => _ask(),
                        decoration: const InputDecoration(
                          hintText: 'Ask about a verse (2:255), Hadith, scholar, or root...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _ask,
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: const Text('Research'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['2:255', 'intention', 'mercy', 'Ibn Kathir', 'patience', 'ع-ل-م'].map((s) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 11.5)),
                          onPressed: () => _ask(s),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _history.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 42, color: BaytColors.antiqueGold),
                          SizedBox(height: 12),
                          Text('Ask a sourced research question', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          SizedBox(height: 6),
                          Text(
                            'Every answer displays the exact retrieved Quranic verse, Hadith, scholar biography, or comparative archive reference with verification status.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: BaytColors.neutralGrey),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _history.length,
                    itemBuilder: (ctx, i) {
                      final r = _history[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Query: "${r.query}"', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: BaytColors.antiqueGold)),
                              const SizedBox(height: 8),
                              Text(r.summary, style: const TextStyle(fontSize: 13.5, height: 1.5)),
                              if (r.citedSources.isNotEmpty) ...[
                                const Divider(height: 20),
                                const Text('Retrieved Cited Sources:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                                const SizedBox(height: 6),
                                ...r.citedSources.map((hit) => Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: BaytColors.borderLight),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(child: Text('${hit.domain} • ${hit.title}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                                              StatusBadge(status: hit.status, compact: true),
                                            ],
                                          ),
                                          if (hit.originalText.isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              hit.originalText,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              textDirection: TextDirection.rtl,
                                              style: const TextStyle(fontFamily: 'Amiri', fontSize: 17),
                                            ),
                                          ],
                                          if (hit.translation.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(hit.translation, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                          ],
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(child: Text('${hit.reference} • ${hit.sourceLabel}', style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey))),
                                              if (hit.surah != null)
                                                TextButton(
                                                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                                  onPressed: () => Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) => QuranReaderScreen(surahNumber: hit.surah!, initialAyah: hit.ayah ?? 1),
                                                    ),
                                                  ),
                                                  child: const Text('Open', style: TextStyle(fontSize: 11)),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    )),
                              ],
                              const SizedBox(height: 6),
                              Text(r.disclaimer, style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic)),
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
