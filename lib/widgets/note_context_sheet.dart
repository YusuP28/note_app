import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/note.dart';
import '../providers/note_provider.dart';
import '../services/export_service.dart';
import '../services/lock_guard.dart';
import '../screens/notes/edit_screen.dart';

/// Tampilkan bottom sheet opsi untuk catatan.
/// Return aksi yang dipilih (String) atau null.
Future<String?> showNoteContextSheet(BuildContext context, Note note) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Judul catatan
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Icon(Icons.note_outlined,
                    color: Theme.of(ctx).colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    note.isLocked
                        ? 'Catatan terkunci'
                        : (note.title.isEmpty ? 'Tanpa Judul' : note.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Aksi: Buka & Edit
          _tile(ctx, Icons.edit_outlined, 'Buka & Edit', 'open'),
          // Aksi: Mode Baca
          _tile(ctx, Icons.menu_book_outlined, 'Mode Baca', 'read'),
          // Aksi: Pin/Unpin
          _tile(
            ctx,
            note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
            note.isPinned ? 'Lepas Sematan' : 'Sematkan',
            'pin',
          ),
          // Aksi: Arsip
          _tile(ctx, Icons.archive_outlined, 'Arsipkan', 'archive'),
          // Aksi: Kunci / Buka Kunci
          _tile(
            ctx,
            note.isLocked ? Icons.lock_open : Icons.lock_outline,
            note.isLocked ? 'Buka Kunci' : 'Kunci Catatan',
            'lock',
          ),
          const Divider(height: 1),
          // Aksi: Bagikan (sub-menu)
          _tile(ctx, Icons.share_outlined, 'Bagikan...', 'share'),
          // Aksi: Salin ke clipboard
          _tile(ctx, Icons.copy_all_outlined, 'Salin Teks', 'copy'),
          // Aksi: Info
          _tile(ctx, Icons.info_outline, 'Info', 'info'),
          // Aksi: Hapus
          _tile(ctx, Icons.delete_outline, 'Pindah ke Sampah', 'trash',
              color: Theme.of(ctx).colorScheme.error),

          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Widget _tile(BuildContext ctx, IconData icon, String label, String action,
    {Color? color}) {
  return ListTile(
    leading: Icon(icon, color: color),
    title: Text(label, style: TextStyle(color: color)),
    onTap: () => Navigator.pop(ctx, action),
  );
}

/// Handle aksi dari context sheet.
Future<void> handleNoteAction(
  BuildContext context,
  Note note,
  String action,
) async {
  final provider = context.read<NoteProvider>();

  switch (action) {
    case 'read':
      if (!await assertUnlocked(context, note)) return;
      if (!context.mounted) return;
      try {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EditScreen(note: note, readOnly: true),
          ),
        );
      } catch (e) {
        debugPrint('context read error: $e');
      }
      break;

    case 'open':
      if (!await assertUnlocked(context, note)) return;
      if (!context.mounted) return;
      try {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => EditScreen(note: note)),
        );
      } catch (e) {
        debugPrint('context open error: $e');
      }
      break;

    case 'pin':
      try {
        if (!context.mounted) return;
        await provider.togglePin(note);
        _snack(context, note.isPinned ? 'Disematkan' : 'Lepas sematan');
      } catch (e) {
        debugPrint('context pin error: $e');
      }
      break;

    case 'share':
      if (!await assertUnlocked(context, note)) return;
      try {
        await _showShareMenu(context, note);
      } catch (e) {
        debugPrint('context share error: $e');
      }
      break;

    case 'archive':
      try {
        await provider.archive(note, true);
        if (context.mounted) _snack(context, 'Diarsipkan');
      } catch (e) {
        debugPrint('context archive error: $e');
      }
      break;

    case 'lock':
      try {
        await toggleNoteLock(context, note);
      } catch (e) {
        debugPrint('context lock error: $e');
      }
      break;

    // ===FITUR 4: Export PDF catatan START===
    case 'export_pdf':
      if (!await assertUnlocked(context, note)) return;
      try {
        await ExportService().shareAsPdf(note);
      } catch (e) {
        debugPrint('context export_pdf error: $e');
      }
      break;
    // ===FITUR 4: Export PDF catatan END===

    case 'share_txt':
      if (!await assertUnlocked(context, note)) return;
      try {
        await ExportService().shareAsTxt(note);
      } catch (e) {
        debugPrint('context share_txt error: $e');
      }
      break;

    case 'share_text':
      if (!await assertUnlocked(context, note)) return;
      try {
        await ExportService().shareAsText(note);
      } catch (e) {
        debugPrint('context share_text error: $e');
      }
      break;

    case 'copy':
      if (!await assertUnlocked(context, note)) return;
      try {
        final content = note.title.isEmpty
            ? note.plainText
            : '${note.title}\n\n${note.plainText}';
        await Clipboard.setData(ClipboardData(text: content));
        if (context.mounted) _snack(context, 'Teks disalin ke clipboard');
      } catch (e) {
        debugPrint('context copy error: $e');
      }
      break;

    case 'info':
      if (!await assertUnlocked(context, note)) return;
      if (!context.mounted) return;
      try {
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Info Catatan'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow('ID', note.id.substring(0, 8)),
                _infoRow('Dibuat', _fmt(note.createdAt)),
                _infoRow('Diubah', _fmt(note.updatedAt)),
                _infoRow('Notebook', note.notebookId?.substring(0, 8) ?? '-'),
                _infoRow('Tag', '${note.tagIds.length}'),
                _infoRow('Gambar', '${note.attachments.length}'),
                _infoRow('Panjang', '${note.plainText.length} char'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      } catch (e) {
        debugPrint('context info error: $e');
      }
      break;

    case 'trash':
      try {
        await provider.trash(note);
        if (context.mounted) _snack(context, 'Dipindah ke sampah');
      } catch (e) {
        debugPrint('context trash error: $e');
      }
      break;
  }
}

/// Show share format menu
Future<void> _showShareMenu(BuildContext context, Note note) async {
  final export = ExportService();
  final scheme = Theme.of(context).colorScheme;
  
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Bagikan Catatan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.description_outlined, color: scheme.primary),
            title: const Text('Teks (.txt)'),
            subtitle: const Text('File teks biasa'),
            onTap: () => Navigator.pop(ctx, 'txt'),
          ),
          ListTile(
            leading: Icon(Icons.code_outlined, color: scheme.primary),
            title: const Text('Markdown (.md)'),
            subtitle: const Text('Format Markdown dengan header'),
            onTap: () => Navigator.pop(ctx, 'md'),
          ),
          ListTile(
            leading: Icon(Icons.web_outlined, color: scheme.primary),
            title: const Text('HTML (.html)'),
            subtitle: const Text('File HTML dengan styling'),
            onTap: () => Navigator.pop(ctx, 'html'),
          ),
          ListTile(
            leading: Icon(Icons.picture_as_pdf_outlined, color: scheme.primary),
            title: const Text('PDF (.pdf)'),
            subtitle: const Text('File PDF (butuh native Android)'),
            onTap: () => Navigator.pop(ctx, 'pdf'),
          ),
          ListTile(
            leading: Icon(Icons.content_copy_outlined, color: scheme.primary),
            title: const Text('Salin ke Clipboard'),
            subtitle: const Text('Teks biasa tanpa file'),
            onTap: () => Navigator.pop(ctx, 'clipboard'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  
  if (action == null) return;
  
  try {
    switch (action) {
      case 'txt':
        await export.shareAsTxt(note);
        break;
      case 'md':
        await export.shareAsMarkdown(note);
        break;
      case 'html':
        await export.shareAsHtml(note);
        break;
      case 'pdf':
        await export.shareAsPdfFile(note);
        break;
      case 'clipboard':
        final content = note.title.isEmpty
            ? note.plainText
            : '${note.title}\n\n${note.plainText}';
        await Clipboard.setData(ClipboardData(text: content));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tersalin ke clipboard'), duration: Duration(seconds: 1)),
          );
        }
        break;
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal bagikan: $e')),
      );
    }
  }
}

Widget _infoRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 80,
              child: Text('$label',
                  style: const TextStyle(fontSize: 12, color: Colors.grey))),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );

String _fmt(DateTime t) {
  return '${t.day}/${t.month}/${t.year} ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
}

void _snack(BuildContext ctx, String msg) {
  ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
  );
}
