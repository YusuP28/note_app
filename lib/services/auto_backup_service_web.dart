// Web stub for AutoBackupService
import 'package:flutter/foundation.dart';

import '../providers/settings_provider.dart';

class AutoBackupService {
  static final AutoBackupService _i = AutoBackupService._();
  factory AutoBackupService() => _i;
  AutoBackupService._();

  Future<bool> checkAndRun(SettingsProvider settings) async {
    return false;
  }
}