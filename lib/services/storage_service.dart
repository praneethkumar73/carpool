import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import '../core/errors/app_failure.dart';

class StorageService {
  StorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  Future<String> uploadProfilePhoto({
    required String uid,
    required File file,
  }) async {
    try {
      final ref = _storage.ref().child('public-profiles/$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
      final task = await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw AppFailure(e.message ?? 'Failed to upload profile photo', code: e.code);
    }
  }

  Future<String> uploadVehiclePhoto({
    required String uid,
    required String vehicleId,
    required File file,
  }) async {
    try {
      final ref = _storage.ref().child(
        'public-vehicles/$uid/${vehicleId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      final task = await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw AppFailure(e.message ?? 'Failed to upload vehicle photo', code: e.code);
    }
  }

  /// Stores sensitive KYC documents (Aadhaar/PAN/Driving Licence) under protected path
  /// accessible only to owner and server-verified admins.
  Future<String> uploadVerificationDocument({
    required String uid,
    required String docType, // 'government_id' | 'driving_licence' | 'vehicle_rc'
    required File file,
  }) async {
    try {
      final ext = file.path.toLowerCase().endsWith('.pdf') ? 'pdf' : 'jpg';
      final contentType = ext == 'pdf' ? 'application/pdf' : 'image/jpeg';
      final ref = _storage.ref().child(
        'private-verification/$uid/${docType}_${DateTime.now().millisecondsSinceEpoch}.$ext',
      );
      final task = await ref.putFile(
        file,
        SettableMetadata(contentType: contentType),
      );
      return task.ref.fullPath; // Store storage path, not public URL
    } on FirebaseException catch (e) {
      throw AppFailure(e.message ?? 'Document upload failed', code: e.code);
    }
  }

  Future<String> uploadChatImage({
    required String conversationId,
    required String senderId,
    required File file,
  }) async {
    try {
      final ref = _storage.ref().child(
        'chat-media/$conversationId/${senderId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      final task = await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw AppFailure(e.message ?? 'Failed to upload image', code: e.code);
    }
  }
}
