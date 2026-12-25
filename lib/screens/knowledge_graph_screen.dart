import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../services/content_repository.dart';
import '../services/knowledge_graph_service.dart';
import '../theme/bayt_theme.dart';
import 'classic_mushaf_screen.dart';
import 'events_screen.dart';
import 'history_explorer_screen.dart';
import 'personalities_screen.dart';

/// Interactive visual Knowledge Graph connecting Personalities, Periods,
/// Historical Events, Books, Places, and verbatim Quranic references.
class KnowledgeGraphScreen extends StatefulWidget {
  final String initialNodeId;
  const KnowledgeGraphScreen({super.key, this.initialNodeId = 'salahuddin'});

  @override
  State<KnowledgeGraphScreen> createState() => _KnowledgeGraphScreenState();
}

class _KnowledgeGraphScreenState extends State<KnowledgeGraphScreen> {
  late GraphNode _current;

  @override
  void initState() {
    super.initState();
    _current = KnowledgeGraphService.findNode(widget.initialNodeId) ??
        KnowledgeGraphService.allSearchableNodes().first;
  }

  void _openDetail(GraphNode node) {
    final repo = ContentRepository.instance;
    if (node.type == 'personality') {
      final p = repo.personalities.where((x) => x.id == node.id).firstOrNull;
      if (p != null) Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: p)));
    } else if (node.type == 'event') {
      final e = repo.historicalEvents.where((x) => x.id == node.id).firstOrNull;
      if (e != null) Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailScreen(event: e)));
    } else if (node.type == 'period') {
      final h = repo.historyPeriods.where((x) => x.id == node.id).firstOrNull;
      if (h != null) Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryPeriodDetailScreen(period: h)));
    } else if (node.type == 'quran') {
      final ref = node.id.replaceFirst('quran_', '');
      final parts = ref.split(':');
      final s = int.tryParse(parts[0]) ?? 1;
      final a = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
      Navigator.push(context, MaterialPageRoute(builder: (_) => ClassicMushafScreen(initialPage: repo.pageForAyah(s, a))));
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'personality':
        return BaytColors.deepEmerald;
      case 'event':
        return const Color(0xFF9E4738);
      case 'period':
        return const Color(0xFF2A5F7E);
      case 'book':
        return const Color(0xFF5B4D8A);
      case 'quran':
        return BaytColors.verified;
      default:
        return BaytColors.antiqueGold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final edges = KnowledgeGraphService.edgesFor(_current);
    final allNodes = KnowledgeGraphService.allSearchableNodes();

    return Scaffold(
      appBar: AppBar(title: const Text('Interactive Knowledge Graph')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Quick Node Switcher
          DropdownButtonFormField<String>(
            initialValue: allNodes.any((n) => n.id == _current.id) ? _current.id : allNodes.first.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Focus Node', isDense: true),
            items: allNodes
                .map((n) => DropdownMenuItem(value: n.id, child: Text('[${n.type}] ${n.label}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))))
                .toList(),
            onChanged: (id) {
              if (id == null) return;
              final next = KnowledgeGraphService.findNode(id);
              if (next != null) setState(() => _current = next);
            },
          ),
          const SizedBox(height: 12),

          // Visual Radial Graph Canvas
          Card(
            child: SizedBox(
              height: 270,
              child: CustomPaint(
                painter: _RadialGraphPainter(
                  center: _current,
                  edges: edges.take(8).toList(),
                  colorFor: _typeColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_current.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text(_current.subtitle, style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                  ],
                ),
              ),
              if (_current.type != 'place')
                FilledButton.tonal(
                  onPressed: () => _openDetail(_current),
                  child: const Text('Open Page'),
                ),
            ],
          ),
          const Divider(height: 22),
          Text('Sourced Connections (${edges.length})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          const SizedBox(height: 6),
          ...edges.map((ed) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 15,
                    backgroundColor: _typeColor(ed.target.type).withValues(alpha: 0.16),
                    child: Text(ed.target.type.substring(0, 1).toUpperCase(), style: TextStyle(fontWeight: FontWeight.w700, color: _typeColor(ed.target.type), fontSize: 12)),
                  ),
                  title: Text(ed.target.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  subtitle: Text('${ed.relation} • Basis: ${ed.sourceBasis}', style: const TextStyle(fontSize: 11)),
                  trailing: IconButton(
                    tooltip: 'Open detail',
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    onPressed: () => _openDetail(ed.target),
                  ),
                  onTap: () {
                    if (KnowledgeGraphService.findNode(ed.target.id) != null) {
                      setState(() => _current = ed.target);
                    } else {
                      _openDetail(ed.target);
                    }
                  },
                ),
              )),
        ],
      ),
    );
  }
}

class _RadialGraphPainter extends CustomPainter {
  final GraphNode center;
  final List<GraphEdge> edges;
  final Color Function(String) colorFor;

  _RadialGraphPainter({required this.center, required this.edges, required this.colorFor});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.36;
    final linePaint = Paint()
      ..color = BaytColors.antiqueGold.withValues(alpha: 0.5)
      ..strokeWidth = 1.4;

    for (int i = 0; i < edges.length; i++) {
      final angle = (2 * math.pi * i / edges.length) - math.pi / 2;
      final pt = Offset(c.dx + r * math.cos(angle), c.dy + r * math.sin(angle));
      canvas.drawLine(c, pt, linePaint);

      final nPaint = Paint()..color = colorFor(edges[i].target.type);
      canvas.drawCircle(pt, 18, nPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: edges[i].target.label.length > 14 ? '${edges[i].target.label.substring(0, 13)}…' : edges[i].target.label,
          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: BaytColors.antiqueGold),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 96);
      tp.paint(canvas, Offset(pt.dx - tp.width / 2, pt.dy + 20));
    }

    canvas.drawCircle(c, 30, Paint()..color = BaytColors.deepEmerald);
    canvas.drawCircle(c, 30, Paint()..color = BaytColors.antiqueGold..style = PaintingStyle.stroke..strokeWidth = 2);
    final ctp = TextPainter(
      text: TextSpan(
        text: center.label.length > 12 ? '${center.label.substring(0, 11)}…' : center.label,
        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: BaytColors.warmIvory),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 56);
    ctp.paint(canvas, Offset(c.dx - ctp.width / 2, c.dy - ctp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _RadialGraphPainter old) => old.center.id != center.id || old.edges.length != edges.length;
}
