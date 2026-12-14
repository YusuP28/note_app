import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import 'providers/note_provider.dart';
import 'providers/notebook_provider.dart';
import 'providers/tag_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/settings_provider.dart';
import 'services/google_drive_service.dart'
    if (dart.library.html) 'services/google_drive_service_web.dart';
import 'screens/notes/home_screen.dart';
import 'screens/notes/edit_screen.dart';
import 'screens/alarm/alarm_page_screen.dart';
import 'services/migration_service.dart';
import 'services/backup_service.dart'
    if (dart.library.html) 'services/backup_service_web.dart';
import 'services/alarm_service.dart';
import 'services/auto_backup_service.dart'
    if (dart.library.html) 'services/auto_backup_service_web.dart';
import 'services/image_attachment_service.dart';
import 'services/notes_widget_service.dart';
import 'models/note.dart';
import 'themes/app_theme.dart';
import 'utils/locale_init.dart';
import 'widgets/global_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Request POST_NOTIFICATIONS (Android 13+) + SCHEDULE_EXACT_ALARM
  await _requestPermissions();

  await initLocale();
  await MigrationService().migrateIfNeeded();
  await BackupService().autoBackup();

  // PRELOAD settings & theme — cegah race condition
  final settings = SettingsProvider();
  await settings.load();
  final theme = ThemeProvider();
  await theme.load();

  // Setup widget action channel listener
  _setupWidgetActionChannel();

  // Siapkan auto-backup service — dijalankan setelah UI muncul
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    ImageAttachmentService().setUseOriginal(settings.useOriginalQuality);
    final gd = GoogleDriveService();
    await gd.signInSilently();
    await AutoBackupService().checkAndRun(settings);
  });

  runApp(NoteApp(settings: settings, theme: theme));
}

/// Setup method channel untuk aksi widget (tap buka catatan, refresh)
void _setupWidgetActionChannel() {
  const channel = MethodChannel('com.yusup28.note_app/widget_action');
  channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'openNote':
        final noteId = call.arguments['noteId'] as String?;
        if (noteId != null) {
          _LauncherState.pendingWidgetNoteId = noteId;
        }
        break;
      case 'refreshWidget':
        // Trigger widget update
        break;
    }
  });
}

/// Request permission runtime: notifikasi (Android 13+) + alarm exact
Future<void> _requestPermissions() async {
  try {
    // POST_NOTIFICATIONS (Android 13+)
    if (!await Permission.notification.isGranted) {
      await Permission.notification.request();
    }
    // SCHEDULE_EXACT_ALARM (Android 12+) — harus lewat intent khusus
    if (!await Permission.scheduleExactAlarm.isGranted) {
      await Permission.scheduleExactAlarm.request();
    }
  } catch (e) {
    debugPrint('permission request error: $e');
  }
}

class NoteApp extends StatelessWidget {
  final SettingsProvider settings;
  final ThemeProvider theme;

  const NoteApp({super.key, required this.settings, required this.theme});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => NoteProvider()),
        ChangeNotifierProvider(create: (_) => NotebookProvider()),
        ChangeNotifierProvider(create: (_) => TagProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, t, _) {
          return MaterialApp(
            title: 'Catatanku',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(t.seed),
            darkTheme: AppTheme.dark(t.seed),
            themeMode: t.mode,
            // Background global di belakang seluruh route.
            builder: (context, child) => GlobalBackground(
              child: child ?? const SizedBox.shrink(),
            ),
            home: const _Launcher(),
          );
        },
      ),
    );
  }
}

class _Launcher extends StatefulWidget {
  const _Launcher();

  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  static const _alarmChannel = MethodChannel('note_app/alarm_page');
  static String? pendingWidgetNoteId;
  bool _isAlarm = false;
  bool _checked = false;
  String? _widgetNoteId;
  bool _handledWidgetNote = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checked) {
      _checked = true;
      _check();
    }
    // Handle pending widget noteId from native
    if (!_handledWidgetNote && pendingWidgetNoteId != null) {
      _handledWidgetNote = true;
      _widgetNoteId = pendingWidgetNoteId;
      pendingWidgetNoteId = null;
      // Navigate after frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _widgetNoteId != null) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => EditScreen(
              note: Note(
                id: _widgetNoteId!,
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            )),
          );
          _widgetNoteId = null;
        }
      });
    }
  }

  Future<void> _check() async {
    try {
      final noteId = await _alarmChannel.invokeMethod<String>('getNoteId');
      if ((noteId != null && noteId.isNotEmpty) && mounted) {
        setState(() => _isAlarm = true);
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    
    return _isAlarm ? const AlarmPageScreen() : const HomeScreen();
  }
}
