import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/hadith_models.dart';
import 'content_repository.dart';
import 'db_service.dart';

class DownloadTaskState {
  final String id;
  final bool isDownloading;
  final double progress;
  final String? error;
  final bool isCompleted;

  const DownloadTaskState({
    required this.id,
    this.isDownloading = false,
    this.progress = 0,
    this.error,
    this.isCompleted = false,
  });
}

class DownloadManager extends ChangeNotifier {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  final Map<String, DownloadTaskState> _states = {};

  DownloadTaskState stateFor(String id) => _states[id] ?? DownloadTaskState(id: id);

  Future<void> downloadFullHadithCollection(HadithCollectionData col) async {
    _states[col.id] = DownloadTaskState(id: col.id, isDownloading: true, progress: 0.1);
    notifyListeners();
    try {
      final enRes = await http.get(Uri.parse(col.enMirrorUrl)).timeout(const Duration(seconds: 60));
      if (enRes.statusCode != 200) throw Exception('English edition HTTP ${enRes.statusCode}');
      _states[col.id] = DownloadTaskState(id: col.id, isDownloading: true, progress: 0.5);
      notifyListeners();

      final arRes = await http.get(Uri.parse(col.arMirrorUrl)).timeout(const Duration(seconds: 60));
      if (arRes.statusCode != 200) throw Exception('Arabic edition HTTP ${arRes.statusCode}');

      final enJson = jsonDecode(enRes.body) as Map<String, dynamic>;
      final arJson = jsonDecode(arRes.body) as Map<String, dynamic>;
      final arByNum = <String, String>{};
      for (final item in (arJson['hadiths'] as List? ?? [])) {
        final m = item as Map<String, dynamic>;
        arByNum['${m['hadithnumber']}'] = (m['text'] ?? '').toString().trim();
      }

      final merged = <Map<String, dynamic>>[];
      for (final item in (enJson['hadiths'] as List? ?? [])) {
        final m = item as Map<String, dynamic>;
        final hnum = m['hadithnumber'];
        final ref = (m['reference'] as Map<String, dynamic>?) ?? {};
        merged.add({
          'num': hnum,
          'arNum': m['arabicnumber'],
          'book': ref['book'] ?? 1,
          'hadithInBook': ref['hadith'] ?? hnum,
          'ar': arByNum['$hnum'] ?? '',
          'en': (m['text'] ?? '').toString().trim(),
          'grades': m['grades'] ?? [],
        });
      }

      final payload = {
        'id': col.id,
        'nameEn': col.nameEn,
        'nameAr': col.nameAr,
        'compiler': col.compiler,
        'bookTitle': col.bookTitle,
        'isComplete': true,
        'coverageLabel': 'Full collection downloaded offline (${merged.length} hadiths)',
        'source': col.source,
        'sourceUrl': col.sourceUrl,
        'enMirrorUrl': col.enMirrorUrl,
        'arMirrorUrl': col.arMirrorUrl,
        'verificationStatus': col.verificationStatus,
        'lastVerified': DateTime.now().toUtc().toIso8601String().substring(0, 10),
        'hadiths': merged,
      };
      await DbService.instance.setCache('hadith_full_${col.id}', jsonEncode(payload));
      ContentRepository.instance.replaceHadithCollection(
        HadithCollectionData.fromJson(payload, fullDownloaded: true),
      );
      _states[col.id] = DownloadTaskState(id: col.id, isCompleted: true, progress: 1.0);
    } catch (e) {
      _states[col.id] = DownloadTaskState(id: col.id, error: 'Download failed: $e');
    }
    notifyListeners();
  }
}
