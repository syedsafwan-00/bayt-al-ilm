class BookmarkItem {
  final int? id;
  final String itemType; // quran, hadith, tafsir, scholar, comparative
  final String itemRef;
  final String title;
  final String snippet;
  final String folder;
  final String? highlightColor;
  final String createdAt;

  BookmarkItem({
    this.id,
    required this.itemType,
    required this.itemRef,
    required this.title,
    required this.snippet,
    this.folder = 'General',
    this.highlightColor,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'item_type': itemType,
        'item_ref': itemRef,
        'title': title,
        'snippet': snippet,
        'folder': folder,
        'highlight_color': highlightColor,
        'created_at': createdAt,
      };

  factory BookmarkItem.fromMap(Map<String, dynamic> m) => BookmarkItem(
        id: m['id'] as int?,
        itemType: m['item_type'] as String? ?? '',
        itemRef: m['item_ref'] as String? ?? '',
        title: m['title'] as String? ?? '',
        snippet: m['snippet'] as String? ?? '',
        folder: m['folder'] as String? ?? 'General',
        highlightColor: m['highlight_color'] as String?,
        createdAt: m['created_at'] as String? ?? '',
      );
}

class UserNote {
  final int? id;
  final String itemType;
  final String itemRef;
  final String title;
  final String content;
  final String folder;
  final String updatedAt;

  UserNote({
    this.id,
    required this.itemType,
    required this.itemRef,
    required this.title,
    required this.content,
    this.folder = 'General',
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'item_type': itemType,
        'item_ref': itemRef,
        'title': title,
        'content': content,
        'folder': folder,
        'updated_at': updatedAt,
      };

  factory UserNote.fromMap(Map<String, dynamic> m) => UserNote(
        id: m['id'] as int?,
        itemType: m['item_type'] as String? ?? '',
        itemRef: m['item_ref'] as String? ?? '',
        title: m['title'] as String? ?? '',
        content: m['content'] as String? ?? '',
        folder: m['folder'] as String? ?? 'General',
        updatedAt: m['updated_at'] as String? ?? '',
      );
}

class ReadingSession {
  final int? id;
  final String category; // quran, hadith, tafsir, scholar, arabic, comparative
  final String reference;
  final int durationSeconds;
  final int itemsCount;
  final String dateIso; // yyyy-MM-dd
  final String createdAt;

  ReadingSession({
    this.id,
    required this.category,
    required this.reference,
    required this.durationSeconds,
    this.itemsCount = 1,
    required this.dateIso,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'category': category,
        'reference': reference,
        'duration_seconds': durationSeconds,
        'items_count': itemsCount,
        'date_iso': dateIso,
        'created_at': createdAt,
      };

  factory ReadingSession.fromMap(Map<String, dynamic> m) => ReadingSession(
        id: m['id'] as int?,
        category: m['category'] as String? ?? '',
        reference: m['reference'] as String? ?? '',
        durationSeconds: m['duration_seconds'] as int? ?? 0,
        itemsCount: m['items_count'] as int? ?? 1,
        dateIso: m['date_iso'] as String? ?? '',
        createdAt: m['created_at'] as String? ?? '',
      );
}

class MemorizationEntry {
  final int surahNumber;
  final String status; // not_started, in_progress, memorized, needs_revision
  final int revisions;
  final String lastRevised;

  MemorizationEntry({
    required this.surahNumber,
    required this.status,
    required this.revisions,
    required this.lastRevised,
  });

  Map<String, dynamic> toMap() => {
        'surah_number': surahNumber,
        'status': status,
        'revisions': revisions,
        'last_revised': lastRevised,
      };

  factory MemorizationEntry.fromMap(Map<String, dynamic> m) => MemorizationEntry(
        surahNumber: m['surah_number'] as int? ?? 1,
        status: m['status'] as String? ?? 'not_started',
        revisions: m['revisions'] as int? ?? 0,
        lastRevised: m['last_revised'] as String? ?? '',
      );
}
