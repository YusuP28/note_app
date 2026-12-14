// Web stub for BackupService - backup functionality not available on web
import 'dart:typed_data';

class BackupService {
  static const int _backupVersion = 3;

  Future<String> exportAll() async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<void> autoBackup() async {
    // No-op on web
  }

  Future<String> _resolveBaseDir() async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<bool> _ensureWritable(dynamic dir) async => false;

  Future<String> _exportTo(String targetPath) async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<void> _rotate(dynamic dir) async {}

  Future<Uint8List> readBytes(String path) async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<String> writeTempBackup(Uint8List bytes, {String? fileName}) async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<int> importFromFile(String path, {bool merge = true}) async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<Map<String, dynamic>> _readBackup(dynamic file, String attachmentsRoot) async {
    throw UnsupportedError('Backup not supported on web');
  }

  Future<bool> _isZip(dynamic file) async => false;

  Future<void> _copyAttachments(dynamic source, dynamic target) async {}

  dynamic _exportNote(dynamic row, String attachmentsRoot) => row;

  dynamic _importNote(dynamic note, String attachmentsRoot) => note;

  dynamic _exportAttachment(dynamic row, String attachmentsRoot) => row;

  dynamic _importAttachment(dynamic row, String attachmentsRoot) => row;

  String? _toRelativeMedia(String? value, String attachmentsRoot) => value;

  String? _toAbsoluteMedia(String? value, String attachmentsRoot) => value;

  String? _mapAttachmentList(String? value, String? Function(String) transform) => value;

  String _rewriteContent(String? content, String? Function(String) transform) => content ?? '';

  dynamic _mapEmbeds(dynamic node, String? Function(String) transform) => node;
}