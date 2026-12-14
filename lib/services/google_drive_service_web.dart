// Web stub for GoogleDriveService
import 'package:flutter/foundation.dart';

class GoogleDriveService {
  static final GoogleDriveService _i = GoogleDriveService._();
  factory GoogleDriveService() => _i;
  GoogleDriveService._();

  GoogleSignInAccount? _currentUser;
  GoogleSignInAccount? get currentUser => _currentUser;
  bool get isSignedIn => false;

  Future<GoogleSignInAccount?> signIn() async => null;
  Future<void> signOut() async {}
  Future<GoogleSignInAccount?> signInSilently() async => null;

  Future<String?> uploadBackup({required String fileName, required Uint8List bytes}) async => null;
  Future<Uint8List?> downloadBackup({required String fileName}) async => null;
  Future<int> cleanupOldBackups({int keepLast = 5}) async => 0;
  Future<List<Map<String, dynamic>>> listBackups() async => [];
  Future<void> deleteBackup(String fileId) async {}
}

class GoogleSignInAccount {
  final String email;
  final String displayName;
  final String? photoUrl;
  
  GoogleSignInAccount({required this.email, required this.displayName, this.photoUrl});
}