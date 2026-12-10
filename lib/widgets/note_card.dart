import 'dart:io';
import 'package:flutter/material.dart';
import '../models/note.dart';
import '../utils/date_utils.dart';
import '../themes/neumo.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool gridMode;
  final bool selected;
  final bool selectionMode;
  // ===FITUR 1: FTS5 full-text search START===
  /// Cuplikan hasil pencarian FTS5. Marker \u0001 ... \u0002 menandai
  /// bagian teks yang cocok dan akan di-highlight.
  final String? snippet;
  // ===FITUR 1: FTS5 full-text search END===

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.onLongPress,
    this.gridMode = false,
    this.selected = false,
    this.selectionMode = false,
    // ===FITUR 1: FTS5 full-text search START===
    this.snippet,
    // ===FITUR 1: FTS5 full-text search END===
  });

  // ===FITUR 1: FTS5 full-text search START===
  /// Ubah cuplikan FTS5 (dengan marker \u0001/\u0002) menjadi TextSpan ber-highlight.
  static TextSpan buildSnippetSpan(
    String raw, {
    required TextStyle base,
    required Color highlight,
  }) {
    final spans = <TextSpan>[];
    final buf = StringBuffer();
    var inMatch = false;
    void flush() {
      if (buf.isEmpty) return;
      spans.add(TextSpan(
        text: buf.toString(),
        style: inMatch
            ? base.copyWith(
                color: highlight,
                fontWeight: FontWeight.w700,
                backgroundColor: highlight.withOpacity(0.14),
              )
            : base,
      ));
      buf.clear();
    }

    for (final ch in raw.split('')) {
      if (ch == '\u0001') {
        flush();
        inMatch = true;
      } else if (ch == '\u0002') {
        flush();
        inMatch = false;
      } else {
        buf.write(ch);
      }
    }
    flush();
    return TextSpan(children: spans, style: base);
  }
  // ===FITUR 1: FTS5 full-text search END===

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = note.color != null ? Color(note.color!) : scheme.surfaceContainerLow;
    final maskedTitle = note.isLocked
        ? 'Catatan terkunci'
        : (note.title.isEmpty ? 'Tanpa Judul' : note.title);

    return Card(
      color: bg,
      elevation: selected ? 2 : 6,
      shadowColor: Neumo.shadowDark(context),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: scheme.primary.withOpacity(selected ? 1.0 : 0.0),
          width: selected ? 2.5 : 0,
        ),
      ),
      margin: EdgeInsets.symmetric(
        vertical: gridMode ? 2 : 4,
        horizontal: gridMode ? 2 : 8,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          children: [
            // Background image — tetap tampil walau catatan terkunci,
            // hanya teks judul/isi yang disamarkan.
            if (note.bgImagePath != null &&
                note.bgImagePath!.isNotEmpty)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Opacity(
                    opacity: note.bgOpacity,
                    child: Image.file(
                      File(note.bgImagePath!),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      cacheWidth: gridMode ? 400 : 800,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
                  ),
                ),
              ),
            // Content
            Padding(
          padding: EdgeInsets.all(gridMode ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (note.isPinned)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(Icons.push_pin, size: 14, color: scheme.primary),
                    ),
                  Expanded(
                    child: Text(
                      maskedTitle,
                      maxLines: gridMode ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: gridMode ? 13 : 15,
                      ),
                    ),
                  ),
                  if (note.isLocked)
                    Icon(Icons.lock_outline, size: 14, color: scheme.primary),
                  if (selectionMode)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Icon(
                        selected ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 18,
                        color: selected ? scheme.primary : scheme.outline,
                      ),
                    ),
                ],
              ),
              if (!note.isLocked && note.plainText.isNotEmpty) ...[
                const SizedBox(height: 4),
                Builder(builder: (_) {
                  // ===FITUR 1: FTS5 full-text search START===
                  final baseStyle = TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: gridMode ? 11 : 13,
                    height: 1.3,
                  );
                  final snip = snippet;
                  if (snip != null && snip.isNotEmpty) {
                    return RichText(
                      maxLines: gridMode ? 3 : 3,
                      overflow: TextOverflow.ellipsis,
                      text: buildSnippetSpan(
                        snip,
                        base: baseStyle,
                        highlight: scheme.primary,
                      ),
                    );
                  }
                  // ===FITUR 1: FTS5 full-text search END===
                  return Text(
                    note.plainText,
                    maxLines: gridMode ? 3 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: baseStyle,
                  );
                }),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    AppDate.short(note.updatedAt),
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                  ),
                  const Spacer(),
                  if (note.reminderAt != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(Icons.alarm,
                          size: 13,
                          color: note.reminderAt!.isBefore(DateTime.now())
                              ? scheme.error
                              : scheme.primary),
                    ),
                  if (note.tagIds.isNotEmpty)
                    Icon(Icons.label_outline, size: 12, color: scheme.onSurfaceVariant),
                ],
              ),
            ],
          ),
        ),
          ],
        ),
      ),
    );
  }
}
