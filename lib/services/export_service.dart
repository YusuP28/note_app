import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/note.dart';

class ExportService {
  static final ExportService _i = ExportService._();
  factory ExportService() => _i;
  ExportService._();

  // ===FITUR 4: Export PDF catatan START===
  static const MethodChannel _exportChannel = MethodChannel('com.yusup28.note_app/export');

  /// Export note sebagai PDF lalu bagikan (PDF dirender native Android).
  Future<void> shareAsPdf(Note note) async {
    final dir = await getTemporaryDirectory();
    final safeTitle = _safeFileName(note.title.isEmpty ? 'catatan' : note.title);
    final path = '${dir.path}/$safeTitle.pdf';
    await _exportChannel.invokeMethod('writePdf', {
      'title': note.title,
      'body': note.plainText,
      'path': path,
    });
    await Share.shareXFiles(
      [XFile(path, mimeType: 'application/pdf')],
      subject: note.title,
    );
  }
  // ===FITUR 4: Export PDF catatan END===

  /// Export note sebagai .txt
  Future<File> writeTxt(Note note) async {
    final dir = await getTemporaryDirectory();
    final safeTitle = _safeFileName(note.title.isEmpty ? 'catatan' : note.title);
    final file = File('${dir.path}/$safeTitle.txt');
    final content = '${note.title}\n\n${note.plainText}';
    await file.writeAsString(content);
    return file;
  }

  /// Export note sebagai .md (markdown)
  Future<File> writeMarkdown(Note note) async {
    final dir = await getTemporaryDirectory();
    final safeTitle = _safeFileName(note.title.isEmpty ? 'catatan' : note.title);
    final file = File('${dir.path}/$safeTitle.md');
    final content = '# ${note.title}\n\n${note.plainText}';
    await file.writeAsString(content);
    return file;
  }

  /// Export note sebagai .html
  Future<File> writeHtml(Note note) async {
    final dir = await getTemporaryDirectory();
    final safeTitle = _safeFileName(note.title.isEmpty ? 'catatan' : note.title);
    final file = File('${dir.path}/$safeTitle.html');
    final content = _buildHtml(note);
    await file.writeAsString(content);
    return file;
  }

  /// Build HTML content dari Quill Delta JSON
  String _buildHtml(Note note) {
    final title = note.title.isEmpty ? 'Catatan' : note.title;
    final plainText = note.plainText;
    final deltaHtml = _deltaToHtml(note.content);

    return '''<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>$title</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            line-height: 1.6;
            max-width: 800px;
            margin: 0 auto;
            padding: 20px;
            color: #333;
        }
        h1 { color: #1a1a2e; border-bottom: 2px solid #6750A4; padding-bottom: 10px; }
        .meta { color: #666; font-size: 0.9em; margin-bottom: 20px; }
        .content { white-space: pre-wrap; }
        pre { background: #f5f5f5; padding: 12px; border-radius: 4px; overflow-x: auto; }
        code { background: #f5f5f5; padding: 2px 4px; border-radius: 3px; font-family: monospace; }
        blockquote { border-left: 4px solid #6750A4; padding-left: 16px; margin: 16px 0; color: #555; }
        ul, ol { padding-left: 24px; }
        img { max-width: 100%; height: auto; border-radius: 8px; }
        table { border-collapse: collapse; width: 100%; margin: 16px 0; }
        th, td { border: 1px solid #ddd; padding: 8px 12px; text-align: left; }
        th { background: #f5f5f5; }
    </style>
</head>
<body>
    <h1>$title</h1>
    <div class="meta">
        Dibuat: ${note.createdAt.toString().split('.')[0]}<br>
        Diubah: ${note.updatedAt.toString().split('.')[0]}
    </div>
    <div class="content">$deltaHtml</div>
</body>
</html>''';
  }

  /// Convert Quill Delta JSON to HTML (basic)
  String _deltaToHtml(String deltaJson) {
    try {
      final decoded = jsonDecode(deltaJson);
      if (decoded is Map && decoded['ops'] is List) {
        final ops = decoded['ops'] as List;
        final buffer = StringBuffer();
        for (final op in ops) {
          if (op is Map) {
            final insert = op['insert'];
            final attributes = op['attributes'] as Map?;
            
            if (insert is String) {
              String text = insert
                  .replaceAll('&', '&amp;')
                  .replaceAll('<', '&lt;')
                  .replaceAll('>', '&gt;')
                  .replaceAll('\n', '<br>');
              
              if (attributes != null) {
                if (attributes['bold'] == true) text = '<strong>$text</strong>';
                if (attributes['italic'] == true) text = '<em>$text</em>';
                if (attributes['underline'] == true) text = '<u>$text</u>';
                if (attributes['strike'] == true) text = '<del>$text</del>';
                if (attributes['link'] is String) {
                  text = '<a href="${attributes['link']}">$text</a>';
                }
                if (attributes['code'] == true) text = '<code>$text</code>';
                if (attributes['header'] is int) {
                  final h = attributes['header'];
                  text = '<h$h>$text</h$h>';
                }
                if (attributes['blockquote'] == true) text = '<blockquote>$text</blockquote>';
                if (attributes['list'] == 'bullet') text = '<li>$text</li>';
                if (attributes['list'] == 'ordered') text = '<li>$text</li>';
                if (attributes['list'] == 'checked') text = '<li><input type="checkbox" checked disabled> $text</li>';
                if (attributes['list'] == 'unchecked') text = '<li><input type="checkbox" disabled> $text</li>';
                if (attributes['color'] is String) {
                  text = '<span style="color: ${attributes['color']}">$text</span>';
                }
                if (attributes['background'] is String) {
                  text = '<span style="background-color: ${attributes['background']}">$text</span>';
                }
              }
              buffer.write(text);
            } else if (insert is Map) {
              // Embed (image, etc.)
              if (insert['image'] is String) {
                buffer.write('<img src="${insert['image']}" alt="Image">');
              }
            }
          }
        }
        return buffer.toString();
      }
    } catch (_) {}
    // Fallback: plain text
    return plainText.replaceAll('\n', '<br>');
  }

  /// Share note sebagai .txt ke app lain
  Future<void> shareAsTxt(Note note) async {
    final file = await writeTxt(note);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/plain')],
      subject: note.title,
      text: note.title,
    );
  }

  /// Share note sebagai .md ke app lain
  Future<void> shareAsMarkdown(Note note) async {
    final file = await writeMarkdown(note);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/markdown')],
      subject: note.title,
      text: note.title,
    );
  }

  /// Share note sebagai .html ke app lain
  Future<void> shareAsHtml(Note note) async {
    final file = await writeHtml(note);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/html')],
      subject: note.title,
      text: note.title,
    );
  }

  /// Share note sebagai PDF ke app lain
  Future<void> shareAsPdfFile(Note note) async {
    final dir = await getTemporaryDirectory();
    final safeTitle = _safeFileName(note.title.isEmpty ? 'catatan' : note.title);
    final path = '${dir.path}/$safeTitle.pdf';
    await _exportChannel.invokeMethod('writePdf', {
      'title': note.title,
      'body': note.plainText,
      'path': path,
    });
    await Share.shareXFiles(
      [XFile(path, mimeType: 'application/pdf')],
      subject: note.title,
    );
  }

  /// Share note sebagai teks (tanpa file)
  Future<void> shareAsText(Note note) async {
    final content = note.title.isEmpty
        ? note.plainText
        : '${note.title}\n\n${note.plainText}';
    await Share.share(content, subject: note.title);
  }

  String _safeFileName(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[^\w\s\-]'), '')
        .replaceAll(RegExp(r'\s+'), '_')
        .trim();
    return cleaned.length > 40 ? cleaned.substring(0, 40) : cleaned;
  }
}
