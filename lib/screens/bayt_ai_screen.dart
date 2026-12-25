import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/deep_research_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_icon.dart';
import '../widgets/bayt_patterns.dart';
import 'classic_mushaf_screen.dart';
import 'quran_reader_screen.dart';

class BaytAiScreen extends StatefulWidget {
  final String? initialQuery;
  const BaytAiScreen({super.key, this.initialQuery});

  @override
  State<BaytAiScreen> createState() => _BaytAiScreenState();
}

class _BaytAiScreenState extends State<BaytAiScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final TextEditingController _followCtrl = TextEditingController();
  DeepResearchDepth _depth = DeepResearchDepth.deep;
  bool _running = false;
  ResearchStage _stage = ResearchStage.idle;
  String _stageMsg = '';
  int _liveSourcesCount = 0;
  String? _sessionId;
  final List<DeepResearchReport> _reports = [];
  String _backendUrl = '';

  @override
  void initState() {
    super.initState();
    DeepResearchService.getBackendUrl().then((u) {
      if (mounted) setState(() => _backendUrl = u);
    });
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      _ctrl.text = widget.initialQuery!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _startResearch(_ctrl.text));
    }
  }

  Future<void> _startResearch(String query, {bool isFollowUp = false}) async {
    final q = query.trim();
    if (q.isEmpty || _running) return;
    setState(() {
      _running = true;
      _stage = ResearchStage.understanding;
      _stageMsg = 'Starting live research...';
      _liveSourcesCount = isFollowUp && _reports.isNotEmpty ? _reports.first.bibliography.length : 0;
    });

    final prior = isFollowUp && _reports.isNotEmpty ? _reports.first.bibliography : const <ResearchSourceItem>[];
    final stream = DeepResearchService.runResearch(
      query: q,
      depth: _depth,
      sessionId: isFollowUp ? _sessionId : null,
      priorSources: prior,
      translationId: context.read<AppState>().quranTrans1,
    );

    await for (final ev in stream) {
      if (!mounted) return;
      setState(() {
        _stage = ev.stage;
        _stageMsg = ev.message;
        _liveSourcesCount = ev.sourcesFound;
        if (ev.report != null) {
          _sessionId = ev.report!.sessionId;
          _reports.insert(0, ev.report!);
          if (isFollowUp) {
            _followCtrl.clear();
          } else {
            _ctrl.clear();
          }
        }
      });
    }
    if (mounted) setState(() => _running = false);
  }

  Future<void> _openBackendConfig() async {
    final urlCtrl = TextEditingController(text: await DeepResearchService.getBackendUrl());
    final tokCtrl = TextEditingController(text: await DeepResearchService.getBackendToken());
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('BAYT AI Backend & Connectors', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text(
                'SECURITY POLICY: Never paste OpenAI, Gemini, Anthropic, Tavily, or Brave API keys into this app. '
                'Open connectors (Quran.com v4, Internet Archive, Open Library, Crossref, Wikidata, Wikipedia REST) run live with ZERO keys. '
                'Optionally connect your own BAYT AI FastAPI server below for grounded LLM synthesis & Tavily/Brave web search.',
                style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey, height: 1.45),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Server Backend URL (optional)',
                  hintText: 'https://bayt-ai.yourdomain.org',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tokCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Server Auth Token (optional)',
                  hintText: 'Matches BAYT_AI_SERVER_TOKEN on server',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () async {
                      await DeepResearchService.saveBackendConfig('', '');
                      if (mounted) setState(() => _backendUrl = '');
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Use Open APIs Only'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      await DeepResearchService.saveBackendConfig(urlCtrl.text, tokCtrl.text);
                      if (mounted) setState(() => _backendUrl = urlCtrl.text.trim());
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const allStages = [
      ResearchStage.understanding,
      ResearchStage.planning,
      ResearchStage.searching,
      ResearchStage.reading,
      ResearchStage.comparing,
      ResearchStage.verifying,
      ResearchStage.preparing,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('BAYT AI — Deep Research', style: TextStyle(fontSize: 16)),
            Text(
              _backendUrl.isEmpty ? 'Open APIs + Evidence-Only Mode' : 'Connected Backend Mode',
              style: const TextStyle(fontSize: 10.5, color: BaytColors.lightGold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Backend & Connector Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openBackendConfig,
          ),
        ],
      ),
      body: Column(
        children: [
          // Controls Header
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            color: isDark ? BaytColors.forestSurface : BaytColors.parchment,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        enabled: !_running,
                        onSubmitted: (v) => _startResearch(v),
                        decoration: const InputDecoration(
                          hintText: 'Khalid ibn al-Walid, Battle of Badr, 17 Ramadan 2 AH...',
                          isDense: true,
                          prefixIcon: Icon(Icons.travel_explore_rounded, size: 20),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _running ? null : () => _startResearch(_ctrl.text),
                      child: const Text('Research'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<DeepResearchDepth>(
                        segments: const [
                          ButtonSegment(value: DeepResearchDepth.quick, label: Text('Quick', style: TextStyle(fontSize: 11.5))),
                          ButtonSegment(value: DeepResearchDepth.detailed, label: Text('Detailed', style: TextStyle(fontSize: 11.5))),
                          ButtonSegment(value: DeepResearchDepth.deep, label: Text('Deep', style: TextStyle(fontSize: 11.5))),
                        ],
                        selected: {_depth},
                        onSelectionChanged: (s) => setState(() => _depth = s.first),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Live Authentic Research Stage Indicator (ONLY shown during/after real run!)
          if (_running || _stage == ResearchStage.complete)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: BaytColors.deepEmerald.withValues(alpha: 0.08),
                border: Border(bottom: BorderSide(color: BaytColors.antiqueGold.withValues(alpha: 0.35))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (_running)
                        const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      else
                        const Icon(Icons.verified_rounded, size: 15, color: BaytColors.verified),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_stageMsg, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: BaytColors.antiqueGold.withValues(alpha: 0.2)),
                        child: Text('$_liveSourcesCount sources', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: allStages.map((st) {
                        final done = _stage == ResearchStage.complete || st.index < _stage.index;
                        final active = st == _stage && _running;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Row(
                            children: [
                              Icon(
                                done ? Icons.check_circle_rounded : (active ? Icons.radio_button_checked_rounded : Icons.circle_outlined),
                                size: 12,
                                color: done ? BaytColors.verified : (active ? BaytColors.antiqueGold : BaytColors.neutralGrey),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                st.label.split(' ').first,
                                style: TextStyle(fontSize: 10, fontWeight: active || done ? FontWeight.w700 : FontWeight.w400),
                              ),
                              if (st != allStages.last) const Text(' →', style: TextStyle(fontSize: 10, color: BaytColors.neutralGrey)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

          // Body
          Expanded(
            child: _reports.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const SizedBox(height: 16),
                      const Icon(Icons.auto_awesome_rounded, size: 42, color: BaytColors.antiqueGold),
                      const SizedBox(height: 12),
                      const Text('Islamic Knowledge & Research Engine', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      const Text(
                        'Strict Islamic source priority: Qur\'an (Tanzil v1.1) → Authentic Hadith → Classical Tafsir (Ibn Kathir, al-Tabari, al-Qurtubi) → Classical Scholarship → Islamic History → Filtered Academic Research. '
                        'Wikipedia is excluded as authority; Biblical sources are excluded unless explicitly comparative.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: BaytColors.neutralGrey, height: 1.5),
                      ),
                      const SizedBox(height: 18),
                      const Text('Try Verified Islamic Research Queries:', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          'Who was Prophet Adam (AS)?',
                          'Who was Prophet Ibrahim (AS)?',
                          'Explain the Battle of Badr',
                          'Who was Khalid ibn al-Walid?',
                          'Explain Surah Al-Kahf with Tafsir',
                          'Difference between Sahih and Hasan Hadith',
                          "Hanafi vs Shafi'i Asr prayer",
                        ].map((q) => ActionChip(label: Text(q, style: const TextStyle(fontSize: 11.5)), onPressed: () => _startResearch(q))).toList(),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _reports.length,
                    itemBuilder: (_, idx) => _ReportCard(
                      report: _reports[idx],
                      onQuickQuery: (q) => _startResearch(q, isFollowUp: true),
                    ),
                  ),
          ),

          // Follow-up Bar inside Active Session
          if (_reports.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: isDark ? BaytColors.forestSurface : Colors.white,
                border: Border(top: BorderSide(color: BaytColors.antiqueGold.withValues(alpha: 0.35))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _followCtrl,
                      enabled: !_running,
                      onSubmitted: (v) => _startResearch(v, isFollowUp: true),
                      decoration: const InputDecoration(
                        hintText: 'Ask follow-up (reuses session sources)...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _running ? null : () => _startResearch(_followCtrl.text, isFollowUp: true),
                    child: const Text('Follow up'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final DeepResearchReport report;
  final ValueChanged<String> onQuickQuery;
  const _ReportCard({required this.report, required this.onQuickQuery});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final saved = state.isBookmarked('deep_research', report.sessionId);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(report.query, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                      Text(
                        '${report.depth} • ${report.bibliography.length} sources • ${report.independentGroups} groups • ${(report.durationMs / 1000).toStringAsFixed(1)}s',
                        style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Save Research',
                  icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? BaytColors.antiqueGold : null),
                  onPressed: () => state.toggleBookmark(
                    itemType: 'deep_research',
                    itemRef: report.sessionId,
                    title: 'Research: ${report.query}',
                    snippet: '${report.bibliography.length} sources (${report.corroborationLevel})',
                  ),
                ),
                IconButton(
                  tooltip: 'Export Markdown Report',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => Share.share(report.toMarkdown(), subject: 'BAYT AI Research: ${report.query}'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                StatusBadge(status: report.bibliography.isNotEmpty ? ContentStatus.verified : ContentStatus.unavailable, compact: true),
                Chip(visualDensity: VisualDensity.compact, label: Text('Type: ${report.queryType.toUpperCase()}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700))),
                Chip(visualDensity: VisualDensity.compact, label: Text(report.corroborationLevel, style: const TextStyle(fontSize: 10))),
                const Chip(visualDensity: VisualDensity.compact, label: Text('No Wikipedia / No Bible', style: TextStyle(fontSize: 10))),
              ],
            ),
            if (report.isAmbiguous) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: BaytColors.pending.withValues(alpha: 0.14)),
                child: Text(
                  'Ambiguous query — multiple entities matched: ${report.disambiguationOptions.take(4).join(" • ")}',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
            const Divider(height: 18),

            // Report Sections
            ...report.sections.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: BaytColors.antiqueGold)),
                      const SizedBox(height: 3),
                      SelectableText(e.value, style: const TextStyle(fontSize: 12.5, height: 1.5)),
                    ],
                  ),
                )),

            // Verified Quran quick jump chips
            if (report.verifiedQuranRefs.isNotEmpty) ...[
              const Text("Verified Qur'an Links (Tanzil v1.1)", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: report.verifiedQuranRefs.map((ref) {
                  final parts = ref.split(':');
                  final s = int.tryParse(parts[0]) ?? 1;
                  final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text("Qur'an $ref", style: const TextStyle(fontSize: 11)),
                    onPressed: () {
                      final pg = repo.pageForAyah(s, a);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => state.quranMode == 'mushaf' ? ClassicMushafScreen(initialPage: pg) : QuranReaderScreen(surahNumber: s, initialAyah: a)));
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
            ],

            // DEDICATED RESEARCH SOURCE TRANSPARENCY PANEL
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.45)),
                color: BaytColors.deepEmerald.withValues(alpha: 0.05),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BaytIcon(Icons.verified_rounded, size: 17, color: BaytColors.verified),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Sources & Transparency Panel (${report.bibliography.length})',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ordered by Islamic authority: Primary Qur\'an → Hadith → Classical Tafsir → Classical Scholarship → Islamic History → Academic Research.',
                    style: TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey),
                  ),
                  const SizedBox(height: 6),
                  if (report.bibliography.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(DeepResearchService.insufficientEvidenceMessage, style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                    )
                  else
                    ...report.bibliography.map((s) {
                      final badgeColor = _sourceLabelColor(s.sourceLabel);
                      return ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                        title: Text('[${s.index}] ${s.title}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  color: badgeColor.withValues(alpha: 0.16),
                                  border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                                ),
                                child: Text(s.sourceLabel, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: badgeColor)),
                              ),
                              Text('${s.sourceCategory} • ${s.author}', style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
                            ],
                          ),
                        ),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (s.reference.isNotEmpty)
                                  Text('Reference: ${s.reference}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                if (s.grading != null && s.grading!.isNotEmpty)
                                  Text('Authenticity Grading: ${s.grading}', style: const TextStyle(fontSize: 11, color: BaytColors.verified, fontWeight: FontWeight.w600)),
                                Text('Status: ${s.verificationStatus} • Licence: ${s.licenseNote}', style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
                                const SizedBox(height: 6),
                                if (s.excerpt.isNotEmpty)
                                  SelectableText(s.excerpt, style: const TextStyle(fontSize: 11.5, height: 1.45)),
                                if (s.url.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                                      icon: const BaytIcon(Icons.open_in_new_rounded, size: 15, color: BaytColors.antiqueGold),
                                      label: const Text('Open Original Source', style: TextStyle(fontSize: 11.5)),
                                      onPressed: () => launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }),
                ],
              ),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Connector Transparency Log', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
              children: report.connectorOutcomes.entries
                  .map((e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(e.key, style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                            Flexible(child: Text(e.value, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey))),
                          ],
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 6),
            Text(report.disclaimer, style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }
}

Color _sourceLabelColor(String label) {
  switch (label) {
    case IslamicSourceLabels.primary:
      return BaytColors.verified;
    case IslamicSourceLabels.hadith:
      return const Color(0xFF156E66);
    case IslamicSourceLabels.tafsir:
      return BaytColors.reviewed;
    case IslamicSourceLabels.historical:
      return BaytColors.antiqueGold;
    case IslamicSourceLabels.academic:
      return const Color(0xFF4C5E8C);
    case IslamicSourceLabels.disputed:
      return BaytColors.disputed;
    default:
      return BaytColors.neutralGrey;
  }
}
