import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/provenance.dart';
import '../models/research_models.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/topic_research_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'classic_mushaf_screen.dart';
import 'quran_reader_screen.dart';

/// BAYT AL-ILM — EXPLORE A TOPIC
/// Source-grounded Islamic Topic Research Engine with 3 reading depths,
/// 14 structured scholarly sections, live linked Quran verses, Hadith gradings,
/// explicit disputed report separation, and zero fabrication.
class TopicResearchScreen extends StatefulWidget {
  final String? initialQuery;
  final ResearchTopic? initialTopic;

  const TopicResearchScreen({super.key, this.initialQuery, this.initialTopic});

  @override
  State<TopicResearchScreen> createState() => _TopicResearchScreenState();
}

class _TopicResearchScreenState extends State<TopicResearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  ResearchTopic? _activeTopic;
  ResearchDepth _depth = ResearchDepth.detailed;

  @override
  void initState() {
    super.initState();
    if (widget.initialTopic != null) {
      _activeTopic = widget.initialTopic;
      _ctrl.text = widget.initialTopic!.title;
    } else if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      _ctrl.text = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _explore(_ctrl.text));
    }
  }

  void _explore(String query) {
    if (query.trim().isEmpty) return;
    final topic = TopicResearchService.explore(query, translationId: context.read<AppState>().quranTrans1);
    setState(() {
      _activeTopic = topic;
      _ctrl.text = topic.isDynamicGrounded ? query.trim() : topic.title;
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore a Topic'),
        actions: [
          if (_activeTopic != null)
            IconButton(
              tooltip: 'Back to Topics',
              icon: const Icon(Icons.grid_view_rounded),
              onPressed: () => setState(() => _activeTopic = null),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            color: isDark ? BaytColors.forestSurface : BaytColors.parchment,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onSubmitted: _explore,
                    decoration: InputDecoration(
                      hintText: 'Battle of Badr, غزوة أحد, Hudaybiyyah, Quran compilation...',
                      prefixIcon: const Icon(Icons.travel_explore_rounded),
                      isDense: true,
                      suffixIcon: _ctrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () => setState(() {
                                _ctrl.clear();
                                _activeTopic = null;
                              }),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _explore(_ctrl.text),
                  child: const Text('Explore'),
                ),
              ],
            ),
          ),

          Expanded(
            child: _activeTopic == null
                ? _TopicCatalogView(
                    topics: repo.researchTopics,
                    onSelect: (t) => setState(() {
                      _activeTopic = t;
                      _ctrl.text = t.title;
                    }),
                    onQuickSearch: _explore,
                  )
                : _ResearchArticleView(
                    topic: _activeTopic!,
                    depth: _depth,
                    onDepthChanged: (d) => setState(() => _depth = d),
                    onSelectRelated: (id) {
                      final rel = repo.researchTopics.where((t) => t.id == id).firstOrNull;
                      if (rel != null) {
                        setState(() {
                          _activeTopic = rel;
                          _ctrl.text = rel.title;
                        });
                      }
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _TopicCatalogView extends StatelessWidget {
  final List<ResearchTopic> topics;
  final ValueChanged<ResearchTopic> onSelect;
  final ValueChanged<String> onQuickSearch;

  const _TopicCatalogView({required this.topics, required this.onSelect, required this.onQuickSearch});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: BaytColors.deepEmerald,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BAYT AL-ILM — EXPLORE A TOPIC',
                  style: TextStyle(color: BaytColors.lightGold, fontWeight: FontWeight.w700, letterSpacing: 1.0, fontSize: 13),
                ),
                SizedBox(height: 6),
                Text(
                  'Source-grounded Islamic historical, theological, and scholarly research engine. '
                  'Separates established facts from disputed reports, links verbatim Quranic verses & authentic Hadith, '
                  'and supports English, Arabic, Urdu, Hindi, and transliterations.',
                  style: TextStyle(color: BaytColors.warmIvory, fontSize: 12.5, height: 1.45),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text('Curated Verified Research Dossiers', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ...topics.map((t) => Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                onTap: () => onSelect(t),
                title: Row(
                  children: [
                    Expanded(child: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                    Text(t.titleAr, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Amiri', fontSize: 16, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 3),
                    Text('${t.category} • ${t.dateSummary}', style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                    const SizedBox(height: 4),
                    Text(t.quickOverview, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        StatusBadge(status: ContentStatus.fromString(t.verificationStatus), compact: true),
                        Chip(visualDensity: VisualDensity.compact, label: Text('${t.quranRefs.length} Quran refs', style: const TextStyle(fontSize: 10))),
                        Chip(visualDensity: VisualDensity.compact, label: Text('${t.disputedPoints.length} disputed noted', style: const TextStyle(fontSize: 10))),
                      ],
                    ),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 12),
        const Text('Try Multilingual Grounded Search', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['غزوة بدر', 'جنگ احد', 'Hudaybiyah', 'patience', 'mercy', 'Ibn Kathir'].map((q) {
            return ActionChip(label: Text(q, style: const TextStyle(fontSize: 12)), onPressed: () => onQuickSearch(q));
          }).toList(),
        ),
      ],
    );
  }
}

class _ResearchArticleView extends StatelessWidget {
  final ResearchTopic topic;
  final ResearchDepth depth;
  final ValueChanged<ResearchDepth> onDepthChanged;
  final ValueChanged<String> onSelectRelated;

  const _ResearchArticleView({
    required this.topic,
    required this.depth,
    required this.onDepthChanged,
    required this.onSelectRelated,
  });

  void _openNoteDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Note • ${topic.title}'),
        content: TextField(controller: ctrl, maxLines: 4, decoration: const InputDecoration(hintText: 'Save research reflection or citation note...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              await context.read<AppState>().saveNote(
                    itemType: 'research',
                    itemRef: topic.id,
                    title: topic.title,
                    content: ctrl.text.trim(),
                  );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Research note saved privately.')));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final saved = state.isBookmarked('research', topic.id);
    final isDetailed = depth == ResearchDepth.detailed || depth == ResearchDepth.deep;
    final isDeep = depth == ResearchDepth.deep;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Article Header
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(topic.titleAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 25, color: BaytColors.antiqueGold)),
                Text(topic.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${topic.category} • ${topic.dateSummary}', style: const TextStyle(fontSize: 12, color: BaytColors.neutralGrey)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(status: ContentStatus.fromString(topic.verificationStatus)),
                    if (topic.isDynamicGrounded)
                      const Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('Dynamic Retrieval (not curated dossier)', style: TextStyle(fontSize: 10.5)),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 17),
                      label: Text(saved ? 'Saved' : 'Bookmark'),
                      onPressed: () => state.toggleBookmark(
                        itemType: 'research',
                        itemRef: topic.id,
                        title: topic.title,
                        snippet: topic.quickOverview,
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.note_add_outlined, size: 17),
                      label: const Text('Note'),
                      onPressed: () => _openNoteDialog(context),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Share Article Summary',
                      icon: const Icon(Icons.share_outlined),
                      onPressed: () {
                        final refs = topic.references.map((r) => '- ${r.title} (${r.author}) [${r.status}]').join('\n');
                        Share.share('${topic.title} (${topic.titleAr})\n\n${topic.quickOverview}\n\nReferences:\n$refs\n\nVia BAYT AL-ILM (بيت العلم)');
                      },
                    ),
                    IconButton(
                      tooltip: 'Copy References',
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () {
                        final refs = topic.references.map((r) => '- ${r.title} (${r.author})').join('\n');
                        Clipboard.setData(ClipboardData(text: '${topic.title}\n$refs'));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied citations.')));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Reading Depth Selector (3 levels)
        const SizedBox(height: 6),
        SegmentedButton<ResearchDepth>(
          segments: ResearchDepth.values
              .map((d) => ButtonSegment(value: d, label: Text(d.label.split(' ').first, style: const TextStyle(fontSize: 12))))
              .toList(),
          selected: {depth},
          onSelectionChanged: (s) => onDepthChanged(s.first),
        ),
        const SizedBox(height: 10),

        // 1. Overview & Introduction (all levels)
        _SectionCard(title: '1. Overview & Introduction', body: depth == ResearchDepth.quick ? topic.quickOverview : '${topic.quickOverview}\n\n${topic.overview}'),

        // 2. Historical Background
        if (isDetailed) _SectionCard(title: '2. Historical Background', body: topic.historicalBackground),

        // 3. Relevant Historical Timeline
        if (isDetailed && topic.timeline.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('3. Relevant Historical Timeline', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  ...topic.timeline.map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 112,
                              child: Text(e.date, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BaytColors.antiqueGold)),
                            ),
                            Expanded(child: Text(e.event, style: const TextStyle(fontSize: 13, height: 1.4))),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),

        // 4. Key Figures
        if (isDetailed && topic.keyFigures.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('4. Important People & Biographies', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  ...topic.keyFigures.map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: RichText(
                          text: TextSpan(
                            style: DefaultTextStyle.of(context).style.copyWith(fontSize: 13, height: 1.4),
                            children: [
                              TextSpan(text: '${f.name}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                              TextSpan(text: f.role),
                            ],
                          ),
                        ),
                      )),
                ],
              ),
            ),
          ),

        // 5. Causes & Circumstances
        if (isDetailed) _SectionCard(title: '5. Causes & Circumstances', body: topic.causesAndCircumstances),

        // 6. Chronological Account
        if (isDeep) _SectionCard(title: '6. Chronological Account', body: topic.chronologicalEvents),

        // 7. Live Verified Quranic Verses (loaded directly from verbatim Tanzil Uthmani v1.1!)
        if (topic.quranRefs.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('7. Relevant Quranic Verses', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      StatusBadge(status: ContentStatus.verified, compact: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('Verbatim Tanzil Project Uthmani v1.1 — tap to open in Mushaf or Study Mode.', style: TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
                  const SizedBox(height: 8),
                  ...topic.quranRefs.map((qr) {
                    final ayah = repo.ayahByKey(qr.ref);
                    final tr = repo.getLoadedTranslation(state.quranTrans1);
                    final parts = qr.ref.split(':');
                    final sNum = int.tryParse(parts[0]) ?? 1;
                    final aNum = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
                    final pg = repo.pageForAyah(sNum, aNum);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Quran ${qr.ref} (${repo.surahByNumber(sNum).englishName}) • p.$pg', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: BaytColors.antiqueGold)),
                          if (ayah != null) ...[
                            const SizedBox(height: 6),
                            Text(ayah.textUthmani, textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: const TextStyle(fontFamily: 'Amiri', fontSize: 20, height: 1.8)),
                          ],
                          if (tr?.verses[qr.ref] != null) ...[
                            const SizedBox(height: 4),
                            Text(tr!.verses[qr.ref]!, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                          ],
                          const SizedBox(height: 4),
                          Text('Context: ${qr.context}', style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic)),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: pg))),
                                child: const Text('Mushaf', style: TextStyle(fontSize: 11.5)),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QuranReaderScreen(surahNumber: sNum, initialAyah: aNum))),
                                child: const Text('Study Mode', style: TextStyle(fontSize: 11.5)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

        // 8. Relevant Authentic Hadith
        if (topic.hadithRefs.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('8. Relevant Hadith & Reliability', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  ...topic.hadithRefs.map((h) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: BaytColors.deepEmerald.withValues(alpha: 0.06),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${h.collection} — ${h.reference}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            Text('Grading: ${h.grading}', style: const TextStyle(fontSize: 11, color: BaytColors.verified, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(h.note, style: const TextStyle(fontSize: 12.5, height: 1.4)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),

        // 9. Tafsir Explanations
        if (isDetailed && topic.tafsirRefs.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('9. Recognised Tafsir Explanations', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 6),
                  ...topic.tafsirRefs.map((tf) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• ${tf.work} (${tf.target}): ${tf.note}', style: const TextStyle(fontSize: 13, height: 1.4)),
                      )),
                ],
              ),
            ),
          ),

        // 10. Scholarly Perspectives
        if (isDetailed) _SectionCard(title: '10. Scholarly Interpretations & Perspectives', body: topic.scholarlyPerspectives),

        // 11. Disputed Reports & Scholarly Differences (Deep or Detailed)
        if (isDetailed && topic.disputedPoints.isNotEmpty)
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
                      Text('11. Disputed Reports & Nuances', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      StatusBadge(status: ContentStatus.disputed, compact: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...topic.disputedPoints.map((d) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.issue, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            Text(d.detail, style: const TextStyle(fontSize: 12.5, height: 1.4)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),

        // 12. Consequences & Significance
        if (isDeep) _SectionCard(title: '12. Historical Consequences & Significance', body: topic.consequences),

        // 13. Lessons & Conclusions
        if (isDetailed) _SectionCard(title: '13. Lessons & Conclusions', body: topic.lessons),

        // 14. Complete References & Further Reading
        if (topic.references.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('14. Complete References & Further Reading', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  ...topic.references.map((r) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                                  Text('${r.author} • ${r.detail}', style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                                ],
                              ),
                            ),
                            StatusBadge(status: ContentStatus.fromString(r.status), compact: true),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),

        // Related Topics
        if (topic.relatedTopics.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('Related Topics', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: topic.relatedTopics.map((rid) {
              final rel = repo.researchTopics.where((t) => t.id == rid).firstOrNull;
              if (rel == null) return const SizedBox.shrink();
              return ActionChip(label: Text(rel.title, style: const TextStyle(fontSize: 12)), onPressed: () => onSelectRelated(rid));
            }).toList(),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String body;
  const _SectionCard({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13.5, height: 1.55)),
          ],
        ),
      ),
    );
  }
}
