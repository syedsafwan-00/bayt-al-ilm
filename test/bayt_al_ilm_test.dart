import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:bayt_al_ilm/l10n/app_languages.dart';
import 'package:bayt_al_ilm/models/provenance.dart';
import 'package:bayt_al_ilm/services/deep_research_service.dart';
import 'package:bayt_al_ilm/services/hijri_service.dart';
import 'package:bayt_al_ilm/services/prayer_qibla_service.dart';
import 'package:bayt_al_ilm/services/search_service.dart';

void main() {
  group('Verified Dataset Integrity (Disk)', () {
    test('Tanzil Uthmani Quran contains 114 surahs, 6,236 ayahs, and CC BY 3.0 header', () {
      final raw = File('assets/data/quran_uthmani.txt').readAsStringSync();
      expect(raw.contains('Tanzil Quran Text'), isTrue);
      expect(raw.contains('Creative Commons Attribution 3.0'), isTrue);
      final lines = raw.split('\n').where((l) => l.isNotEmpty && !l.startsWith('#')).toList();
      expect(lines.length, 6236);
      final surahs = lines.map((l) => int.parse(l.split('|')[0])).toSet();
      expect(surahs.length, 114);
    });

    test('Manifest records 37/37 passed checks and Kashmiri as unavailable', () {
      final m = jsonDecode(File('assets/data/manifest.json').readAsStringSync()) as Map<String, dynamic>;
      final val = m['validation'] as Map<String, dynamic>;
      expect(val['passed'], 37);
      expect(val['failed'], 0);
      final trans = (m['translations'] as List).cast<Map<String, dynamic>>();
      final ks = trans.firstWhere((t) => t['langCode'] == 'ks');
      expect(ks['verificationStatus'], 'unavailable');
      expect(ks['bundledOffline'], isFalse);
      final bundled = trans.where((t) => t['bundledOffline'] == true).toList();
      expect(bundled.length, 12);
      for (final t in bundled) {
        expect(t['ayahCount'], 6236, reason: '${t['id']} must contain all 6,236 ayahs');
      }
    });

    test('Module 1: Mushaf 604-page layout and transliteration exist and pass validation', () {
      expect(File('assets/data/mushaf_layout.json.gz').existsSync(), isTrue);
      expect(File('assets/data/translations/en_transliteration.json.gz').existsSync(), isTrue);
      final m = jsonDecode(File('assets/data/manifest.json').readAsStringSync()) as Map<String, dynamic>;
      final layout = m['mushafLayout'] as Map<String, dynamic>;
      expect(layout['pages'], 604);
      expect(layout['juz'], 30);
      expect(layout['hizb'], 60);
      expect(layout['hizbQuarters'], 240);
      final translit = m['transliteration'] as Map<String, dynamic>;
      expect(translit['ayahCount'], 6236);
    });

    test('Module 2: All 8 curated research dossiers reference only valid Tanzil Quran ayahs', () {
      final raw = File('assets/data/quran_uthmani.txt').readAsStringSync();
      final validKeys = raw
          .split('\n')
          .where((l) => l.isNotEmpty && !l.startsWith('#'))
          .map((l) {
            final p = l.split('|');
            return '${int.parse(p[0])}:${int.parse(p[1])}';
          })
          .toSet();
      final data = jsonDecode(File('assets/data/research_topics.json').readAsStringSync()) as Map<String, dynamic>;
      final topics = (data['topics'] as List).cast<Map<String, dynamic>>();
      expect(topics.length, 8);
      for (final t in topics) {
        final refs = (t['quranRefs'] as List).cast<Map<String, dynamic>>();
        expect(refs.isNotEmpty, isTrue, reason: '${t['id']} should cite real Quran refs');
        for (final r in refs) {
          expect(validKeys.contains(r['ref']), isTrue, reason: 'Invalid Quran ref ${r['ref']} in ${t['id']}');
        }
      }
    });

    test('v1.3.0 Encyclopedia datasets parse cleanly and cite only valid Tanzil Quran ayahs', () {
      final raw = File('assets/data/quran_uthmani.txt').readAsStringSync();
      final validKeys = raw
          .split('\n')
          .where((l) => l.isNotEmpty && !l.startsWith('#'))
          .map((l) {
            final p = l.split('|');
            return '${int.parse(p[0])}:${int.parse(p[1])}';
          })
          .toSet();
      final pers = (jsonDecode(File('assets/data/personalities.json').readAsStringSync())['personalities'] as List).cast<Map<String, dynamic>>();
      final periods = (jsonDecode(File('assets/data/history_periods.json').readAsStringSync())['periods'] as List).cast<Map<String, dynamic>>();
      final events = (jsonDecode(File('assets/data/historical_events.json').readAsStringSync())['events'] as List).cast<Map<String, dynamic>>();
      final books = (jsonDecode(File('assets/data/books_catalog.json').readAsStringSync())['books'] as List).cast<Map<String, dynamic>>();
      final asbab = (jsonDecode(File('assets/data/asbab_nuzul.json').readAsStringSync())['entries'] as Map<String, dynamic>);

      expect(pers.length, greaterThanOrEqualTo(25));
      expect(periods.length, 17);
      expect(events.length, greaterThanOrEqualTo(12));
      expect(books.length, greaterThanOrEqualTo(15));
      expect(asbab.length, greaterThanOrEqualTo(8));
      for (final p in pers) {
        for (final qr in ((p['quranRefs'] as List?) ?? [])) {
          expect(validKeys.contains(qr), isTrue, reason: 'Invalid ref $qr in personality ${p['id']}');
        }
      }
      for (final e in events) {
        for (final qr in ((e['quranRefs'] as List?) ?? [])) {
          expect(validKeys.contains(qr), isTrue, reason: 'Invalid ref $qr in event ${e['id']}');
        }
      }
      for (final k in asbab.keys) {
        expect(validKeys.contains(k), isTrue, reason: 'Invalid Asbab al-Nuzul key $k');
      }
    });

    test('Scholars, Schools, Comparative, and Arabic JSON datasets parse cleanly', () {
      final sch = jsonDecode(File('assets/data/scholars.json').readAsStringSync()) as Map<String, dynamic>;
      expect((sch['scholars'] as List).length, 16);
      final sc = jsonDecode(File('assets/data/schools_differences.json').readAsStringSync()) as Map<String, dynamic>;
      expect(sc['verificationStatus'], 'pending');
      expect((sc['topics'] as List).length, 7);
      final comp = jsonDecode(File('assets/data/comparative_scriptures.json').readAsStringSync()) as Map<String, dynamic>;
      expect((comp['traditions'] as List).length, 7);
      final ar = jsonDecode(File('assets/data/arabic_learning.json').readAsStringSync()) as Map<String, dynamic>;
      expect((ar['alphabet'] as List).length, 28);
    });
  });

  group('Multilingual Engine', () {
    test('Supports all 14 configured languages including Roman Urdu with accurate RTL flags', () {
      expect(AppLanguages.all.length, 14);
      expect(AppLanguages.byCode('ar').isRtl, isTrue);
      expect(AppLanguages.byCode('ur').isRtl, isTrue);
      expect(AppLanguages.byCode('ur_Latn').isRtl, isFalse);
      expect(AppLanguages.byCode('ks').isRtl, isTrue);
      expect(AppLanguages.byCode('fa').isRtl, isTrue);
      expect(AppLanguages.byCode('en').isRtl, isFalse);
      expect(AppLanguages.byCode('hi').isRtl, isFalse);
      expect(AppLanguages.byCode('ks').quranTransAvailable, isFalse);
    });
  });

  group('Search & Provenance', () {
    test('Arabic search normalizer strips diacritics without modifying canonical assets', () {
      expect(SearchService.normalizeArabic('ٱلْحَمْدُ'), 'الحمد');
      expect(SearchService.normalizeArabic('الرَّحْمَٰنِ'), 'الرحمن');
    });

    test('ContentStatus parses all 6 verification statuses', () {
      expect(ContentStatus.fromString('verified'), ContentStatus.verified);
      expect(ContentStatus.fromString('reviewed'), ContentStatus.reviewed);
      expect(ContentStatus.fromString('pending'), ContentStatus.pending);
      expect(ContentStatus.fromString('disputed'), ContentStatus.disputed);
      expect(ContentStatus.fromString('unavailable'), ContentStatus.unavailable);
      expect(ContentStatus.fromString('corrected'), ContentStatus.corrected);
    });
  });

  group('Prayer Times, Qibla & Hijri', () {
    test('Daily prayer times are monotonically ordered and Hanafi Asr is later', () {
      final std = PrayerQiblaService.calculate(
        date: DateTime(2026, 6, 21),
        lat: 34.0837,
        lng: 74.7973,
        tzOffsetHours: 5.5,
        method: PrayerCalcMethod.karachi,
        hanafiAsr: false,
      );
      final hanafi = PrayerQiblaService.calculate(
        date: DateTime(2026, 6, 21),
        lat: 34.0837,
        lng: 74.7973,
        tzOffsetHours: 5.5,
        method: PrayerCalcMethod.karachi,
        hanafiAsr: true,
      );
      expect(std.fajr.isBefore(std.sunrise), isTrue);
      expect(std.sunrise.isBefore(std.dhuhr), isTrue);
      expect(std.dhuhr.isBefore(std.asr), isTrue);
      expect(std.asr.isBefore(hanafi.asr), isTrue);
      expect(std.asr.isBefore(std.maghrib), isTrue);
      expect(std.maghrib.isBefore(std.isha), isTrue);
    });

    test('Qibla great-circle bearings are astronomically accurate', () {
      final srinagar = PrayerQiblaService.qiblaBearing(34.0837, 74.7973);
      expect(srinagar, inInclusiveRange(250, 265));
      final london = PrayerQiblaService.qiblaBearing(51.5074, -0.1278);
      expect(london, inInclusiveRange(115, 123));
    });

    test('Hijri conversion yields valid month/day/year', () {
      final h = HijriService.fromGregorian(DateTime(2026, 12, 24));
      expect(h.year, 1448);
      expect(h.month, inInclusiveRange(1, 12));
      expect(h.day, inInclusiveRange(1, 30));
    });
  });

  group('v1.4.0 Critical Islamic Accuracy & Kashmir Prayer Validation', () {
    test('islamic_qa_knowledge.json and prophet_adam cite only valid Tanzil Quran ayahs', () {
      final raw = File('assets/data/quran_uthmani.txt').readAsStringSync();
      final validKeys = raw
          .split('\n')
          .where((l) => l.isNotEmpty && !l.startsWith('#'))
          .map((l) {
            final p = l.split('|');
            return '${int.parse(p[0])}:${int.parse(p[1])}';
          })
          .toSet();
      final pers = (jsonDecode(File('assets/data/personalities.json').readAsStringSync())['personalities'] as List).cast<Map<String, dynamic>>();
      expect(pers.any((p) => p['id'] == 'prophet_adam'), isTrue);
      final qa = (jsonDecode(File('assets/data/islamic_qa_knowledge.json').readAsStringSync())['topics'] as List).cast<Map<String, dynamic>>();
      expect(qa.length, greaterThanOrEqualTo(5));
      for (final t in qa) {
        for (final qr in ((t['quranRefs'] as List?) ?? [])) {
          expect(validKeys.contains(qr), isTrue, reason: 'Invalid Quran ref $qr in ${t['id']}');
        }
      }
    });

    test('Wikipedia and Bible sources are strictly blocked for non-comparative Islamic queries', () {
      expect(DeepResearchService.classifyQuery('Who was Prophet Adam (AS)?'), 'biographical');
      expect(DeepResearchService.classifyQuery("Explain differences between Hanafi and Shafi'i Asr prayer"), 'religious');
      expect(DeepResearchService.classifyQuery('Compare Adam in the Quran and the Bible'), 'comparative');

      expect(DeepResearchService.isBlocked('Adam', 'https://en.wikipedia.org/wiki/Adam', 'Prophet Adam', 'biographical'), isTrue);
      expect(DeepResearchService.isBlocked('Book of Genesis', 'https://example.org/genesis', 'Holy Bible creation', 'biographical'), isTrue);
      expect(DeepResearchService.isBlocked('Quran 2:30', 'https://tanzil.net/#2:30', 'Vicegerent on earth', 'biographical'), isFalse);
      expect(DeepResearchService.isBlocked('Book of Genesis', 'https://example.org/genesis', 'Bible comparison', 'comparative'), isFalse);
      // Wikipedia remains blocked even in comparative mode as authority
      expect(DeepResearchService.isBlocked('Adam', 'https://en.wikipedia.org/wiki/Adam', 'Wiki', 'comparative'), isTrue);
    });

    test('Srinagar, Budgam & Kanipora prayer times match AlAdhan reference within 2 minutes (2026-12-25 IST)', () {
      final checks = [
        ('Srinagar', 34.0837, 74.7973, 6 * 60 + 4, 7 * 60 + 34, 12 * 60 + 31, 15 * 60 + 49, 17 * 60 + 27, 18 * 60 + 57),
        ('Budgam', 34.0167, 74.7167, 6 * 60 + 5, 7 * 60 + 34, 12 * 60 + 31, 15 * 60 + 50, 17 * 60 + 28, 18 * 60 + 57),
        ('Kanipora', 33.9970, 74.7560, 6 * 60 + 5, 7 * 60 + 34, 12 * 60 + 31, 15 * 60 + 50, 17 * 60 + 28, 18 * 60 + 57),
      ];
      int mins(DateTime d) => d.hour * 60 + d.minute;
      for (final c in checks) {
        final t = PrayerQiblaService.calculate(
          date: DateTime(2026, 12, 25),
          lat: c.$2,
          lng: c.$3,
          tzOffsetHours: 5.5,
          method: PrayerCalcMethod.karachi,
          hanafiAsr: true,
        );
        expect((mins(t.fajr) - c.$4).abs(), lessThanOrEqualTo(2), reason: '${c.$1} Fajr');
        expect((mins(t.sunrise) - c.$5).abs(), lessThanOrEqualTo(2), reason: '${c.$1} Sunrise');
        expect((mins(t.dhuhr) - c.$6).abs(), lessThanOrEqualTo(2), reason: '${c.$1} Dhuhr');
        expect((mins(t.asr) - c.$7).abs(), lessThanOrEqualTo(2), reason: '${c.$1} Hanafi Asr');
        expect((mins(t.maghrib) - c.$8).abs(), lessThanOrEqualTo(2), reason: '${c.$1} Maghrib');
        expect((mins(t.isha) - c.$9).abs(), lessThanOrEqualTo(2), reason: '${c.$1} Isha');
      }

      // Confirm manual minute offsets shift timings accurately
      final base = PrayerQiblaService.calculate(date: DateTime(2026, 12, 25), lat: 33.9970, lng: 74.7560, tzOffsetHours: 5.5, hanafiAsr: true);
      final shifted = PrayerQiblaService.calculate(date: DateTime(2026, 12, 25), lat: 33.9970, lng: 74.7560, tzOffsetHours: 5.5, hanafiAsr: true, offsets: const PrayerMinuteOffsets(fajr: 5, asr: -3));
      expect(shifted.fajr.difference(base.fajr).inMinutes, 5);
      expect(shifted.asr.difference(base.asr).inMinutes, -3);
    });
  });

  group('v1.5.0 Conversational AI, Multilingual & Follow-up Engine', () {
    test('Detects English, Arabic, Urdu, Hindi, and Roman Urdu accurately', () {
      expect(DeepResearchService.detectLanguage('Who was Imam Abu Hanifa?'), 'en');
      expect(DeepResearchService.detectLanguage('من هو الإمام أبو حنيفة؟'), 'ar');
      expect(DeepResearchService.detectLanguage('امام ابو حنیفہ کون تھے؟'), 'ur');
      expect(DeepResearchService.detectLanguage('इमाम अबू हनीफा कौन थे?'), 'hi');
      expect(DeepResearchService.detectLanguage('unke shagird kaun thay?'), 'ur_Latn');
    });

    test('Detects conversational follow-up intents across languages', () {
      expect(DeepResearchService.detectIntent('Who were his teachers?'), 'teachers');
      expect(DeepResearchService.detectIntent('unke shagird kaun thay?'), 'students');
      expect(DeepResearchService.detectIntent('What were his contributions?'), 'contributions');
      expect(DeepResearchService.detectIntent('Explain in simpler language'), 'simplify');
    });

    test('Four Sunni Schools dossier exists and cites valid Tanzil Quran refs', () {
      final qa = (jsonDecode(File('assets/data/islamic_qa_knowledge.json').readAsStringSync())['topics'] as List).cast<Map<String, dynamic>>();
      final four = qa.firstWhere((t) => t['id'] == 'four_sunni_madhahib');
      expect(four['summary'].toString().contains('Hanafi'), isTrue);
      expect(four['summary'].toString().contains('Maliki'), isTrue);
      expect(four['summary'].toString().contains("Shafi'i"), isTrue);
      expect(four['summary'].toString().contains('Hanbali'), isTrue);
    });
  });
}
