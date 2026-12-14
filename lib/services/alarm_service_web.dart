// Web stub for AlarmService
import 'package:flutter/foundation.dart';

class AlarmService {
  static final AlarmService _i = AlarmService._();
  factory AlarmService() => _i;
  AlarmService._();

  Future<bool> canScheduleExact() async => false;
  Future<bool> requestExactPermission() async => false;
  Future<bool> schedule({
    required String noteId,
    required String title,
    required String body,
    required DateTime when,
  }) async => false;
  Future<bool> cancel(String noteId) async => false;
  Future<bool> openChannelSettings({String? channelId}) async => false;
  Future<bool> testNow({String? title, String? body}) async => false;
}