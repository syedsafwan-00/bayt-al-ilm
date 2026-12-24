class HadithGrade {
  final String scholar;
  final String grade;

  HadithGrade({required this.scholar, required this.grade});

  factory HadithGrade.fromJson(Map<String, dynamic> j) => HadithGrade(
        scholar: j['name'] as String? ?? 'Unspecified scholar',
        grade: j['grade'] as String? ?? 'Unspecified',
      );
}

class HadithRecord {
  final String collectionId;
  final dynamic hadithNumber;
  final dynamic arabicNumber;
  final int book;
  final dynamic hadithInBook;
  final String textAr;
  final String textEn;
  final List<HadithGrade> grades;

  HadithRecord({
    required this.collectionId,
    required this.hadithNumber,
    required this.arabicNumber,
    required this.book,
    required this.hadithInBook,
    required this.textAr,
    required this.textEn,
    required this.grades,
  });

  String get refKey => '$collectionId:$hadithNumber';

  factory HadithRecord.fromJson(String cid, Map<String, dynamic> j) => HadithRecord(
        collectionId: cid,
        hadithNumber: j['num'] ?? j['hadithnumber'] ?? '',
        arabicNumber: j['arNum'] ?? j['arabicnumber'] ?? '',
        book: j['book'] is int ? j['book'] as int : int.tryParse('${j['book'] ?? 1}') ?? 1,
        hadithInBook: j['hadithInBook'] ?? j['num'] ?? '',
        textAr: j['ar'] as String? ?? '',
        textEn: j['en'] as String? ?? j['text'] as String? ?? '',
        grades: ((j['grades'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(HadithGrade.fromJson)
            .toList(),
      );
}

class HadithCollectionData {
  final String id;
  final String nameEn;
  final String nameAr;
  final String compiler;
  final String bookTitle;
  final bool isComplete;
  final String coverageLabel;
  final String source;
  final String sourceUrl;
  final String enMirrorUrl;
  final String arMirrorUrl;
  final String verificationStatus;
  final String lastVerified;
  final List<HadithRecord> hadiths;
  final bool isFullDownloaded;

  HadithCollectionData({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.compiler,
    required this.bookTitle,
    required this.isComplete,
    required this.coverageLabel,
    required this.source,
    required this.sourceUrl,
    required this.enMirrorUrl,
    required this.arMirrorUrl,
    required this.verificationStatus,
    required this.lastVerified,
    required this.hadiths,
    this.isFullDownloaded = false,
  });

  factory HadithCollectionData.fromJson(Map<String, dynamic> j, {bool fullDownloaded = false}) {
    final cid = j['id'] as String? ?? '';
    return HadithCollectionData(
      id: cid,
      nameEn: j['nameEn'] as String? ?? '',
      nameAr: j['nameAr'] as String? ?? '',
      compiler: j['compiler'] as String? ?? '',
      bookTitle: j['bookTitle'] as String? ?? '',
      isComplete: (j['isComplete'] as bool? ?? false) || fullDownloaded,
      coverageLabel: fullDownloaded
          ? 'Full collection downloaded offline'
          : (j['coverageLabel'] as String? ?? ''),
      source: j['source'] as String? ?? '',
      sourceUrl: j['sourceUrl'] as String? ?? '',
      enMirrorUrl: j['enMirrorUrl'] as String? ?? '',
      arMirrorUrl: j['arMirrorUrl'] as String? ?? '',
      verificationStatus: j['verificationStatus'] as String? ?? 'verified',
      lastVerified: j['lastVerified'] as String? ?? '',
      hadiths: ((j['hadiths'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map((h) => HadithRecord.fromJson(cid, h))
          .toList(),
      isFullDownloaded: fullDownloaded,
    );
  }
}
