class ScholarWork {
  final String title;
  final String discipline;
  final String attribution;
  final String status;
  final String archive;

  ScholarWork({
    required this.title,
    required this.discipline,
    required this.attribution,
    required this.status,
    required this.archive,
  });

  factory ScholarWork.fromJson(Map<String, dynamic> j) => ScholarWork(
        title: j['title'] as String? ?? '',
        discipline: j['discipline'] as String? ?? '',
        attribution: j['attribution'] as String? ?? '',
        status: j['status'] as String? ?? 'reviewed',
        archive: j['archive'] as String? ?? '',
      );
}

class Scholar {
  final String id;
  final String nameEn;
  final String nameAr;
  final String birthHijri;
  final String deathHijri;
  final String birthCe;
  final String deathCe;
  final String region;
  final String period;
  final String school;
  final List<String> disciplines;
  final String bio;
  final List<String> teachers;
  final List<String> students;
  final List<ScholarWork> works;
  final String verificationStatus;

  Scholar({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.birthHijri,
    required this.deathHijri,
    required this.birthCe,
    required this.deathCe,
    required this.region,
    required this.period,
    required this.school,
    required this.disciplines,
    required this.bio,
    required this.teachers,
    required this.students,
    required this.works,
    required this.verificationStatus,
  });

  factory Scholar.fromJson(Map<String, dynamic> j) => Scholar(
        id: j['id'] as String? ?? '',
        nameEn: j['nameEn'] as String? ?? '',
        nameAr: j['nameAr'] as String? ?? '',
        birthHijri: j['birthHijri'] as String? ?? '',
        deathHijri: j['deathHijri'] as String? ?? '',
        birthCe: j['birthCe'] as String? ?? '',
        deathCe: j['deathCe'] as String? ?? '',
        region: j['region'] as String? ?? '',
        period: j['period'] as String? ?? '',
        school: j['school'] as String? ?? '',
        disciplines: ((j['disciplines'] as List?) ?? []).map((e) => e.toString()).toList(),
        bio: j['bio'] as String? ?? '',
        teachers: ((j['teachers'] as List?) ?? []).map((e) => e.toString()).toList(),
        students: ((j['students'] as List?) ?? []).map((e) => e.toString()).toList(),
        works: ((j['works'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ScholarWork.fromJson)
            .toList(),
        verificationStatus: j['verificationStatus'] as String? ?? 'reviewed',
      );
}

class SchoolPosition {
  final String school;
  final String summary;
  final String evidence;

  SchoolPosition({required this.school, required this.summary, required this.evidence});

  factory SchoolPosition.fromJson(Map<String, dynamic> j) => SchoolPosition(
        school: j['school'] as String? ?? '',
        summary: j['summary'] as String? ?? '',
        evidence: j['evidence'] as String? ?? '',
      );
}

class FiqhTopic {
  final String id;
  final String titleEn;
  final String titleAr;
  final String agreement;
  final List<String> primaryRefs;
  final List<SchoolPosition> positions;

  FiqhTopic({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.agreement,
    required this.primaryRefs,
    required this.positions,
  });

  factory FiqhTopic.fromJson(Map<String, dynamic> j) => FiqhTopic(
        id: j['id'] as String? ?? '',
        titleEn: j['titleEn'] as String? ?? '',
        titleAr: j['titleAr'] as String? ?? '',
        agreement: j['agreement'] as String? ?? '',
        primaryRefs: ((j['primaryRefs'] as List?) ?? []).map((e) => e.toString()).toList(),
        positions: ((j['positions'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(SchoolPosition.fromJson)
            .toList(),
      );
}

class ComparativeText {
  final String title;
  final String originalLanguage;
  final String period;
  final String structure;
  final String attribution;
  final String academicContext;
  final String islamicPerspectiveNote;
  final String licenseStatus;
  final String archiveUrl;
  final String archiveName;
  final String status;

  ComparativeText({
    required this.title,
    required this.originalLanguage,
    required this.period,
    required this.structure,
    required this.attribution,
    required this.academicContext,
    required this.islamicPerspectiveNote,
    required this.licenseStatus,
    required this.archiveUrl,
    required this.archiveName,
    required this.status,
  });

  factory ComparativeText.fromJson(Map<String, dynamic> j) => ComparativeText(
        title: j['title'] as String? ?? '',
        originalLanguage: j['originalLanguage'] as String? ?? '',
        period: j['period'] as String? ?? '',
        structure: j['structure'] as String? ?? '',
        attribution: j['attribution'] as String? ?? '',
        academicContext: j['academicContext'] as String? ?? '',
        islamicPerspectiveNote: j['islamicPerspectiveNote'] as String? ?? '',
        licenseStatus: j['licenseStatus'] as String? ?? '',
        archiveUrl: j['archiveUrl'] as String? ?? '',
        archiveName: j['archiveName'] as String? ?? '',
        status: j['status'] as String? ?? 'reviewed',
      );
}

class WorldTradition {
  final String id;
  final String name;
  final String nameAr;
  final String overview;
  final List<ComparativeText> texts;

  WorldTradition({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.overview,
    required this.texts,
  });

  factory WorldTradition.fromJson(Map<String, dynamic> j) => WorldTradition(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        nameAr: j['nameAr'] as String? ?? '',
        overview: j['overview'] as String? ?? '',
        texts: ((j['texts'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ComparativeText.fromJson)
            .toList(),
      );
}

class ArabicRoot {
  final String root;
  final String translit;
  final String coreMeaning;
  final List<String> examples;
  final String quranRef;

  ArabicRoot({
    required this.root,
    required this.translit,
    required this.coreMeaning,
    required this.examples,
    required this.quranRef,
  });

  factory ArabicRoot.fromJson(Map<String, dynamic> j) => ArabicRoot(
        root: j['root'] as String? ?? '',
        translit: j['translit'] as String? ?? '',
        coreMeaning: j['coreMeaning'] as String? ?? '',
        examples: ((j['examples'] as List?) ?? []).map((e) => e.toString()).toList(),
        quranRef: j['quranRef'] as String? ?? '',
      );
}

class ArabicLetter {
  final String letter;
  final String name;
  final String translit;

  ArabicLetter({required this.letter, required this.name, required this.translit});

  factory ArabicLetter.fromJson(Map<String, dynamic> j) => ArabicLetter(
        letter: j['letter'] as String? ?? '',
        name: j['name'] as String? ?? '',
        translit: j['translit'] as String? ?? '',
      );
}
