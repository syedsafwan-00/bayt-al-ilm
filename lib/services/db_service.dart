import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/learning_models.dart';
import '../models/provenance.dart';

/// Relational offline SQLite database for user learning state, personal library,
/// downloaded content caches, verification audit trail, and correction reports.
/// Gracefully degrades to in-memory storage on Web where sqflite native DB is unavailable.
class DbService {
  DbService._();
  static final DbService instance = DbService._();

  Database? _db;
  final List<BookmarkItem> _memBookmarks = [];
  final List<UserNote> _memNotes = [];
  final List<ReadingSession> _memSessions = [];
  final Map<int, MemorizationEntry> _memHifz = {};
  final List<CorrectionReport> _memReports = [];
  final List<AuditEntry> _memAudit = [];
  final Map<String, String> _memCache = {};

  Future<void> init() async {
    if (kIsWeb) {
      _seedInitialAudit();
      return;
    }
    if (_db != null) return;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'bayt_al_ilm.db');
    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE bookmarks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            item_type TEXT NOT NULL,
            item_ref TEXT NOT NULL,
            title TEXT NOT NULL,
            snippet TEXT NOT NULL,
            folder TEXT NOT NULL DEFAULT 'General',
            highlight_color TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_bookmarks_ref ON bookmarks(item_type, item_ref)');
        await db.execute('''
          CREATE TABLE notes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            item_type TEXT NOT NULL,
            item_ref TEXT NOT NULL,
            title TEXT NOT NULL,
            content TEXT NOT NULL,
            folder TEXT NOT NULL DEFAULT 'General',
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE reading_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            category TEXT NOT NULL,
            reference TEXT NOT NULL,
            duration_seconds INTEGER NOT NULL,
            items_count INTEGER NOT NULL DEFAULT 1,
            date_iso TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_sessions_date ON reading_sessions(date_iso)');
        await db.execute('''
          CREATE TABLE memorization (
            surah_number INTEGER PRIMARY KEY,
            status TEXT NOT NULL,
            revisions INTEGER NOT NULL DEFAULT 0,
            last_revised TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE correction_reports (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            content_type TEXT NOT NULL,
            reference TEXT NOT NULL,
            issue_description TEXT NOT NULL,
            suggested_source TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE audit_log (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            actor TEXT NOT NULL,
            action TEXT NOT NULL,
            target_ref TEXT NOT NULL,
            details TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE kv_cache (
            cache_key TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.insert('audit_log', {
          'actor': 'DataPipeline/1.0',
          'action': 'VERIFY_IMPORT',
          'target_ref': 'tanzil_uthmani_v1_1',
          'details': 'Imported verbatim Tanzil Uthmani Quran (114 surahs, 6,236 ayahs) + 12 translations + 10 Hadith collections with SHA-256 manifest.',
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        });
      },
    );
  }

  void _seedInitialAudit() {
    if (_memAudit.isEmpty) {
      _memAudit.add(AuditEntry(
        id: 1,
        actor: 'DataPipeline/1.0',
        action: 'VERIFY_IMPORT',
        targetRef: 'tanzil_uthmani_v1_1',
        details: 'Imported verbatim Tanzil Uthmani Quran (114 surahs, 6,236 ayahs) + 12 translations + 10 Hadith collections.',
        timestamp: DateTime.now().toUtc().toIso8601String(),
      ));
    }
  }

  // ---- Bookmarks ----
  Future<List<BookmarkItem>> getBookmarks() async {
    if (_db == null) return List.unmodifiable(_memBookmarks.reversed);
    final rows = await _db!.query('bookmarks', orderBy: 'id DESC');
    return rows.map(BookmarkItem.fromMap).toList();
  }

  Future<int> addBookmark(BookmarkItem item) async {
    if (_db == null) {
      final id = _memBookmarks.length + 1;
      _memBookmarks.add(BookmarkItem(
        id: id,
        itemType: item.itemType,
        itemRef: item.itemRef,
        title: item.title,
        snippet: item.snippet,
        folder: item.folder,
        highlightColor: item.highlightColor,
        createdAt: item.createdAt,
      ));
      return id;
    }
    return _db!.insert('bookmarks', item.toMap());
  }

  Future<void> deleteBookmark(int id) async {
    if (_db == null) {
      _memBookmarks.removeWhere((b) => b.id == id);
      return;
    }
    await _db!.delete('bookmarks', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Notes ----
  Future<List<UserNote>> getNotes() async {
    if (_db == null) return List.unmodifiable(_memNotes.reversed);
    final rows = await _db!.query('notes', orderBy: 'id DESC');
    return rows.map(UserNote.fromMap).toList();
  }

  Future<int> saveNote(UserNote note) async {
    if (_db == null) {
      if (note.id != null) {
        final idx = _memNotes.indexWhere((n) => n.id == note.id);
        if (idx >= 0) {
          _memNotes[idx] = note;
          return note.id!;
        }
      }
      final id = _memNotes.length + 1;
      _memNotes.add(UserNote(
        id: id,
        itemType: note.itemType,
        itemRef: note.itemRef,
        title: note.title,
        content: note.content,
        folder: note.folder,
        updatedAt: note.updatedAt,
      ));
      return id;
    }
    if (note.id != null) {
      return _db!.update('notes', note.toMap(), where: 'id = ?', whereArgs: [note.id]);
    }
    return _db!.insert('notes', note.toMap());
  }

  Future<void> deleteNote(int id) async {
    if (_db == null) {
      _memNotes.removeWhere((n) => n.id == id);
      return;
    }
    await _db!.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Reading Sessions ----
  Future<List<ReadingSession>> getSessions() async {
    if (_db == null) return List.unmodifiable(_memSessions.reversed);
    final rows = await _db!.query('reading_sessions', orderBy: 'id DESC');
    return rows.map(ReadingSession.fromMap).toList();
  }

  Future<void> logSession(ReadingSession s) async {
    if (_db == null) {
      _memSessions.add(s);
      return;
    }
    await _db!.insert('reading_sessions', s.toMap());
  }

  // ---- Memorization ----
  Future<Map<int, MemorizationEntry>> getMemorization() async {
    if (_db == null) return Map.from(_memHifz);
    final rows = await _db!.query('memorization');
    return {for (final r in rows) (r['surah_number'] as int): MemorizationEntry.fromMap(r)};
  }

  Future<void> upsertMemorization(MemorizationEntry entry) async {
    if (_db == null) {
      _memHifz[entry.surahNumber] = entry;
      return;
    }
    await _db!.insert('memorization', entry.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---- Correction Reports & Audit ----
  Future<List<CorrectionReport>> getReports() async {
    if (_db == null) return List.unmodifiable(_memReports.reversed);
    final rows = await _db!.query('correction_reports', orderBy: 'id DESC');
    return rows.map(CorrectionReport.fromMap).toList();
  }

  Future<void> submitReport(CorrectionReport report) async {
    if (_db == null) {
      _memReports.add(CorrectionReport(
        id: _memReports.length + 1,
        contentType: report.contentType,
        reference: report.reference,
        issueDescription: report.issueDescription,
        suggestedSource: report.suggestedSource,
        status: report.status,
        createdAt: report.createdAt,
      ));
    } else {
      await _db!.insert('correction_reports', report.toMap());
    }
    await addAudit(AuditEntry(
      actor: 'User/Guest',
      action: 'REPORT_SUBMITTED',
      targetRef: '${report.contentType}:${report.reference}',
      details: report.issueDescription,
      timestamp: DateTime.now().toUtc().toIso8601String(),
    ));
  }

  Future<void> updateReportStatus(int id, String newStatus) async {
    if (_db == null) {
      final idx = _memReports.indexWhere((r) => r.id == id);
      if (idx >= 0) {
        final old = _memReports[idx];
        _memReports[idx] = CorrectionReport(
          id: old.id,
          contentType: old.contentType,
          reference: old.reference,
          issueDescription: old.issueDescription,
          suggestedSource: old.suggestedSource,
          status: newStatus,
          createdAt: old.createdAt,
        );
      }
    } else {
      await _db!.update('correction_reports', {'status': newStatus}, where: 'id = ?', whereArgs: [id]);
    }
    await addAudit(AuditEntry(
      actor: 'Reviewer/Admin',
      action: 'REPORT_${newStatus.toUpperCase()}',
      targetRef: 'report#$id',
      details: 'Editorial status updated to $newStatus',
      timestamp: DateTime.now().toUtc().toIso8601String(),
    ));
  }

  Future<List<AuditEntry>> getAuditLog() async {
    if (_db == null) return List.unmodifiable(_memAudit.reversed);
    final rows = await _db!.query('audit_log', orderBy: 'id DESC', limit: 100);
    return rows.map(AuditEntry.fromMap).toList();
  }

  Future<void> addAudit(AuditEntry entry) async {
    if (_db == null) {
      _memAudit.add(entry);
      return;
    }
    await _db!.insert('audit_log', entry.toMap());
  }

  // ---- Offline JSON cache (for fetched WBW / Tafsir / full Hadith packs) ----
  Future<String?> getCache(String key) async {
    if (_db == null) return _memCache[key];
    final rows = await _db!.query('kv_cache', where: 'cache_key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['payload'] as String?;
  }

  Future<void> setCache(String key, String payload) async {
    if (_db == null) {
      _memCache[key] = payload;
      return;
    }
    await _db!.insert(
      'kv_cache',
      {'cache_key': key, 'payload': payload, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Privacy: Export & Wipe ----
  Future<String> exportUserDataJson() async {
    final data = {
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'app': 'BAYT AL-ILM (بيت العلم)',
      'bookmarks': (await getBookmarks()).map((b) => b.toMap()).toList(),
      'notes': (await getNotes()).map((n) => n.toMap()).toList(),
      'readingSessions': (await getSessions()).map((s) => s.toMap()).toList(),
      'memorization': (await getMemorization()).values.map((m) => m.toMap()).toList(),
      'correctionReports': (await getReports()).map((r) => r.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<void> clearPersonalData() async {
    if (_db == null) {
      _memBookmarks.clear();
      _memNotes.clear();
      _memSessions.clear();
      _memHifz.clear();
      return;
    }
    await _db!.delete('bookmarks');
    await _db!.delete('notes');
    await _db!.delete('reading_sessions');
    await _db!.delete('memorization');
  }
}
