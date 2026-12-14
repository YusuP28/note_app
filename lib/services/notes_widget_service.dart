// ===FITUR 2: Home screen widget (pinned notes) START===
import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/note.dart';

/// Mengelola widget layar depan: mengirim daftar catatan terbaru ke sisi
/// native (Kotlin) melalui MethodChannel + SharedPreferences.
class NotesWidgetService {
  static const MethodChannel _channel =
      MethodChannel('com.yusup28.note_app/widget');
  static const MethodChannel _actionChannel =
      MethodChannel('com.yusup28.note_app/widget_action');

  /// Perbarui widget dengan [notes] terbaru (dipanggil dari provider).
  Future<void> updateFromNotes(List<Note> notes, {int limit = 5}) async {
    final list = notes.take(limit).map(_toMap).toList();
    final raw = jsonEncode(list);
    try {
      await _channel.invokeMethod('updateNotes', {'notesJson': raw});
    } on PlatformException {
      // Channel belum siap — abaikan; widget tetap opsional.
    } on MissingPluginException {
      // Web/desktop tidak punya method channel — abaikan.
    }
  }

  /// Refresh widget secara manual (dipanggil dari UI)
  Future<void> refreshWidget() async {
    try {
      await _actionChannel.invokeMethod('refreshWidget');
    } on PlatformException {
      // Channel belum siap
    } on MissingPluginException {
      // Web/desktop
    }
  }

  /// Buka catatan dari widget tap (native -> Flutter)
  static Future<void> handleWidgetTap(String noteId) async {
    // This will be called from native via MethodChannel
    // The app needs to handle this when launched from widget
  }

  Map<String, dynamic> _toMap(Note n) {
    final plain = n.plainText;
    return {
      'id': n.id,
      'title': n.title,
      'plain_text':
          plain.length > 120 ? '${plain.substring(0, 120)}…' : plain,
    };
  }
}
// ===FITUR 2: Home screen widget (pinned notes) END===
