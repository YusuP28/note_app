// Web stub for QuillImageService
import 'package:flutter/foundation.dart';
import 'package:flutter_quill/flutter_quill.dart';

class QuillImageService {
  static final QuillImageService _i = QuillImageService._();
  factory QuillImageService() => _i;
  QuillImageService._();

  bool _useOriginal = false;

  void setUseOriginal(bool v) => _useOriginal = v;

  Future<void> insertFromGallery(QuillController controller) async {}
  Future<void> insertFromCamera(QuillController controller) async {}
}