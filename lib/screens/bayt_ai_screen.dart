import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../services/deep_research_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_icon.dart';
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
  final ScrollController _scroll = ScrollController();

  List<ConversationModel> _conversations = [];
  late ConversationModel _active;
  DeepResearchDepth _depth = DeepResearchDepth.detailed;
  String _preferredLang = 'auto';
  String _backendUrl = '';

  bool _running = false;
  ResearchStage _stage = ResearchStage.idle;
  String _stageMsg = '';
  int _liveSourcesCount = 0;
  String _streamingText = '';
  String _streamingMode = '';
  StreamSubscription<DeepResearchEvent>? _sub;
  String? _lastError;
  String? _lastPrompt;

  static const _langs = [
    ('auto', 'Auto'),
    ('en', 'English'),
    ('ar', 'العربية'),
    ('ur', 'اردو'),
    ('hi', 'हिन्दी'),
    ('ur_Latn', 'Roman UR'),
  ];

  @override
  void initState() {
    super.initState();
    _active = ConversationModel(id: 'chat_${DateTime.now().millisecondsSinceEpoch}', title: 'New Research');
    _initStateAsync();
  }

  Future<void> _initStateAsync() async {
    final url = await DeepResearchService.getBackendUrl();
    final saved = await DeepResearchService.loadConversations();
    if (!mounted) return;
    setState(() {
      _backendUrl = url;
      _conversations = saved;
      if (saved.isNotEmpty) {
        _active = saved.first;
      } else {
        _conversations = [_active];
      }
    });
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      _startNewConversation();
      _send(widget.initialQuery!.trim());
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _persist() async {
    _active.updatedAt = DateTime.now().toIso8601String();
    _conversations.removeWhere((c) => c.id == _active.id);
    _conversations.insert(0, _active);
    await DeepResearchService.saveConversations(_conversations);
  }

  void _startNewConversation() {
    _stopGeneration();
    setState(() {
      _active = ConversationModel(
        id: 'chat_${DateTime.now().millisecondsSinceEpoch}',
        title: 'New Research',
        preferredLang: _preferredLang,
      );
      _conversations.insert(0, _active);
      _lastError = null;
      _stage = ResearchStage.idle;
      _streamingText = '';
    });
  }

  void _stopGeneration() {
    _sub?.cancel();
    _sub = null;
    if (_running) {
      if (_streamingText.trim().isNotEmpty) {
        _active.messages.add(ChatMessageModel(
          role: 'assistant',
          text: '$_streamingText\n\n*(Generation stopped.)*',
          language: _preferredLang == 'auto' ? 'en' : _preferredLang,
          synthesisMode: _streamingMode,
        ));
        _persist();
      }
      setState(() {
        _running = false;
        _streamingText = '';
      });
    }
  }

  Future<void> _send(String raw, {bool regenerate = false}) async {
    final q = raw.trim();
    if (q.isEmpty || _running) return;
    _lastPrompt = q;
    _lastError = null;
    if (regenerate && _active.messages.isNotEmpty && _active.messages.last.role == 'assistant') {
      _active.messages.removeLast();
    } else if (!regenerate) {
      final detectedLang = DeepResearchService.detectLanguage(q, preferred: _preferredLang);
      if (_active.messages.isEmpty) {
        _active.title = q.length > 48 ? '${q.substring(0, 48)}...' : q;
      }
      _active.messages.add(ChatMessageModel(role: 'user', text: q, language: detectedLang));
      _ctrl.clear();
    }

    setState(() {
      _running = true;
      _stage = ResearchStage.understanding;
      _stageMsg = 'Analysing question...';
      _streamingText = '';
      _streamingMode = '';
      _liveSourcesCount = 0;
    });
    _scrollToBottom();

    final trId = context.read<AppState>().quranTrans1;
    final stream = DeepResearchService.runResearch(
      query: q,
      depth: _depth,
      sessionId: _active.id,
      activeEntityId: _active.activeEntityId,
      preferredLanguage: _preferredLang,
      translationId: trId,
    );

    _sub = stream.listen(
      (ev) {
        if (!mounted) return;
        setState(() {
          _stage = ev.stage;
          _stageMsg = ev.message;
          if (ev.sourcesFound > 0) _liveSourcesCount = ev.sourcesFound;
          if (ev.synthesisMode != null) _streamingMode = ev.synthesisMode!;
          if (ev.delta != null) {
            _streamingText += ev.delta!;
            _scrollToBottom();
          }
          if (ev.report != null) {
            final rep = ev.report!;
            if (rep.activeEntityId != null) _active.activeEntityId = rep.activeEntityId;
            if (rep.activeEntityName != null) _active.activeEntityName = rep.activeEntityName;
            _active.messages.add(ChatMessageModel(
              role: 'assistant',
              text: rep.answerMd.isNotEmpty ? rep.answerMd : _streamingText,
              language: rep.language,
              queryType: rep.queryType,
              synthesisMode: rep.synthesisMode,
              activeEntity: rep.activeEntityName,
              sources: rep.bibliography,
              verifiedQuranRefs: rep.verifiedQuranRefs,
              followups: rep.suggestedFollowups,
              disclaimer: rep.disclaimer,
            ));
            _streamingText = '';
            _running = false;
            _persist();
            _scrollToBottom();
          }
        });
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _running = false;
          _lastError = e.toString();
          _streamingText = '';
        });
      },
      onDone: () {
        if (!mounted) return;
        if (_running) setState(() => _running = false);
      },
    );
  }

  Future<void> _openConversationsSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Conversations', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    FilledButton.tonalIcon(
                      icon: const BaytIcon(Icons.add_rounded, size: 17),
                      label: const Text('New Chat'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _startNewConversation();
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _conversations.isEmpty
                    ? const Center(child: Text('No saved conversations yet.'))
                    : ListView.builder(
                        controller: scrollCtrl,
                        itemCount: _conversations.length,
                        itemBuilder: (_, i) {
                          final c = _conversations[i];
                          final isSel = c.id == _active.id;
                          return ListTile(
                            selected: isSel,
                            leading: BaytIcon(Icons.chat_bubble_outline_rounded, size: 19, color: isSel ? BaytColors.antiqueGold : null),
                            title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                            subtitle: Text('${c.messages.length} msgs${c.activeEntityName != null ? " • ${c.activeEntityName}" : ""}', style: const TextStyle(fontSize: 11)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Rename',
                                  icon: const BaytIcon(Icons.edit_outlined, size: 18),
                                  onPressed: () async {
                                    final rc = TextEditingController(text: c.title);
                                    final newTitle = await showDialog<String>(
                                      context: ctx,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Rename Conversation'),
                                        content: TextField(controller: rc, autofocus: true, decoration: const InputDecoration(isDense: true)),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                                          FilledButton(onPressed: () => Navigator.pop(dCtx, rc.text.trim()), child: const Text('Save')),
                                        ],
                                      ),
                                    );
                                    if (newTitle != null && newTitle.isNotEmpty) {
                                      setState(() => c.title = newTitle);
                                      setSheet(() {});
                                      await DeepResearchService.saveConversations(_conversations);
                                    }
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Delete',
                                  icon: const BaytIcon(Icons.delete_outline_rounded, size: 18, color: BaytColors.disputed),
                                  onPressed: () async {
                                    setState(() {
                                      _conversations.removeWhere((x) => x.id == c.id);
                                      if (_active.id == c.id) {
                                        _active = _conversations.isNotEmpty
                                            ? _conversations.first
                                            : ConversationModel(id: 'chat_${DateTime.now().millisecondsSinceEpoch}', title: 'New Research');
                                      }
                                    });
                                    setSheet(() {});
                                    await DeepResearchService.saveConversations(_conversations);
                                  },
                                ),
                              ],
                            ),
                            onTap: () {
                              setState(() => _active = c);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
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
              const Text('BAYT AI Free-Tier Backend Setup', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text(
                'SECURITY POLICY: NEVER embed LLM API keys in this Android app.\n'
                '• Recommended free provider: Google Gemini API (gemini-3.5-flash-lite, 1M context, free tier via Google AI Studio).\n'
                '• Fast fallback: Groq API (GROQ_API_KEY, free tier 10 RPM / 100 RPD).\n'
                '• Also supports Cerebras, Cloudflare Workers AI, and Ollama (paid OpenAI API excluded).\n'
                'Set GEMINI_API_KEY inside backend/bayt_ai/.env on your server and enter your server URL below.',
                style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey, height: 1.45),
              ),
              const SizedBox(height: 12),
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'Server Backend URL (optional)', hintText: 'https://bayt-ai.yourdomain.org', isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: tokCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Server Auth Token (optional)', isDense: true)),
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
                    child: const Text('On-Device Mode'),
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
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('BAYT AI — Islamic Research', style: TextStyle(fontSize: 15.5)),
            Text(
              _backendUrl.isEmpty ? 'On-Device RAG • Free-Tier Ready' : 'Connected Free-Tier LLM Server',
              style: const TextStyle(fontSize: 10.5, color: BaytColors.lightGold),
            ),
          ],
        ),
        actions: [
          IconButton(tooltip: 'New Chat', icon: const BaytIcon(Icons.add_comment_outlined, color: BaytColors.warmIvory), onPressed: _startNewConversation),
          IconButton(tooltip: 'Conversation History', icon: const BaytIcon(Icons.history_rounded, color: BaytColors.warmIvory), onPressed: _openConversationsSheet),
          IconButton(tooltip: 'Backend & Free-Tier Setup', icon: const BaytIcon(Icons.tune_rounded, color: BaytColors.warmIvory), onPressed: _openBackendConfig),
        ],
      ),
      body: Column(
        children: [
          // Compact Depth + Language Bar
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            color: isDark ? BaytColors.forestSurface : BaytColors.parchment,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  SegmentedButton<DeepResearchDepth>(
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: DeepResearchDepth.quick, label: Text('Quick', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: DeepResearchDepth.detailed, label: Text('Detailed', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: DeepResearchDepth.deep, label: Text('Deep', style: TextStyle(fontSize: 11))),
                    ],
                    selected: {_depth},
                    onSelectionChanged: (s) => setState(() => _depth = s.first),
                  ),
                  const SizedBox(width: 10),
                  ..._langs.map((l) => Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(l.$2, style: const TextStyle(fontSize: 10.5)),
                          selected: _preferredLang == l.$1,
                          onSelected: (_) => setState(() => _preferredLang = l.$1),
                        ),
                      )),
                ],
              ),
            ),
          ),

          // Active Context Pill
          if (_active.activeEntityName != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              color: BaytColors.antiqueGold.withValues(alpha: 0.14),
              child: Row(
                children: [
                  const BaytIcon(Icons.hub_outlined, size: 14, color: BaytColors.antiqueGold),
                  const SizedBox(width: 6),
                  Expanded(child: Text('Conversation context: ${_active.activeEntityName}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),

          // Chat Messages Area
          Expanded(
            child: _active.messages.isEmpty && !_running
                ? ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      const SizedBox(height: 16),
                      const BaytIcon(Icons.auto_awesome_rounded, size: 42, color: BaytColors.antiqueGold),
                      const SizedBox(height: 10),
                      const Text('Conversational Islamic Research Assistant', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      const Text(
                        'Ask follow-up questions across English, العربية, اردو, हिन्दी, and Roman Urdu. '
                        'Grounded strictly in Qur\'an, Authentic Hadith, Classical Tafsir, Biographies & History — '
                        'no Wikipedia as authority, no Biblical mixing.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: BaytColors.neutralGrey, height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          'Tell me the complete story of Prophet Adam (AS).',
                          'Explain the Battle of Badr.',
                          'Who was Imam Abu Hanifa?',
                          'Differences between the four Sunni schools',
                          'Explain Surah Al-Kahf with Tafsir',
                          'امام ابو حنیفہ کون تھے؟',
                          "Hanafi vs Shafi'i Asr prayer",
                        ].map((q) => ActionChip(label: Text(q, style: const TextStyle(fontSize: 11.5)), onPressed: () => _send(q))).toList(),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: _active.messages.length + (_running ? 1 : 0),
                    itemBuilder: (_, idx) {
                      if (idx < _active.messages.length) {
                        final msg = _active.messages[idx];
                        final isLast = idx == _active.messages.length - 1;
                        return _ChatBubble(
                          msg: msg,
                          onFollowup: (q) => _send(q),
                          onRegenerate: (isLast && msg.role == 'assistant' && _lastPrompt != null) ? () => _send(_lastPrompt!, regenerate: true) : null,
                        );
                      }
                      // Live Streaming Bubble
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text('${_stage.label}: $_stageMsg', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                                  if (_liveSourcesCount > 0)
                                    Text('$_liveSourcesCount srcs', style: const TextStyle(fontSize: 10.5, color: BaytColors.antiqueGold, fontWeight: FontWeight.w700)),
                                ],
                              ),
                              if (_streamingText.isNotEmpty) ...[
                                const Divider(height: 14),
                                SelectableText(_streamingText, style: const TextStyle(fontSize: 13, height: 1.5)),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          if (_lastError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: BaytColors.disputed.withValues(alpha: 0.14),
              child: Row(
                children: [
                  Expanded(child: Text('Error: $_lastError', style: const TextStyle(fontSize: 11.5), maxLines: 2, overflow: TextOverflow.ellipsis)),
                  if (_lastPrompt != null)
                    TextButton(onPressed: () => _send(_lastPrompt!), child: const Text('Retry')),
                ],
              ),
            ),

          // Chat Composer with Stop Generation
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            decoration: BoxDecoration(
              color: isDark ? BaytColors.forestSurface : Colors.white,
              border: Border(top: BorderSide(color: BaytColors.antiqueGold.withValues(alpha: 0.35))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      enabled: !_running,
                      onSubmitted: (v) => _send(v),
                      decoration: const InputDecoration(
                        hintText: 'Ask anything in EN, العربية, اردو, हिन्दी, Roman Urdu...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_running)
                    FilledButton.tonalIcon(
                      icon: const BaytIcon(Icons.stop_rounded, size: 18, color: BaytColors.disputed),
                      label: const Text('Stop'),
                      onPressed: _stopGeneration,
                    )
                  else
                    FilledButton.icon(
                      icon: const BaytIcon(Icons.send_rounded, size: 17, color: BaytColors.warmIvory),
                      label: const Text('Ask'),
                      onPressed: () => _send(_ctrl.text),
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

class _ChatBubble extends StatelessWidget {
  final ChatMessageModel msg;
  final ValueChanged<String> onFollowup;
  final VoidCallback? onRegenerate;
  const _ChatBubble({required this.msg, required this.onFollowup, this.onRegenerate});

  @override
  Widget build(BuildContext context) {
    final isUser = msg.role == 'user';
    final isRtl = msg.language == 'ar' || msg.language == 'ur';
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: BaytColors.deepEmerald,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.4)),
          ),
          child: Directionality(
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: SelectableText(
              msg.text,
              style: TextStyle(
                color: BaytColors.warmIvory,
                fontSize: 13.5,
                fontFamily: BaytTheme.fontForLang(msg.language),
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 14, right: 10),
      color: isDark ? BaytColors.forestCard : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (msg.queryType != null)
                  Chip(visualDensity: VisualDensity.compact, label: Text(msg.queryType!.toUpperCase(), style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700))),
                Chip(visualDensity: VisualDensity.compact, label: Text(msg.language.toUpperCase(), style: const TextStyle(fontSize: 9.5))),
                const Chip(visualDensity: VisualDensity.compact, label: Text('No Wikipedia / No Bible', style: TextStyle(fontSize: 9.5))),
              ],
            ),
            const SizedBox(height: 6),
            Directionality(
              textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
              child: SelectableText(
                msg.text,
                style: TextStyle(fontSize: 13, height: 1.55, fontFamily: BaytTheme.fontForLang(msg.language)),
              ),
            ),
            const SizedBox(height: 8),
            // Actions Row
            Row(
              children: [
                IconButton(
                  tooltip: 'Copy Answer',
                  icon: const BaytIcon(Icons.copy_rounded, size: 17),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: msg.text));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Answer copied.')));
                  },
                ),
                IconButton(
                  tooltip: 'Share Answer',
                  icon: const BaytIcon(Icons.share_outlined, size: 17),
                  onPressed: () => Share.share(msg.text),
                ),
                if (onRegenerate != null)
                  IconButton(
                    tooltip: 'Regenerate',
                    icon: const BaytIcon(Icons.refresh_rounded, size: 18),
                    onPressed: onRegenerate,
                  ),
                const Spacer(),
                if (msg.synthesisMode != null)
                  Flexible(
                    child: Text(msg.synthesisMode!, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, color: BaytColors.neutralGrey)),
                  ),
              ],
            ),

            // Verified Quran links
            if (msg.verifiedQuranRefs.isNotEmpty) ...[
              Wrap(
                spacing: 5,
                runSpacing: 4,
                children: msg.verifiedQuranRefs.take(8).map((ref) {
                  final parts = ref.split(':');
                  final s = int.tryParse(parts[0]) ?? 1;
                  final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text("Qur'an $ref", style: const TextStyle(fontSize: 10.5)),
                    onPressed: () {
                      final pg = repo.pageForAyah(s, a);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => state.quranMode == 'mushaf' ? ClassicMushafScreen(initialPage: pg) : QuranReaderScreen(surahNumber: s, initialAyah: a)));
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 6),
            ],

            // Expandable Source Transparency Panel
            if (msg.sources.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Sources & Transparency Panel (${msg.sources.length})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                children: msg.sources.map((s) {
                  final c = _labelColor(s.sourceLabel);
                  return ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                    childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                    title: Text('[${s.index}] ${s.title}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    subtitle: Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: c.withValues(alpha: 0.16), border: Border.all(color: c.withValues(alpha: 0.5))),
                          child: Text(s.sourceLabel, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: c)),
                        ),
                        Text('${s.sourceCategory} • ${s.author}', style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey)),
                      ],
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (s.reference.isNotEmpty) Text('Reference: ${s.reference}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                            if (s.grading != null && s.grading!.isNotEmpty) Text('Grading: ${s.grading}', style: const TextStyle(fontSize: 10.5, color: BaytColors.verified)),
                            const SizedBox(height: 4),
                            if (s.excerpt.isNotEmpty) SelectableText(s.excerpt, style: const TextStyle(fontSize: 11, height: 1.4)),
                            if (s.url.isNotEmpty)
                              TextButton.icon(
                                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                                icon: const BaytIcon(Icons.open_in_new_rounded, size: 14, color: BaytColors.antiqueGold),
                                label: const Text('Open Source', style: TextStyle(fontSize: 11)),
                                onPressed: () => launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),

            // Suggested Follow-up Chips
            if (msg.followups.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                children: msg.followups.map((f) => ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(f, style: const TextStyle(fontSize: 10.5)),
                      onPressed: () => onFollowup(f),
                    )).toList(),
              ),
            ],
            if (msg.disclaimer.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(msg.disclaimer, style: const TextStyle(fontSize: 9.5, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic)),
            ],
          ],
        ),
      ),
    );
  }
}

Color _labelColor(String label) {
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
