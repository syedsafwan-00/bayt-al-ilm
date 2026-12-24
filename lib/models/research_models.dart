enum ResearchDepth {
  quick('Quick Overview'),
  detailed('Detailed Explanation'),
  deep('Deep Research');

  final String label;
  const ResearchDepth(this.label);
}

class TimelineEvent {
  final String date;
  final String event;
  const TimelineEvent({required this.date, required this.event});
  factory TimelineEvent.fromJson(Map<String, dynamic> j) => TimelineEvent(
        date: j['date'] as String? ?? '',
        event: j['event'] as String? ?? '',
      );
}

class KeyFigure {
  final String name;
  final String role;
  const KeyFigure({required this.name, required this.role});
  factory KeyFigure.fromJson(Map<String, dynamic> j) => KeyFigure(
        name: j['name'] as String? ?? '',
        role: j['role'] as String? ?? '',
      );
}

class TopicQuranRef {
  final String ref; // e.g. "8:41"
  final String context;
  const TopicQuranRef({required this.ref, required this.context});
  factory TopicQuranRef.fromJson(Map<String, dynamic> j) => TopicQuranRef(
        ref: j['ref'] as String? ?? '',
        context: j['context'] as String? ?? '',
      );
}

class TopicHadithRef {
  final String collection;
  final String reference;
  final String grading;
  final String note;
  const TopicHadithRef({
    required this.collection,
    required this.reference,
    required this.grading,
    required this.note,
  });
  factory TopicHadithRef.fromJson(Map<String, dynamic> j) => TopicHadithRef(
        collection: j['collection'] as String? ?? '',
        reference: j['reference'] as String? ?? '',
        grading: j['grading'] as String? ?? 'Unspecified',
        note: j['note'] as String? ?? '',
      );
}

class TopicTafsirRef {
  final String work;
  final String target;
  final String note;
  const TopicTafsirRef({required this.work, required this.target, required this.note});
  factory TopicTafsirRef.fromJson(Map<String, dynamic> j) => TopicTafsirRef(
        work: j['work'] as String? ?? '',
        target: j['target'] as String? ?? '',
        note: j['note'] as String? ?? '',
      );
}

class DisputedPoint {
  final String issue;
  final String detail;
  const DisputedPoint({required this.issue, required this.detail});
  factory DisputedPoint.fromJson(Map<String, dynamic> j) => DisputedPoint(
        issue: j['issue'] as String? ?? '',
        detail: j['detail'] as String? ?? '',
      );
}

class ReferenceSource {
  final String title;
  final String author;
  final String detail;
  final String status;
  const ReferenceSource({
    required this.title,
    required this.author,
    required this.detail,
    required this.status,
  });
  factory ReferenceSource.fromJson(Map<String, dynamic> j) => ReferenceSource(
        title: j['title'] as String? ?? '',
        author: j['author'] as String? ?? '',
        detail: j['detail'] as String? ?? '',
        status: j['status'] as String? ?? 'reviewed',
      );
}

class ResearchTopic {
  final String id;
  final String title;
  final String titleAr;
  final List<String> aliases;
  final String category;
  final String verificationStatus;
  final String dateSummary;
  final String quickOverview;
  final String overview;
  final String historicalBackground;
  final List<TimelineEvent> timeline;
  final List<KeyFigure> keyFigures;
  final String causesAndCircumstances;
  final String chronologicalEvents;
  final List<TopicQuranRef> quranRefs;
  final List<TopicHadithRef> hadithRefs;
  final List<TopicTafsirRef> tafsirRefs;
  final String scholarlyPerspectives;
  final List<DisputedPoint> disputedPoints;
  final String consequences;
  final String lessons;
  final List<ReferenceSource> references;
  final List<String> relatedTopics;
  final bool isDynamicGrounded;

  const ResearchTopic({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.aliases,
    required this.category,
    required this.verificationStatus,
    required this.dateSummary,
    required this.quickOverview,
    required this.overview,
    required this.historicalBackground,
    required this.timeline,
    required this.keyFigures,
    required this.causesAndCircumstances,
    required this.chronologicalEvents,
    required this.quranRefs,
    required this.hadithRefs,
    required this.tafsirRefs,
    required this.scholarlyPerspectives,
    required this.disputedPoints,
    required this.consequences,
    required this.lessons,
    required this.references,
    required this.relatedTopics,
    this.isDynamicGrounded = false,
  });

  factory ResearchTopic.fromJson(Map<String, dynamic> j) => ResearchTopic(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        titleAr: j['titleAr'] as String? ?? '',
        aliases: ((j['aliases'] as List?) ?? []).map((e) => e.toString()).toList(),
        category: j['category'] as String? ?? '',
        verificationStatus: j['verificationStatus'] as String? ?? 'reviewed',
        dateSummary: j['dateSummary'] as String? ?? '',
        quickOverview: j['quickOverview'] as String? ?? '',
        overview: j['overview'] as String? ?? '',
        historicalBackground: j['historicalBackground'] as String? ?? '',
        timeline: ((j['timeline'] as List?) ?? []).whereType<Map<String, dynamic>>().map(TimelineEvent.fromJson).toList(),
        keyFigures: ((j['keyFigures'] as List?) ?? []).whereType<Map<String, dynamic>>().map(KeyFigure.fromJson).toList(),
        causesAndCircumstances: j['causesAndCircumstances'] as String? ?? '',
        chronologicalEvents: j['chronologicalEvents'] as String? ?? '',
        quranRefs: ((j['quranRefs'] as List?) ?? []).whereType<Map<String, dynamic>>().map(TopicQuranRef.fromJson).toList(),
        hadithRefs: ((j['hadithRefs'] as List?) ?? []).whereType<Map<String, dynamic>>().map(TopicHadithRef.fromJson).toList(),
        tafsirRefs: ((j['tafsirRefs'] as List?) ?? []).whereType<Map<String, dynamic>>().map(TopicTafsirRef.fromJson).toList(),
        scholarlyPerspectives: j['scholarlyPerspectives'] as String? ?? '',
        disputedPoints: ((j['disputedPoints'] as List?) ?? []).whereType<Map<String, dynamic>>().map(DisputedPoint.fromJson).toList(),
        consequences: j['consequences'] as String? ?? '',
        lessons: j['lessons'] as String? ?? '',
        references: ((j['references'] as List?) ?? []).whereType<Map<String, dynamic>>().map(ReferenceSource.fromJson).toList(),
        relatedTopics: ((j['relatedTopics'] as List?) ?? []).map((e) => e.toString()).toList(),
      );
}
