// Web entry point - minimal initialization without Android-specific code
import 'package:flutter/material.dart';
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
import 'services/alarm_service.dart'
    if (dart.library.html) 'services/alarm_service_web.dart';
import 'services/auto_backup_service.dart'
    if (dart.library.html) 'services/auto_backup_service_web.dart';
import 'services/image_attachment_service.dart'
    if (dart.library.html) 'services/image_attachment_service_web.dart';
import 'services/notes_widget_service.dart';
import 'models/note.dart';
import 'themes/app_theme.dart';
import 'utils/locale_init.dart';
import 'widgets/global_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initLocale();
  await MigrationService().migrateIfNeeded();
  await BackupService().autoBackup();

  // PRELOAD settings & theme — cegah race condition
  final settings = SettingsProvider();
  await settings.load();
  final theme = ThemeProvider();
  await theme.load();

  // Siapkan auto-backup service — dijalankan setelah UI muncul
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    ImageAttachmentService().setUseOriginal(settings.useOriginalQuality);
    final gd = GoogleDriveService();
    await gd.signInSilently();
    await AutoBackupService().checkAndRun(settings);
  });

  runApp(NoteApp(settings: settings, theme: theme));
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
            builder: (context, child) => GlobalBackground(
              child: child ?? const SizedBox.shrink(),
            ),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}