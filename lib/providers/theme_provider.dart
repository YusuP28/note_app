import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  @override
  void dispose() {
    _scheduleTimer?.cancel();
    super.dispose();
  }
  static const _kMode = 'theme_mode';
  static const _kColor = 'theme_color';
  static const _kScheduleEnabled = 'theme_schedule_enabled';
  static const _kDarkStart = 'theme_dark_start'; // jam mulai dark (0-23)
  static const _kDarkEnd = 'theme_dark_end';     // jam mulai light (0-23)

  ThemeMode _mode = ThemeMode.system;
  Color _seed = const Color(0xFF6750A4);
  
  // Scheduler
  bool _scheduleEnabled = false;
  int _darkStartHour = 19;  // 19:00 = 7 PM
  int _darkEndHour = 7;     // 07:00 = 7 AM
  Timer? _scheduleTimer;

  ThemeMode get mode => _mode;
  Color get seed => _seed;
  bool get isDark => _mode == ThemeMode.dark;
  bool get scheduleEnabled => _scheduleEnabled;
  int get darkStartHour => _darkStartHour;
  int get darkEndHour => _darkEndHour;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final modeStr = p.getString(_kMode);
    final colorVal = p.getInt(_kColor);
    _mode = switch (modeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    if (colorVal != null) {
      _seed = Color(colorVal);
    }
    _scheduleEnabled = p.getBool(_kScheduleEnabled) ?? false;
    _darkStartHour = p.getInt(_kDarkStart) ?? 19;
    _darkEndHour = p.getInt(_kDarkEnd) ?? 7;
    
    if (_scheduleEnabled) {
      _startScheduler();
    }
    notifyListeners();
  }

  Future<void> setMode(ThemeMode m) async {
    _mode = m;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kMode, m.name);
    notifyListeners();
  }

  Future<void> setSeed(Color c) async {
    _seed = c;
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kColor, c.value);
    notifyListeners();
  }

  /// Aktifkan/nonaktifkan scheduler tema otomatis
  Future<void> setScheduleEnabled(bool enabled) async {
    _scheduleEnabled = enabled;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kScheduleEnabled, enabled);
    if (enabled) {
      _startScheduler();
    } else {
      _stopScheduler();
    }
    notifyListeners();
  }

  /// Set jam mulai mode gelap (0-23)
  Future<void> setDarkStartHour(int hour) async {
    _darkStartHour = hour.clamp(0, 23);
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kDarkStart, _darkStartHour);
    if (_scheduleEnabled) _startScheduler();
    notifyListeners();
  }

  /// Set jam mulai mode terang (0-23)
  Future<void> setDarkEndHour(int hour) async {
    _darkEndHour = hour.clamp(0, 23);
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kDarkEnd, _darkEndHour);
    if (_scheduleEnabled) _startScheduler();
    notifyListeners();
  }

  void _startScheduler() {
    _stopScheduler();
    // Cek setiap menit
    _scheduleTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkAndApplySchedule();
    });
    // Jalankan sekali sekarang
    _checkAndApplySchedule();
  }

  void _stopScheduler() {
    _scheduleTimer?.cancel();
    _scheduleTimer = null;
  }

  void _checkAndApplySchedule() {
    final now = DateTime.now();
    final hour = now.hour;
    
    // Logika: dark mode dari darkStartHour sampai darkEndHour
    // Contoh: 19:00 - 07:00 = dark mode
    bool shouldBeDark;
    if (_darkStartHour > _darkEndHour) {
      // Melewati tengah malam (contoh: 19-7)
      shouldBeDark = hour >= _darkStartHour || hour < _darkEndHour;
    } else {
      // Sama hari (contoh: 7-19)
      shouldBeDark = hour >= _darkStartHour && hour < _darkEndHour;
    }
    
    final targetMode = shouldBeDark ? ThemeMode.dark : ThemeMode.light;
    if (_mode != targetMode) {
      _mode = targetMode;
      notifyListeners();
    }
  }

  /// Cek apakah sekarang seharusnya dark mode berdasarkan jadwal
  bool get shouldBeDarkNow {
    final now = DateTime.now();
    final hour = now.hour;
    if (_darkStartHour > _darkEndHour) {
      return hour >= _darkStartHour || hour < _darkEndHour;
    } else {
      return hour >= _darkStartHour && hour < _darkEndHour;
    }
  }

  String get scheduleDescription {
    if (!_scheduleEnabled) return 'Nonaktif';
    final start = _darkStartHour.toString().padLeft(2, '0') + ':00';
    final end = _darkEndHour.toString().padLeft(2, '0') + ':00';
    return 'Gelap $start – $end';
  }
}
