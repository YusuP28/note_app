// Web stub for ImageAttachmentService
import 'package:flutter/foundation.dart';

class ImageAttachmentService {
  static final ImageAttachmentService _i = ImageAttachmentService._();
  factory ImageAttachmentService() => _i;
  ImageAttachmentService._();

  bool _useOriginal = false;

  void setUseOriginal(bool v) {
    _useOriginal = v;
    debugPrint('Use original quality: $v');
  }

  Future<List<String>> pickFromGallery() async => [];
  Future<String?> pickFromCamera() async => null;
  Future<void> deleteFile(String path) async {}
}