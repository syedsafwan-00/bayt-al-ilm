class SurahInfo {
  final int number;
  final String nameAr;
  final String englishName;
  final String englishTranslation;
  final int ayahCount;
  final String revelationType;

  SurahInfo({
    required this.number,
    required this.nameAr,
    required this.englishName,
    required this.englishTranslation,
    required this.ayahCount,
    required this.revelationType,
  });

  factory SurahInfo.fromJson(Map<String, dynamic> j) => SurahInfo(
        number: j['number'] as int,
        nameAr: j['name'] as String? ?? '',
        englishName: j['englishName'] as String? ?? '',
        englishTranslation: j['englishNameTranslation'] as String? ?? '',
        ayahCount: j['numberOfAyahs'] as int? ?? 0,
        revelationType: j['revelationType'] as String? ?? '',
      );
}

class JuzBoundary {
  final int juz;
  final int surah;
  final int ayah;

  JuzBoundary({required this.juz, required this.surah, required this.ayah});
}

class Ayah {
  final int surah;
  final int number;
  final String textUthmani;

  const Ayah({
    required this.surah,
    required this.number,
    required this.textUthmani,
  });

  String get key => '$surah:$number';
}

class TranslationEditionMeta {
  final String id;
  final String langCode;
  final String language;
  final String translator;
  final String edition;
  final String sourceUrl;
  final String license;
  final String direction;
  final int ayahCount;
  final int gzipBytes;
  final String sha256;
  final bool bundledOffline;
  final String verificationStatus;
  final String lastVerified;

  TranslationEditionMeta({
    required this.id,
    required this.langCode,
    required this.language,
    required this.translator,
    required this.edition,
    required this.sourceUrl,
    required this.license,
    required this.direction,
    required this.ayahCount,
    required this.gzipBytes,
    required this.sha256,
    required this.bundledOffline,
    required this.verificationStatus,
    required this.lastVerified,
  });

  factory TranslationEditionMeta.fromJson(Map<String, dynamic> j) => TranslationEditionMeta(
        id: j['id'] as String? ?? '',
        langCode: j['langCode'] as String? ?? 'en',
        language: j['language'] as String? ?? '',
        translator: j['translator'] as String? ?? '',
        edition: j['edition'] as String? ?? '',
        sourceUrl: j['sourceUrl'] as String? ?? '',
        license: j['license'] as String? ?? '',
        direction: j['direction'] as String? ?? 'ltr',
        ayahCount: j['ayahCount'] as int? ?? 0,
        gzipBytes: j['gzipBytes'] as int? ?? 0,
        sha256: j['sha256'] as String? ?? '',
        bundledOffline: j['bundledOffline'] as bool? ?? false,
        verificationStatus: j['verificationStatus'] as String? ?? 'unavailable',
        lastVerified: j['lastVerified'] as String? ?? '',
      );
}

class LoadedTranslation {
  final TranslationEditionMeta meta;
  final Map<String, String> verses;

  LoadedTranslation({required this.meta, required this.verses});
}

class WbwWord {
  final int pos;
  final String ar;
  final String translit;
  final String glossEn;

  WbwWord({
    required this.pos,
    required this.ar,
    required this.translit,
    required this.glossEn,
  });

  factory WbwWord.fromJson(Map<String, dynamic> j) => WbwWord(
        pos: j['pos'] as int? ?? 0,
        ar: j['ar'] as String? ?? '',
        translit: j['tr'] as String? ?? '',
        glossEn: j['en'] as String? ?? '',
      );
}

class TafsirEditionMeta {
  final String slug;
  final String title;
  final String author;
  final String language;
  final String direction;
  final int entriesBundled;
  final String note;

  TafsirEditionMeta({
    required this.slug,
    required this.title,
    required this.author,
    required this.language,
    required this.direction,
    required this.entriesBundled,
    required this.note,
  });

  factory TafsirEditionMeta.fromJson(Map<String, dynamic> j) => TafsirEditionMeta(
        slug: j['slug'] as String? ?? '',
        title: j['title'] as String? ?? '',
        author: j['author'] as String? ?? '',
        language: j['language'] as String? ?? 'en',
        direction: j['direction'] as String? ?? 'ltr',
        entriesBundled: j['entriesBundled'] as int? ?? 0,
        note: j['note'] as String? ?? '',
      );
}
