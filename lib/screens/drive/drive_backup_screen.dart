import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/note_provider.dart';
import '../../services/backup_service.dart'
    if (dart.library.html) 'services/backup_service_web.dart';
import '../../services/google_drive_service.dart'
    if (dart.library.html) 'services/google_drive_service_web.dart';
import '../../services/sync_service.dart'
    if (dart.library.html) 'services/sync_service_web.dart';

class DriveBackupScreen extends StatefulWidget {
  const DriveBackupScreen({super.key});

  @override
  State<DriveBackupScreen> createState() => _DriveBackupScreenState();
}

class _DriveBackupScreenState extends State<DriveBackupScreen> {
  final _drive = GoogleDriveService();
  final _sync = SyncService();
  bool _busy = false;
  String _status = '';
  SyncStatus _syncStatus = SyncStatus.idle;
  DateTime? _lastSyncTime;

  @override
  void initState() {
    super.initState();
    _drive.signInSilently().then((_) {
      if (mounted) setState(() {});
    });
    _loadSyncInfo();
  }

  Future<void> _loadSyncInfo() async {
    final enabled = await _sync.isEnabled();
    final time = await _sync.getLastSyncTime();
    if (mounted) {
      setState(() {
        _syncStatus = _sync.status;
        _lastSyncTime = time;
      });
    }
  }

  Future<void> _signIn() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = 'Login...';
    });
    try {
      final acc = await _drive.signIn();
      if (acc == null) {
        _show('Login dibatalkan atau gagal. Coba lagi atau cek koneksi.');
      } else {
        _show('Login OK: ${acc.email}');
        await _sync.setEnabled(true);
      }
    } catch (e) {
      _show('Login gagal: $e');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _status = '';
        });
    }
  }

  Future<void> _signOut() async {
    await _drive.signOut();
    await _sync.setEnabled(false);
    if (mounted) setState(() {});
    _show('Logout OK');
  }

  Future<void> _pushToDrive() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = 'Push ke Drive...';
    });
    try {
      final result = await _sync.pushToDrive();
      _show(result.message);
      await _loadSyncInfo();
    } catch (e) {
      _show('Push gagal: $e');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _status = '';
        });
    }
  }

  Future<void> _pullFromDrive() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = 'Pull dari Drive...';
    });
    try {
      final result = await _sync.pullFromDrive();
      _show(result.message);
      if (result.success) {
        await context.read<NoteProvider>().load();
      }
      await _loadSyncInfo();
    } catch (e) {
      _show('Pull gagal: $e');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _status = '';
        });
    }
  }

  Future<void> _fullSync() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = 'Sync...';
    });
    try {
      final result = await _sync.fullSync();
      _show(result.message);
      if (result.success) {
        await context.read<NoteProvider>().load();
      }
      await _loadSyncInfo();
    } catch (e) {
      _show('Sync gagal: $e');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _status = '';
        });
    }
  }

  Future<void> _listBackups() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = 'Ambil daftar backup...';
    });
    try {
      final list = await _drive.listBackups();
      if (list.isEmpty) {
        _show('Belum ada backup di Drive');
        return;
      }

      if (!mounted) return;
      final picked = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Pilih Backup',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              const Divider(height: 1),
              ...list.map((item) => ListTile(
                    leading: const Icon(Icons.cloud_download_outlined),
                    title: Text(item['name'] ?? 'unknown',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(item['modified'] ?? '',
                        style: const TextStyle(fontSize: 11)),
                    onTap: () => Navigator.pop(ctx, item),
                  )),
            ],
          ),
        ),
      );
      if (picked == null) return;

      if (!mounted) return;
      setState(() => _status = 'Download dari Drive...');
      final bytes = await _drive.downloadBackup(
        fileName: picked['name'] as String,
      );
      if (bytes == null) {
        _show('File tidak ditemukan');
        return;
      }

      if (!mounted) return;
      setState(() => _status = 'Restore data...');
      final tmpPath = await BackupService().writeTempBackup(
        bytes,
        fileName: picked['name'] as String?,
      );
      final count = await BackupService().importFromFile(tmpPath, merge: false);

      if (mounted) {
        await context.read<NoteProvider>().load();
      }
      _show('Restore OK: $count catatan');
    } catch (e) {
      _show('Restore gagal: $e');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _status = '';
        });
    }
  }

  Future<void> _exportLocal() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _status = 'Export lokal...';
    });
    try {
      final path = await BackupService().exportAll();
      _show('Backup lokal: $path');
    } catch (e) {
      _show('Export gagal: $e');
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _status = '';
        });
    }
  }

  void _show(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 3)),
    );
  }

  String _formatSyncTime(DateTime? time) {
    if (time == null) return 'Belum pernah sync';
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes} menit lalu';
    if (diff.inDays < 1) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  @override
  Widget build(BuildContext context) {
    final user = _drive.currentUser;
    final scheme = Theme.of(context).colorScheme;
    final isLoggedIn = user != null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Google Drive Sync'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Status akun
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                backgroundImage: user?.photoUrl != null
                    ? NetworkImage(user!.photoUrl!)
                    : null,
                child: user == null
                    ? Icon(Icons.person_outline,
                        color: scheme.onPrimaryContainer)
                    : null,
              ),
              title: Text(user?.displayName ?? 'Belum login'),
              subtitle: Text(user?.email ?? 'Tap untuk login Google'),
              trailing: user == null
                  ? FilledButton(
                      onPressed: _busy ? null : _signIn,
                      child: const Text('Login'))
                  : IconButton(
                      icon: const Icon(Icons.logout),
                      onPressed: _busy ? null : _signOut,
                    ),
            ),
          ),
          const SizedBox(height: 16),

          if (_status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(_status, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),

          const SizedBox(height: 8),

          // Info sync
          if (isLoggedIn)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _syncStatus == SyncStatus.success
                              ? Icons.check_circle
                              : _syncStatus == SyncStatus.error
                                  ? Icons.error
                                  : Icons.sync,
                          color: _syncStatus == SyncStatus.success
                              ? Colors.green
                              : _syncStatus == SyncStatus.error
                                  ? Colors.red
                                  : scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Status Sync: ${_syncStatus.name.toUpperCase()}',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Terakhir sync: ${_formatSyncTime(_lastSyncTime)}',
                      style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                    ),
                    if (_sync.lastError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Error: ${_sync.lastError}',
                        style: TextStyle(fontSize: 12, color: Colors.red),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Sync Actions
          if (isLoggedIn) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.sync, color: Colors.blue),
                title: const Text('Sync Otomatis (Bidirectional)'),
                subtitle: const Text('Push jika lokal baru, Pull jika Drive baru'),
                enabled: !_busy,
                onTap: _busy ? null : _fullSync,
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_upload_outlined),
                title: const Text('Push ke Drive (Upload)'),
                subtitle: const Text('Kirim backup lokal ke Google Drive'),
                enabled: !_busy,
                onTap: _busy ? null : _pushToDrive,
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('Pull dari Drive (Download)'),
                subtitle: const Text('Ambil backup terbaru dari Drive & merge'),
                enabled: !_busy,
                onTap: _busy ? null : _pullFromDrive,
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Local Backup
          Card(
            child: ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Export Backup Lokal (ZIP)'),
              subtitle: const Text('Simpan backup ke penyimpanan perangkat'),
              enabled: !_busy,
              onTap: _busy ? null : _exportLocal,
            ),
          ),

          // Restore from Drive (manual pick)
          if (isLoggedIn)
            Card(
              child: ListTile(
                leading: const Icon(Icons.restore_outlined),
                title: const Text('Restore dari Backup Tertentu'),
                subtitle: const Text('Pilih backup manual dari daftar Drive'),
                enabled: !_busy,
                onTap: _busy ? null : _listBackups,
              ),
            ),

          const SizedBox(height: 24),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Catatan: Sync menggunakan appDataFolder Google Drive (tersembunyi). '
              'Backup format v3 (ZIP: data.json + attachments/). '
              'Sync otomatis memutuskan arah berdasarkan timestamp.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
