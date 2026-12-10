import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/note.dart';
import '../services/database_service.dart';
import '../services/attachment_service.dart';
import '../services/alarm_service.dart';
// ===FITUR 2: Home screen widget (pinned notes) START===
import '../services/notes_widget_service.dart';
// ===FITUR 2: Home screen widget (pinned notes) END===
import 'settings_provider.dart';

enum NoteFilter { all, pinned, archived, trashed }

class NoteProvider extends ChangeNotifier {
  @override
  void dispose() {
    // Cleanup jika ada resources (timer, stream, dll)
    super.dispose();
  }
  final DatabaseService _db = DatabaseService();
  final AlarmService _alarm = AlarmService();
  final _uuid = const Uuid();

  List<Note> _notes = [];
  List<Note> _filtered = [];
  NoteFilter _filter = NoteFilter.all;
  String? _notebookIdFilter;
  String? _tagIdFilter;
  String _query = '';
  bool _loading = false;
  String? _error;
  SortBy _sortBy = SortBy.updatedDesc;

  // ===FITUR 1: FTS5 full-text search START===
  final Map<String, String> _snippets = {};
  // ===FITUR 1: FTS5 full-text search END===

  // ===FITUR 2: Home screen widget (pinned notes) START===
  final NotesWidgetService _widget = NotesWidgetService();
  // ===FITUR 2: Home screen widget (pinned notes) END===

  List<Note> get notes => List.unmodifiable(_filtered);
  NoteFilter get filter => _filter;
  String? get notebookIdFilter => _notebookIdFilter;
  String? get tagIdFilter => _tagIdFilter;
  String get query => _query;
  bool get loading => _loading;
  String? get error => _error;
  SortBy get sortBy => _sortBy;

  // ===FITUR 1: FTS5 full-text search START===
  /// Cuplikan hasil (dengan marker \u0001..\u0002 di sekitar istilah cocok)
  /// per note id. UI mengganti marker menjadi HighlightedText.
  String getSnippet(String noteId) => _snippets[noteId] ?? '';
  // ===FITUR 1: FTS5 full-text search END===

  void setSortBy(SortBy s) {
    _sortBy = s;
    _applyFilter();
    notifyListeners();
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final db = await _db.database;
      final rows = await db.query('notes');
      _notes = [];
      for (final r in rows) {
        final tagRows = await db.query('note_tags',
            columns: ['tag_id'], where: 'note_id = ?', whereArgs: [r['id']]);
        final tags = tagRows.map((e) => e['tag_id'] as String).toList();
        _notes.add(Note.fromMap(r, tags: tags));
      }
      _applyFilter();
      // ===FITUR 2: Home screen widget (pinned notes) START===
      await _syncWidget();
      // ===FITUR 2: Home screen widget (pinned notes) END===
    } catch (e, st) {
      _error = 'Load gagal: $e';
      debugPrint('NoteProvider.load ERROR: $e\n$st');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void setFilter(NoteFilter f) {
    _filter = f;
    _applyFilter();
    notifyListeners();
  }

  void setNotebookFilter(String? id) {
    _notebookIdFilter = id;
    _applyFilter();
    notifyListeners();
  }

  void setTagFilter(String? id) {
    _tagIdFilter = id;
    _applyFilter();
    notifyListeners();
  }

  Future<void> search(String q) async {
    _query = q.trim();
    // ===FITUR 1: FTS5 full-text search START===
    if (_query.isEmpty) {
      _snippets.clear();
      _applyFilter();
      notifyListeners();
      return;
    }
    try {
      final rows = await _db.searchNotes(_query);
      _snippets.clear();
      _filtered = rows.map((r) {
        final id = r['id'] as String;
        final snip = r['snippet'] as String?;
        if (snip != null && snip.isNotEmpty) _snippets[id] = snip;
        final rawTags = r['tag_ids'] as String?;
        final tags = rawTags == null || rawTags.isEmpty
            ? const <String>[]
            : rawTags.split(',');
        return Note.fromMap(r, tags: tags);
      }).toList();
    } catch (e) {
      _filtered = [];
      _snippets.clear();
      debugPrint('search error: $e');
    }
    notifyListeners();
    // ===FITUR 1: FTS5 full-text search END===
  }

  void _applyFilter() {
    final list = _notes.where((n) {
      switch (_filter) {
        case NoteFilter.all:
          if (n.isTrashed || n.isArchived) return false;
          break;
        case NoteFilter.pinned:
          if (!n.isPinned || n.isTrashed || n.isArchived) return false;
          break;
        case NoteFilter.archived:
          if (!n.isArchived || n.isTrashed) return false;
          break;
        case NoteFilter.trashed:
          if (!n.isTrashed) return false;
          break;
      }
      if (_notebookIdFilter != null && n.notebookId != _notebookIdFilter)
        return false;
      if (_tagIdFilter != null && !n.tagIds.contains(_tagIdFilter))
        return false;
      return true;
    }).toList();

    _sortList(list);
    _filtered = list;
  }

  void _sortList(List<Note> list) {
    // pinned selalu di atas untuk filter all & pinned
    if (_filter == NoteFilter.all || _filter == NoteFilter.pinned) {
      list.sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return _cmp(a, b);
      });
    } else {
      list.sort(_cmp);
    }
  }

  int _cmp(Note a, Note b) {
    switch (_sortBy) {
      case SortBy.updatedDesc:
        return b.updatedAt.compareTo(a.updatedAt);
      case SortBy.updatedAsc:
        return a.updatedAt.compareTo(b.updatedAt);
      case SortBy.createdDesc:
        return b.createdAt.compareTo(a.createdAt);
      case SortBy.createdAsc:
        return a.createdAt.compareTo(b.createdAt);
      case SortBy.titleAsc:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case SortBy.titleDesc:
        return b.title.toLowerCase().compareTo(a.title.toLowerCase());
    }
  }

  // ===FITUR 2: Home screen widget (pinned notes) START===
  /// Sinkronkan widget layar depan dengan catatan terbaru yang masih aktif.
  Future<void> _syncWidget() async {
    final active =
        _notes.where((n) => !n.isTrashed && !n.isArchived).toList();
    _sortList(active);
    await _widget.updateFromNotes(active);
  }
  // ===FITUR 2: Home screen widget (pinned notes) END===

  Future<Note> addNote(
      {String title = '', String content = '', String? notebookId}) async {
    final now = DateTime.now();
    final note = Note(
      id: _uuid.v4(),
      title: title,
      content: content,
      notebookId: notebookId,
      createdAt: now,
      updatedAt: now,
    );
    final db = await _db.database;
    await db.insert('notes', note.toMap());
    _notes.insert(0, note);
    _applyFilter();
    notifyListeners();
    // ===FITUR 2: Home screen widget (pinned notes) START===
    await _syncWidget();
    // ===FITUR 2: Home screen widget (pinned notes) END===
    return note;
  }

  Future<void> updateNote(Note note) async {
    note.updatedAt = DateTime.now();
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.update(
        'notes',
        note.toMap(),
        where: 'id = ?',
        whereArgs: [note.id],
      );
      await txn.delete(
        'note_tags',
        where: 'note_id = ?',
        whereArgs: [note.id],
      );
      for (final tagId in note.tagIds) {
        try {
          await txn.insert(
            'note_tags',
            {'note_id': note.id, 'tag_id': tagId},
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        } catch (_) {}
      }
    });
    final i = _notes.indexWhere((n) => n.id == note.id);
    if (i >= 0) {
      _notes[i] = note;
    } else {
      _notes.insert(0, note);
    }
    _applyFilter();
    notifyListeners();
    // ===FITUR 2: Home screen widget (pinned notes) START===
    await _syncWidget();
    // ===FITUR 2: Home screen widget (pinned notes) END===
  }

  String _buildNotifBody(Note note) {
    final plain = note.plainText.trim();
    if (plain.isNotEmpty) {
      return plain.length > 80 ? '${plain.substring(0, 80)}...' : plain;
    }
    final content = note.content.trim();
    if (content.isEmpty) return 'Waktunya buka catatan ini';
    return content.length > 80 ? '${content.substring(0, 80)}...' : content;
  }

  Future<void> setReminder(Note note, DateTime? when) async {
    debugPrint('setReminder: note=${note.id} when=$when');
    // Set field dulu, baru update DB + notify
    note.reminderAt = when;
    await updateNote(note);

    // Schedule notif SETELAH update (biar indicator & notif sinkron)
    if (when == null) {
      await _alarm.cancel(note.id);
      debugPrint('Reminder cleared for ${note.id}');
    } else {
      await _alarm.schedule(
        noteId: note.id,
        title: note.title.isEmpty ? 'Pengingat Catatan' : note.title,
        body: _buildNotifBody(note),
        when: when,
      );
      debugPrint('Reminder set for ${note.id} at $when');
    }
  }

  Future<void> toggleLock(Note note) async {
    note.isLocked = !note.isLocked;
    await updateNote(note);
  }

  Future<void> togglePin(Note note) async {
    note.isPinned = !note.isPinned;
    await updateNote(note);
  }

  Future<void> archive(Note note, bool archive) async {
    note.isArchived = archive;
    await updateNote(note);
  }

  Future<void> trash(Note note) async {
    note.isTrashed = true;
    note.trashedAt = DateTime.now();
    if (note.reminderAt != null) {
      await _alarm.cancel(note.id);
    }
    await updateNote(note);
  }

  Future<void> restore(Note note) async {
    note.isTrashed = false;
    note.trashedAt = null;
    await updateNote(note);
  }

  Future<void> deletePermanently(String id) async {
    await _alarm.cancel(id);
    final db = await _db.database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
    await AttachmentService().cleanupOrphans();
    _notes.removeWhere((n) => n.id == id);
    _applyFilter();
    notifyListeners();
    // ===FITUR 2: Home screen widget (pinned notes) START===
    await _syncWidget();
    // ===FITUR 2: Home screen widget (pinned notes) END===
  }

  Future<void> emptyTrash() async {
    final db = await _db.database;
    final ids = _notes.where((n) => n.isTrashed).map((n) => n.id).toList();
    for (final id in ids) {
      await _alarm.cancel(id);
      await db.delete('notes', where: 'id = ?', whereArgs: [id]);
    }
    await AttachmentService().cleanupOrphans();
    _notes.removeWhere((n) => n.isTrashed);
    _applyFilter();
    notifyListeners();
    // ===FITUR 2: Home screen widget (pinned notes) START===
    await _syncWidget();
    // ===FITUR 2: Home screen widget (pinned notes) END===
  }

  Future<void> purgeOldTrash({int days = 30}) async {
    final cutoff =
        DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final db = await _db.database;
    await db.delete('notes',
        where: 'is_trashed = 1 AND trashed_at IS NOT NULL AND trashed_at < ?',
        whereArgs: [cutoff]);
    await AttachmentService().cleanupOrphans();
    await load();
  }
}
