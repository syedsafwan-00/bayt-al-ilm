import 'content_repository.dart';

class GraphNode {
  final String id;
  final String label;
  final String type; // personality, period, event, book, place, quran
  final String subtitle;

  const GraphNode({
    required this.id,
    required this.label,
    required this.type,
    required this.subtitle,
  });
}

class GraphEdge {
  final GraphNode target;
  final String relation;
  final String sourceBasis;

  const GraphEdge({
    required this.target,
    required this.relation,
    required this.sourceBasis,
  });
}

/// Interactive sourced Knowledge Graph connecting Personalities, Periods,
/// Historical Events, Books, Places, and verbatim Quranic verses.
class KnowledgeGraphService {
  static List<GraphNode> allSearchableNodes() {
    final repo = ContentRepository.instance;
    final out = <GraphNode>[
      ...repo.personalities.map((p) => GraphNode(id: p.id, label: p.name, type: 'personality', subtitle: '${p.category} • ${p.birthDeath}')),
      ...repo.historyPeriods.map((h) => GraphNode(id: h.id, label: h.title, type: 'period', subtitle: '${h.span} • ${h.region}')),
      ...repo.historicalEvents.map((e) => GraphNode(id: e.id, label: e.title, type: 'event', subtitle: '${e.date} • ${e.location}')),
      ...repo.booksCatalog.map((b) => GraphNode(id: b.id, label: b.title, type: 'book', subtitle: '${b.subject} • ${b.author}')),
    ];
    return out;
  }

  static GraphNode? findNode(String id) {
    for (final n in allSearchableNodes()) {
      if (n.id == id) return n;
    }
    return null;
  }

  static List<GraphEdge> edgesFor(GraphNode root) {
    final repo = ContentRepository.instance;
    final edges = <GraphEdge>[];
    final seen = <String>{root.id};

    void addEdge(String id, String relation, String source) {
      if (seen.contains(id)) return;
      final target = findNode(id);
      if (target != null) {
        seen.add(id);
        edges.add(GraphEdge(target: target, relation: relation, sourceBasis: source));
      }
    }

    if (root.type == 'personality') {
      final p = repo.personalities.where((x) => x.id == root.id).firstOrNull;
      if (p != null) {
        for (final rid in p.relatedIds) {
          addEdge(rid, 'Associated figure / era', p.references.isNotEmpty ? p.references.first : 'Classical biography');
        }
        for (final eid in p.events) {
          addEdge(eid, 'Participated in event', p.references.isNotEmpty ? p.references.first : 'Historical chronicle');
        }
        for (final place in p.places) {
          edges.add(GraphEdge(
            target: GraphNode(id: 'place_$place', label: place, type: 'place', subtitle: 'Historical location'),
            relation: 'Key location',
            sourceBasis: p.references.isNotEmpty ? p.references.first : 'Biographical geography',
          ));
        }
        for (final b in repo.booksCatalog.where((x) => x.authorId == p.id)) {
          addEdge(b.id, 'Authored / compiled', b.license);
        }
        for (final qr in p.quranRefs) {
          edges.add(GraphEdge(
            target: GraphNode(id: 'quran_$qr', label: 'Quran $qr', type: 'quran', subtitle: 'Verbatim Tanzil Uthmani v1.1'),
            relation: 'Scriptural reference',
            sourceBasis: 'Tanzil Project v1.1',
          ));
        }
      }
    } else if (root.type == 'event') {
      final e = repo.historicalEvents.where((x) => x.id == root.id).firstOrNull;
      if (e != null) {
        for (final pid in e.keyPeople) {
          addEdge(pid, 'Key personality', e.primarySources.isNotEmpty ? e.primarySources.first : 'Historical account');
        }
        for (final reid in e.relatedEvents) {
          addEdge(reid, 'Connected event', e.scholarlyRefs.isNotEmpty ? e.scholarlyRefs.first : 'Chronology');
        }
        edges.add(GraphEdge(
          target: GraphNode(id: 'place_${e.location}', label: e.location, type: 'place', subtitle: e.date),
          relation: 'Location',
          sourceBasis: e.primarySources.isNotEmpty ? e.primarySources.first : 'Historical geography',
        ));
        for (final qr in e.quranRefs) {
          edges.add(GraphEdge(
            target: GraphNode(id: 'quran_$qr', label: 'Quran $qr', type: 'quran', subtitle: 'Verbatim Tanzil Uthmani v1.1'),
            relation: 'Quranic context',
            sourceBasis: 'Tanzil Project v1.1',
          ));
        }
      }
    } else if (root.type == 'period') {
      final h = repo.historyPeriods.where((x) => x.id == root.id).firstOrNull;
      if (h != null) {
        for (final pid in h.keyPeople) {
          addEdge(pid, 'Notable personality', h.references.isNotEmpty ? h.references.first : 'Historical period');
        }
        for (final eid in h.keyEvents) {
          addEdge(eid, 'Landmark event', h.references.isNotEmpty ? h.references.first : 'Historical chronicle');
        }
        edges.add(GraphEdge(
          target: GraphNode(id: 'place_${h.region}', label: h.region, type: 'place', subtitle: h.span),
          relation: 'Geographical sphere',
          sourceBasis: 'Historical atlas',
        ));
      }
    } else if (root.type == 'book') {
      final b = repo.booksCatalog.where((x) => x.id == root.id).firstOrNull;
      if (b != null && b.authorId.isNotEmpty) {
        addEdge(b.authorId, 'Author / compiler', b.sourceUrl);
      }
    }

    return edges;
  }
}
