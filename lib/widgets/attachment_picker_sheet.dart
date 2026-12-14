import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

/// Pilih sumber lampiran: galeri, kamera, atau file
Future<AttachmentPickerResult?> showAttachmentPickerSheet(
    BuildContext context) async {
  return showModalBottomSheet<AttachmentPickerResult>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tambah Lampiran',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _buildOption(
              ctx,
              icon: Icons.photo_library_outlined,
              title: 'Dari Galeri',
              subtitle: 'Pilih gambar/video (multi-select)',
              onTap: () => Navigator.pop(ctx, AttachmentPickerResult.gallery()),
            ),
            _buildOption(
              ctx,
              icon: Icons.camera_alt_outlined,
              title: 'Dari Kamera',
              subtitle: 'Ambil foto/video langsung',
              onTap: () => Navigator.pop(ctx, AttachmentPickerResult.camera()),
            ),
            _buildOption(
              ctx,
              icon: Icons.insert_drive_file_outlined,
              title: 'Dari File',
              subtitle: 'Pilih dokumen/PDF/file lain',
              onTap: () => Navigator.pop(ctx, AttachmentPickerResult.file()),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

Widget _buildOption(BuildContext ctx,
    {required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap}) {
  return ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    onTap: onTap,
    dense: true,
  );
}

/// Hasil pemilihan sumber lampiran
class AttachmentPickerResult {
  final AttachmentSource source;
  final List<PlatformFile>? files;

  const AttachmentPickerResult._({
    required this.source,
    this.files,
  });

  factory AttachmentPickerResult.gallery() =>
      const AttachmentPickerResult._(source: AttachmentSource.gallery);

  factory AttachmentPickerResult.camera() =>
      const AttachmentPickerResult._(source: AttachmentSource.camera);

  factory AttachmentPickerResult.file(List<PlatformFile> files) =>
      AttachmentPickerResult._(source: AttachmentSource.file, files: files);
}

enum AttachmentSource { gallery, camera, file }