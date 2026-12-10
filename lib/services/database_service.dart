import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/attachment.dart';
import '../models/note.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _db;
  // ===FITUR 1: FTS5 full-text search START===
  static const int _version = 4;
  // ===FITUR 1: FTS5 full-text search END===
  static const String _dbName = 'note_app_v7.db';

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    debugPrint('DB path: $path');
    return openDatabase(
      path,
      version: _version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int v) async {
    await db.execute('''
      CREATE TABLE notebooks (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color INTEGER NOT NULL DEFAULT 0xFF6750A4,
        icon TEXT,
        parent_id TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (parent_id) REFERENCES notebooks(id) ON DELETE CASCADE
      )
    ''');
    await db
        .execute('CREATE INDEX idx_notebooks_parent ON notebooks(parent_id)');

    await db.execute('''
      CREATE TABLE tags (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        color INTEGER NOT NULL DEFAULT 0xFF6750A4,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_tags_name ON tags(name)');

    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL DEFAULT '',
        content TEXT NOT NULL DEFAULT '',
        plain_text TEXT NOT NULL DEFAULT '',
        notebook_id TEXT,
        color INTEGER,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        is_trashed INTEGER NOT NULL DEFAULT 0,
        is_locked INTEGER NOT NULL DEFAULT 0,
        trashed_at INTEGER,
        reminder_at INTEGER,
        attachments TEXT,
        bg_image_path TEXT,
        bg_opacity INTEGER NOT NULL DEFAULT 300,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (notebook_id) REFERENCES notebooks(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_notes_notebook ON notes(notebook_id)');
    await db.execute(
        'CREATE INDEX idx_notes_flags ON notes(is_pinned, is_archived, is_trashed)');
    await db
        .execute('CREATE INDEX idx_notes_updated ON notes(updated_at DESC)');
    await db.execute('CREATE INDEX idx_notes_title ON notes(title)');
    await db.execute('CREATE INDEX idx_notes_reminder ON notes(reminder_at)');

    await db.execute('''
      CREATE TABLE note_tags (
        note_id TEXT NOT NULL,
        tag_id TEXT NOT NULL,
        PRIMARY KEY (note_id, tag_id),
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE,
        FOREIGN KEY (tag_id) REFERENCES tags(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX idx_note_tags_tag ON note_tags(tag_id)');

    await _createAttachmentsSchema(db);

    // ===FITUR 1: FTS5 full-text search START===
    await _createFtsSchema(db);
    // ===FITUR 1: FTS5 full-text search END===

    debugPrint('DB created OK');
  }

  // ===FITUR 1: FTS5 full-text search START===
  /// Membuat virtual table FTS5 + trigger sinkronisasi dengan tabel notes.
  /// FTS5 tersedia bawaan di SQLite (sqflite), tanpa dependensi pubspec baru.
  Future<void> _createFtsSchema(Database db) async {
    await db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts USING fts5(
        id UNINDEXED,
        title,
        plain_text
      )
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS notes_fts_insert AFTER INSERT ON notes
      BEGIN
        INSERT INTO notes_fts(id, title, plain_text)
        VALUES (new.id, new.title, new.plain_text);
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS notes_fts_update AFTER UPDATE ON notes
      BEGIN
        DELETE FROM notes_fts WHERE id = old.id;
        INSERT INTO notes_fts(id, title, plain_text)
        VALUES (new.id, new.title, new.plain_text);
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS notes_fts_delete AFTER DELETE ON notes
      BEGIN
        DELETE FROM notes_fts WHERE id = old.id;
      END
    ''');
  }

  /// Isi ulang indeks FTS dari data notes yang sudah ada (dipakai saat migrasi).
  Future<void> _backfillFts(Database db) async {
    await db.execute('DELETE FROM notes_fts');
    await db.execute('''
      INSERT INTO notes_fts(id, title, plain_text)
      SELECT id, title, plain_text FROM notes
    ''');
  }

  /// Bangun query FTS MATCH yang aman dari input pengguna.
  /// Setiap token dibungkus tanda kutip (frasa) lalu digabung dengan AND,
  /// dan tanda kutip dalam token di-escape agar tidak merusak sintaks.
  static String buildFtsQuery(String raw) {
    final tokens =
        raw.toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    return tokens
        .map((t) => '"${t.replaceAll('"', '""')}"')
        .join(' ');
  }

  /// Pencarian full-text memakai FTS5 MATCH + ranking bm25.
  /// Mengembalikan baris notes lengkap + kolom `snippet` (highlight) & `tag_ids`.
  Future<List<Map<String, dynamic>>> searchNotes(String query,
      {int limit = 100}) async {
    final db = await database;
    final match = buildFtsQuery(query);
    if (match.isEmpty) return [];
    final rows = await db.rawQuery('''
      SELECT n.*,
        snippet(notes_fts, 2, '\u0001', '\u0002', '...', 14) AS snippet,
        (SELECT GROUP_CONCAT(tag_id) FROM note_tags WHERE note_id = n.id)
          AS tag_ids
      FROM notes_fts
      JOIN notes n ON n.id = notes_fts.id
      WHERE notes_fts MATCH ?
        AND n.is_trashed = 0
        AND n.is_archived = 0
      ORDER BY bm25(notes_fts), n.updated_at DESC
      LIMIT ?
    ''', [match, limit]);
    return rows;
  }
  // ===FITUR 1: FTS5 full-text search END===

  Future<void> _createAttachmentsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS note_attachments (
        id TEXT PRIMARY KEY,
        note_id TEXT NOT NULL,
        type TEXT NOT NULL,
        path TEXT NOT NULL,
        mime_type TEXT,
        size_bytes INTEGER NOT NULL DEFAULT 0,
        duration_ms INTEGER,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (note_id) REFERENCES notes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_note_attachments_note ON note_attachments(note_id)');
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    if (oldV < 2) {
      await _createAttachmentsSchema(db);
    }
    if (oldV < 3) {
      await _ensureBgOpacityColumn(db);
    }
    // ===FITUR 1: FTS5 full-text search START===
    if (oldV < 4) {
      await _createFtsSchema(db);
      await _backfillFts(db);
    }
    // ===FITUR 1: FTS5 full-text search END===
  }

  /// Migrasi aman: pastikan kolom transparansi background catatan ada.
  /// DB lama bisa saja belum punya `bg_opacity`.
  Future<void> _ensureBgOpacityColumn(Database db) async {
    final cols = await db.rawQuery('PRAGMA table_info(notes)');
    final exists = cols.any((c) => c['name'] == 'bg_opacity');
    if (!exists) {
      await db.execute(
        'ALTER TABLE notes ADD COLUMN bg_opacity INTEGER NOT NULL DEFAULT 300',
      );
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<void> wipe() async {
    final db = await database;
    await db.delete('note_tags');
    await db.delete('note_attachments');
    await db.delete('notes');
    await db.delete('tags');
    await db.delete('notebooks');
  }

  Future<void> insertAttachment(Attachment attachment) async {
    final db = await database;
    await db.insert(
      'note_attachments',
      attachment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteAttachment(String id) async {
    final db = await database;
    await db.delete('note_attachments', where: 'id = ?', whereArgs: [id]);
  }

  Future<Note?> getNoteById(String id) async {
    final db = await database;
    final rows = await db.query(
      'notes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final tagRows = await db.query(
      'note_tags',
      columns: ['tag_id'],
      where: 'note_id = ?',
      whereArgs: [id],
    );
    final tags = tagRows.map((e) => e['tag_id'] as String).toList();
    return Note.fromMap(rows.first, tags: tags);
  }

  Future<List<Attachment>> getAttachmentsForNote(String noteId) async {
    final db = await database;
    final rows = await db.query(
      'note_attachments',
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'created_at ASC',
    );
    return rows.map(Attachment.fromMap).toList();
  }
}
