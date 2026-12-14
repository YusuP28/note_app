import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/attachment.dart';
import '../../models/note.dart';
import '../../services/attachment_service.dart';
import '../../providers/note_provider.dart';
import '../image_thumbnail.dart';

/// Widget untuk menampilkan dan mengelola lampiran catatan
class AttachmentList extends StatefulWidget {
  final Note note;
  final bool readOnly;
  final Function()? onChanged;

  const AttachmentList({
    super.key,
    required this.note,
    this.readOnly = false,
    this.onChanged,
  });

  @override
  State<AttachmentList> createState() => _AttachmentListState();
}

class _AttachmentListState extends State<AttachmentList> {
  final AttachmentService _attachmentService = AttachmentService();
  List<Attachment> _attachments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAttachments();
  }

  Future<void> _loadAttachments() async {
    try {
      final attachments =
          await _attachmentService.getAttachmentsForNote(widget.note.id);
      if (mounted) {
        setState(() {
          _attachments = attachments;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _deleteAttachment(Attachment attachment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Lampiran?'),
        content: Text('Hapus "${_getFileName(attachment.path)}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _attachmentService.deleteAttachment(attachment.id);
        setState(() => _attachments.remove(attachment));
        widget.onChanged?.call();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Lampiran dihapus')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal hapus: $e')),
          );
        }
      }
    }
  }

  String _getFileName(String path) => path.split('/').last;

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_attachments.isEmpty) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Icon(Icons.attach_file, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(
                'Lampiran (${_attachments.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: isDark
                ? scheme.surfaceContainerHighest.withOpacity(0.5)
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _attachments.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: scheme.outlineVariant,
              indent: 56,
              endIndent: 16,
            ),
            itemBuilder: (_, i) {
              final att = _attachments[i];
              final isImage = att.type == Attachment.typeImage;
              final isVideo = att.type == Attachment.typeVideo;
              final isAudio = att.type == Attachment.typeAudio;

              return ListTile(
                leading: _buildThumbnail(att, isImage, isVideo, isAudio, scheme),
                title: Text(
                  _getFileName(att.path),
                  style: const TextStyle(fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${_formatSize(att.sizeBytes)} • ${_getTypeLabel(att.type)}',
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
                trailing: widget.readOnly
                    ? null
                    : IconButton(
                        icon: Icon(Icons.delete_outline,
                            size: 20, color: scheme.error),
                        onPressed: () => _deleteAttachment(att),
                        tooltip: 'Hapus lampiran',
                      ),
                onTap: () => _openAttachment(att),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildThumbnail(Attachment att, bool isImage, bool isVideo, bool isAudio, ColorScheme scheme) {
    if (isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 48,
          height: 48,
          child: ImageThumbnail(path: att.path, fit: BoxFit.cover),
        ),
      );
    }

    IconData icon;
    Color color;
    if (isVideo) {
      icon = Icons.videocam_outlined;
      color = Colors.purple;
    } else if (isAudio) {
      icon = Icons.audiotrack_outlined;
      color = Colors.orange;
    } else {
      icon = Icons.insert_drive_file_outlined;
      color = scheme.onSurfaceVariant;
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }

  String _getTypeLabel(String type) {
    switch (type) {
      case Attachment.typeImage:
        return 'Gambar';
      case Attachment.typeVideo:
        return 'Video';
      case Attachment.typeAudio:
        return 'Audio';
      case Attachment.typeDrawing:
        return 'Gambar Tangan';
      default:
        return 'File';
    }
  }

  void _openAttachment(Attachment att) {
    // TODO: Buka file dengan aplikasi default (butuh package open_filex atau url_launcher)
    // Untuk sekarang, tampilkan info
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Lampiran',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              _infoRow('Nama', _getFileName(att.path)),
              _infoRow('Tipe', _getTypeLabel(att.type)),
              _infoRow('Ukuran', _formatSize(att.sizeBytes)),
              _infoRow('Dibuat', att.createdAt.toString().split('.')[0]),
              if (!widget.readOnly)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Hapus'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _deleteAttachment(att);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 60,
            child: Text(label,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}