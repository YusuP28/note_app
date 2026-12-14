// Web stub for AlarmService
import 'package:flutter/foundation.dart';

class AlarmService {
  static final AlarmService _i = AlarmService._();
  factory AlarmService() => _i;
  AlarmService._();

  Future<bool> testNow() async => false;
  Future<void> schedule({required String noteId, required String title, required String body, required DateTime when}) async {}
  Future<void> cancel(String noteId) async {}
}