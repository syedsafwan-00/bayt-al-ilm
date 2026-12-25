class PersonalityProfile {
  final String id;
  final String name;
  final String nameAr;
  final String fullName;
  final List<String> titles;
  final String category;
  final String birthDeath;
  final String family;
  final String birthplace;
  final List<String> teachers;
  final List<String> students;
  final List<String> achievements;
  final String contributions;
  final List<String> events;
  final List<String> books;
  final String influence;
  final String significance;
  final String controversies;
  final List<String> references;
  final List<String> places;
  final List<String> relatedIds;
  final List<String> quranRefs;
  final String status;
  final String sourceTier;

  const PersonalityProfile({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.fullName,
    required this.titles,
    required this.category,
    required this.birthDeath,
    required this.family,
    required this.birthplace,
    required this.teachers,
    required this.students,
    required this.achievements,
    required this.contributions,
    required this.events,
    required this.books,
    required this.influence,
    required this.significance,
    required this.controversies,
    required this.references,
    required this.places,
    required this.relatedIds,
    required this.quranRefs,
    required this.status,
    required this.sourceTier,
  });

  factory PersonalityProfile.fromJson(Map<String, dynamic> j) => PersonalityProfile(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        nameAr: j['nameAr'] as String? ?? '',
        fullName: j['fullName'] as String? ?? '',
        titles: ((j['titles'] as List?) ?? []).map((e) => e.toString()).toList(),
        category: j['category'] as String? ?? '',
        birthDeath: j['birthDeath'] as String? ?? '',
        family: j['family'] as String? ?? '',
        birthplace: j['birthplace'] as String? ?? '',
        teachers: ((j['teachers'] as List?) ?? []).map((e) => e.toString()).toList(),
        students: ((j['students'] as List?) ?? []).map((e) => e.toString()).toList(),
        achievements: ((j['achievements'] as List?) ?? []).map((e) => e.toString()).toList(),
        contributions: j['contributions'] as String? ?? '',
        events: ((j['events'] as List?) ?? []).map((e) => e.toString()).toList(),
        books: ((j['books'] as List?) ?? []).map((e) => e.toString()).toList(),
        influence: j['influence'] as String? ?? '',
        significance: j['significance'] as String? ?? '',
        controversies: j['controversies'] as String? ?? '',
        references: ((j['references'] as List?) ?? []).map((e) => e.toString()).toList(),
        places: ((j['places'] as List?) ?? []).map((e) => e.toString()).toList(),
        relatedIds: ((j['relatedIds'] as List?) ?? []).map((e) => e.toString()).toList(),
        quranRefs: ((j['quranRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
        status: j['status'] as String? ?? 'reviewed',
        sourceTier: j['sourceTier'] as String? ?? 'classical',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'nameAr': nameAr,
        'fullName': fullName,
        'titles': titles,
        'category': category,
        'birthDeath': birthDeath,
        'family': family,
        'birthplace': birthplace,
        'teachers': teachers,
        'students': students,
        'achievements': achievements,
        'contributions': contributions,
        'events': events,
        'books': books,
        'influence': influence,
        'significance': significance,
        'controversies': controversies,
        'references': references,
        'places': places,
        'relatedIds': relatedIds,
        'quranRefs': quranRefs,
        'status': status,
        'sourceTier': sourceTier,
      };
}

class HistoryPeriod {
  final String id;
  final String title;
  final String titleAr;
  final String span;
  final String region;
  final String intro;
  final String background;
  final List<String> keyPeople;
  final List<String> keyEvents;
  final String causesConsequences;
  final String significance;
  final String disputed;
  final List<String> references;
  final String status;

  const HistoryPeriod({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.span,
    required this.region,
    required this.intro,
    required this.background,
    required this.keyPeople,
    required this.keyEvents,
    required this.causesConsequences,
    required this.significance,
    required this.disputed,
    required this.references,
    required this.status,
  });

  factory HistoryPeriod.fromJson(Map<String, dynamic> j) => HistoryPeriod(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        titleAr: j['titleAr'] as String? ?? '',
        span: j['span'] as String? ?? '',
        region: j['region'] as String? ?? '',
        intro: j['intro'] as String? ?? '',
        background: j['background'] as String? ?? '',
        keyPeople: ((j['keyPeople'] as List?) ?? []).map((e) => e.toString()).toList(),
        keyEvents: ((j['keyEvents'] as List?) ?? []).map((e) => e.toString()).toList(),
        causesConsequences: j['causesConsequences'] as String? ?? '',
        significance: j['significance'] as String? ?? '',
        disputed: j['disputed'] as String? ?? '',
        references: ((j['references'] as List?) ?? []).map((e) => e.toString()).toList(),
        status: j['status'] as String? ?? 'reviewed',
      );
}

class HistoricalEventItem {
  final String id;
  final String title;
  final String titleAr;
  final String date;
  final String location;
  final String background;
  final List<String> keyPeople;
  final String causes;
  final String chronology;
  final String consequences;
  final String differentAccounts;
  final List<String> primarySources;
  final List<String> scholarlyRefs;
  final List<String> relatedEvents;
  final List<String> quranRefs;
  final String status;

  const HistoricalEventItem({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.date,
    required this.location,
    required this.background,
    required this.keyPeople,
    required this.causes,
    required this.chronology,
    required this.consequences,
    required this.differentAccounts,
    required this.primarySources,
    required this.scholarlyRefs,
    required this.relatedEvents,
    required this.quranRefs,
    required this.status,
  });

  factory HistoricalEventItem.fromJson(Map<String, dynamic> j) => HistoricalEventItem(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        titleAr: j['titleAr'] as String? ?? '',
        date: j['date'] as String? ?? '',
        location: j['location'] as String? ?? '',
        background: j['background'] as String? ?? '',
        keyPeople: ((j['keyPeople'] as List?) ?? []).map((e) => e.toString()).toList(),
        causes: j['causes'] as String? ?? '',
        chronology: j['chronology'] as String? ?? '',
        consequences: j['consequences'] as String? ?? '',
        differentAccounts: j['differentAccounts'] as String? ?? '',
        primarySources: ((j['primarySources'] as List?) ?? []).map((e) => e.toString()).toList(),
        scholarlyRefs: ((j['scholarlyRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
        relatedEvents: ((j['relatedEvents'] as List?) ?? []).map((e) => e.toString()).toList(),
        quranRefs: ((j['quranRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
        status: j['status'] as String? ?? 'reviewed',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'titleAr': titleAr,
        'date': date,
        'location': location,
        'background': background,
        'keyPeople': keyPeople,
        'causes': causes,
        'chronology': chronology,
        'consequences': consequences,
        'differentAccounts': differentAccounts,
        'primarySources': primarySources,
        'scholarlyRefs': scholarlyRefs,
        'relatedEvents': relatedEvents,
        'quranRefs': quranRefs,
        'status': status,
      };
}

class BookRecord {
  final String id;
  final String title;
  final String author;
  final String authorId;
  final String subject;
  final String language;
  final String background;
  final String editions;
  final List<String> chapters;
  final String sourceUrl;
  final String license;

  const BookRecord({
    required this.id,
    required this.title,
    required this.author,
    required this.authorId,
    required this.subject,
    required this.language,
    required this.background,
    required this.editions,
    required this.chapters,
    required this.sourceUrl,
    required this.license,
  });

  factory BookRecord.fromJson(Map<String, dynamic> j) => BookRecord(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        author: j['author'] as String? ?? '',
        authorId: j['authorId'] as String? ?? '',
        subject: j['subject'] as String? ?? '',
        language: j['language'] as String? ?? '',
        background: j['background'] as String? ?? '',
        editions: j['editions'] as String? ?? '',
        chapters: ((j['chapters'] as List?) ?? []).map((e) => e.toString()).toList(),
        sourceUrl: j['sourceUrl'] as String? ?? '',
        license: j['license'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'authorId': authorId,
        'subject': subject,
        'language': language,
        'background': background,
        'editions': editions,
        'chapters': chapters,
        'sourceUrl': sourceUrl,
        'license': license,
      };
}

class AsbabNuzulEntry {
  final int surah;
  final String context;
  final String source;
  final String status;

  const AsbabNuzulEntry({
    required this.surah,
    required this.context,
    required this.source,
    required this.status,
  });

  factory AsbabNuzulEntry.fromJson(Map<String, dynamic> j) => AsbabNuzulEntry(
        surah: j['surah'] as int? ?? 1,
        context: j['context'] as String? ?? '',
        source: j['source'] as String? ?? '',
        status: j['status'] as String? ?? 'reviewed',
      );
}
