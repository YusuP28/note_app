import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'database_service.dart';
import 'google_drive_service.dart';
import 'backup_service.dart';
import '../models/note.dart';
import '../models/notebook.dart';
import '../models/tag.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  static const String _kLastSyncTime = 'sync_last_sync_time';
  static const String _kLastRemoteVersion = 'sync_last_remote_version';
  static const String _kSyncEnabled = 'sync_enabled';

  final GoogleDriveService _drive = GoogleDriveService();
  final BackupService _backup = BackupService();
  final DatabaseService _db = DatabaseService();

  /// Sync status untuk UI
  SyncStatus _status = SyncStatus.idle;
  String? _lastError;
  DateTime? _lastSyncTime;

  SyncStatus get status => _status;
  String? get lastError => _lastError;
  DateTime? get lastSyncTime => _lastSyncTime;

  /// Cek apakah sync aktif
  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kSyncEnabled) ?? false;
  }

  /// Aktifkan/nonaktifkan sync
  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSyncEnabled, enabled);
  }

  /// Ambil waktu sync terakhir
  Future<DateTime?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_kLastSyncTime);
    return ms != null ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }

  /// Simpan waktu sync
  Future<void> _saveSyncTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLastSyncTime, time.millisecondsSinceEpoch);
    _lastSyncTime = time;
  }

  /// Simpan versi remote terakhir
  Future<void> _saveRemoteVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastRemoteVersion, version);
  }

  /// Ambil versi remote terakhir
  Future<String?> getRemoteVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastRemoteVersion);
  }

  /// ===== SYNC BIDIRECTIONAL =====

  /// Push: kirim backup lokal ke Drive
  Future<SyncResult> pushToDrive() async {
    _setStatus(SyncStatus.pushing);
    try {
      final backupPath = await _backup.exportAll();
      final bytes = await _backup.readBytes(backupPath);
      final fileName = p.basename(backupPath);
      await _drive.uploadBackup(fileName: fileName, bytes: bytes);
      await _drive.cleanupOldBackups(keepLast: 7);

      await _saveSyncTime(DateTime.now());
      _setStatus(SyncStatus.success);
      return SyncResult.success('Backup berhasil di-push ke Drive');
    } catch (e) {
      _setStatus(SyncStatus.error, e.toString());
      return SyncResult.error('Push gagal: $e');
    }
  }

  /// Pull: ambil backup terbaru dari Drive dan restore
  Future<SyncResult> pullFromDrive() async {
    _setStatus(SyncStatus.pulling);
    try {
      // List backup di Drive
      final backups = await _drive.listBackups();
      if (backups.isEmpty) {
        _setStatus(SyncStatus.error, 'Tidak ada backup di Drive');
        return SyncResult.error('Tidak ada backup di Drive');
      }

      // Ambil yang paling baru
      backups.sort((a, b) {
        final ta = DateTime.tryParse(a['modified'] ?? '') ?? DateTime(1970);
        final tb = DateTime.tryParse(b['modified'] ?? '') ?? DateTime(1970);
        return tb.compareTo(ta);
      });

      final latest = backups.first;
      final fileName = latest['name'] as String;
      final bytes = await _drive.downloadBackup(fileName: fileName);

      if (bytes == null) {
        _setStatus(SyncStatus.error, 'Gagal download backup');
        return SyncResult.error('Gagal download backup');
      }

      // Restore
      final tempPath = await _backup.writeTempBackup(bytes, fileName: fileName);
      final imported = await _backup.importFromFile(tempPath, merge: true);

      await _saveSyncTime(DateTime.now());
      _setStatus(SyncStatus.success);
      return SyncResult.success('Pull berhasil: $imported catatan di-import');
    } catch (e) {
      _setStatus(SyncStatus.error, e.toString());
      return SyncResult.error('Pull gagal: $e');
    }
  }

  /// Full bidirectional sync: push lalu pull (atau pull lalu push)
  /// Strategi: gunakan timestamp untuk menentukan arah
  Future<SyncResult> fullSync() async {
    _setStatus(SyncStatus.syncing);
    try {
      // 1. Cek apakah sudah login
      final account = await _drive.signInSilently();
      if (account == null) {
        _setStatus(SyncStatus.error, 'Belum login Google');
        return SyncResult.error('Belum login Google');
      }

      // 2. Dapatkan backup terbaru di Drive
      final backups = await _drive.listBackups();
      final hasRemote = backups.isNotEmpty;

      // 3. Dapatkan timestamp lokal terakhir
      final localTime = await getLastSyncTime();

      // 4. Tentukan strategi
      if (!hasRemote) {
        // Drive kosong -> push
        return await pushToDrive();
      }

      final latestRemote = backups.first;
      final remoteTime = DateTime.tryParse(latestRemote['modified'] ?? '') ?? DateTime(1970);

      if (localTime == null || remoteTime.isAfter(localTime)) {
        // Remote lebih baru -> pull
        return await pullFromDrive();
      } else {
        // Lokal lebih baru -> push
        return await pushToDrive();
      }
    } catch (e) {
      _setStatus(SyncStatus.error, e.toString());
      return SyncResult.error('Sync gagal: $e');
    }
  }

  /// ===== DIFF SYNC (lebih advance) =====

  /// Hitung diff antara lokal dan remote
  Future<SyncDiff> computeDiff() async {
    // TODO: Implementasi diff level catatan (perubahan per item)
    // Untuk sekarang, return info dasar
    final localTime = await getLastSyncTime();
    final backups = await _drive.listBackups();
    DateTime? remoteTime;
    if (backups.isNotEmpty) {
      backups.sort((a, b) {
        final ta = DateTime.tryParse(a['modified'] ?? '') ?? DateTime(1970);
        final tb = DateTime.tryParse(b['modified'] ?? '') ?? DateTime(1970);
        return tb.compareTo(ta);
      });
      remoteTime = DateTime.tryParse(backups.first['modified'] ?? '');
    }

    return SyncDiff(
      localLastSync: localTime,
      remoteLastSync: remoteTime,
      hasLocalChanges: true, // TODO: track perubahan
      hasRemoteChanges: remoteTime != null && (localTime == null || remoteTime.isAfter(localTime)),
    );
  }

  void _setStatus(SyncStatus status, [String? error]) {
    _status = status;
    _lastError = error;
  }
}

/// Status sync
enum SyncStatus {
  idle,
  pushing,
  pulling,
  syncing,
  success,
  error,
}

/// Hasil operasi sync
class SyncResult {
  final bool success;
  final String message;

  SyncResult._({required this.success, required this.message});

  factory SyncResult.success(String message) => SyncResult._(success: true, message: message);
  factory SyncResult.error(String message) => SyncResult._(success: false, message: message);
}

/// Info diff untuk sync advance
class SyncDiff {
  final DateTime? localLastSync;
  final DateTime? remoteLastSync;
  final bool hasLocalChanges;
  final bool hasRemoteChanges;

  SyncDiff({
    required this.localLastSync,
    required this.remoteLastSync,
    required this.hasLocalChanges,
    required this.hasRemoteChanges,
  });

  String get recommendation {
    if (!hasRemoteChanges && !hasLocalChanges) return 'Tidak ada perubahan';
    if (hasRemoteChanges && !hasLocalChanges) return 'Pull dari Drive';
    if (!hasRemoteChanges && hasLocalChanges) return 'Push ke Drive';
    return 'Conflict - pilih arah manual';
  }
}