// Web stub for SyncService
import 'package:flutter/foundation.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  SyncStatus _status = SyncStatus.idle;
  String? _lastError;
  DateTime? _lastSyncTime;

  SyncStatus get status => _status;
  String? get lastError => _lastError;
  DateTime? get lastSyncTime => _lastSyncTime;

  Future<bool> isEnabled() async => false;
  Future<void> setEnabled(bool enabled) async {}
  Future<DateTime?> getLastSyncTime() async => null;
  Future<String?> getRemoteVersion() async => null;
  Future<SyncResult> pushToDrive() async => SyncResult.error('Not supported on web');
  Future<SyncResult> pullFromDrive() async => SyncResult.error('Not supported on web');
  Future<SyncResult> fullSync() async => SyncResult.error('Not supported on web');
  Future<SyncDiff> computeDiff() async => SyncDiff(
    localLastSync: null,
    remoteLastSync: null,
    hasLocalChanges: false,
    hasRemoteChanges: false,
  );
}

enum SyncStatus { idle, pushing, pulling, syncing, success, error }

class SyncResult {
  final bool success;
  final String message;
  SyncResult._({required this.success, required this.message});
  factory SyncResult.success(String message) => SyncResult._(success: true, message: message);
  factory SyncResult.error(String message) => SyncResult._(success: false, message: message);
}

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
  String get recommendation => 'Not supported on web';
}