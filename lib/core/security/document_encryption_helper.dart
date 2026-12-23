import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import '../models/firestore_schema_models.dart';

class UnauthorizedDocumentAccessException implements Exception {
  final String message;
  const UnauthorizedDocumentAccessException(this.message);

  @override
  String toString() => 'UnauthorizedDocumentAccessException: $message';
}

/// Result of local AES-256-GCM encryption prior to Firebase Storage upload.
class EncryptedDocumentPayload {
  final Uint8List cipherBytes;
  final String ivBase64;
  final String macBase64;
  final String algorithm;
  final int keyVersion;
  final String originalFileName;
  final String contentType;

  const EncryptedDocumentPayload({
    required this.cipherBytes,
    required this.ivBase64,
    required this.macBase64,
    this.algorithm = 'AES-256-GCM',
    this.keyVersion = 1,
    required this.originalFileName,
    required this.contentType,
  });

  /// Builds the Firestore metadata pointer without exposing any public download URL.
  EncryptedDocumentRef toFirestoreRef(String storagePath) {
    return EncryptedDocumentRef(
      storagePath: storagePath,
      ivBase64: ivBase64,
      macBase64: macBase64,
      algorithm: algorithm,
      keyVersion: keyVersion,
      contentType: contentType,
      originalFileName: originalFileName,
      encryptedSizeBytes: cipherBytes.length,
      uploadedAt: DateTime.now().toUtc(),
    );
  }
}

/// Client-side AES-256-GCM encryption & Admin-only decryption layer for sensitive
/// compliance files (Driving Licence, Aadhaar, RC Book, Commercial Insurance, PUC).
///
/// Key provisioning:
/// Pass a 32-byte Base64-encoded key via `--dart-define=RIDEFLOW_DOC_AES_KEY_B64=<base64>`
/// or inject a key fetched from a secure runtime secret / KMS endpoint.
/// Never commit or hardcode production encryption keys in source code.
class DocumentEncryptionHelper {
  static const String _envKeyBase64 = String.fromEnvironment('RIDEFLOW_DOC_AES_KEY_B64', defaultValue: '');

  final AesGcm _aesGcm = AesGcm.with256bits();
  final SecretKey _secretKey;
  final int keyVersion;

  DocumentEncryptionHelper._(this._secretKey, {this.keyVersion = 1});

  /// Creates a helper from a Base64-encoded 256-bit (32-byte) key.
  factory DocumentEncryptionHelper.fromBase64Key(String base64Key, {int keyVersion = 1}) {
    final decoded = base64Decode(base64Key.trim());
    if (decoded.length != 32) {
      throw ArgumentError('AES-256-GCM requires a 32-byte (256-bit) key; received ${decoded.length} bytes.');
    }
    return DocumentEncryptionHelper._(SecretKey(decoded), keyVersion: keyVersion);
  }

  /// Creates a helper from `--dart-define=RIDEFLOW_DOC_AES_KEY_B64=...` or throws if unconfigured.
  factory DocumentEncryptionHelper.fromEnvironment({int keyVersion = 1}) {
    if (_envKeyBase64.isEmpty) {
      throw StateError(
        'Missing RIDEFLOW_DOC_AES_KEY_B64 dart-define. Provide a 32-byte Base64 AES-256 key at build/runtime.',
      );
    }
    return DocumentEncryptionHelper.fromBase64Key(_envKeyBase64, keyVersion: keyVersion);
  }

  /// Generates a cryptographically secure 256-bit Base64 key (for provisioning or unit tests).
  static String generateRandomKeyBase64() {
    final rng = Random.secure();
    final bytes = Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256)));
    return base64Encode(bytes);
  }

  /// Encrypts raw document bytes locally using AES-256-GCM with a fresh 96-bit random IV/nonce.
  Future<EncryptedDocumentPayload> encryptBytes(
    Uint8List plaintextBytes, {
    required String originalFileName,
    String contentType = 'image/jpeg',
    List<int>? associatedData,
  }) async {
    final nonce = _aesGcm.newNonce(); // 12 random bytes (96-bit GCM nonce)
    final secretBox = await _aesGcm.encrypt(
      plaintextBytes,
      secretKey: _secretKey,
      nonce: nonce,
      aad: associatedData ?? utf8.encode(originalFileName),
    );
    return EncryptedDocumentPayload(
      cipherBytes: Uint8List.fromList(secretBox.cipherText),
      ivBase64: base64Encode(secretBox.nonce),
      macBase64: base64Encode(secretBox.mac.bytes),
      algorithm: 'AES-256-GCM',
      keyVersion: keyVersion,
      originalFileName: originalFileName,
      contentType: contentType,
    );
  }

  /// Reads a local file from disk and encrypts it via AES-256-GCM before upload.
  Future<EncryptedDocumentPayload> encryptFile(
    File file, {
    String? originalFileName,
    String contentType = 'image/jpeg',
  }) async {
    final bytes = await file.readAsBytes();
    final resolvedName = originalFileName ?? file.uri.pathSegments.last;
    return encryptBytes(
      bytes,
      originalFileName: resolvedName,
      contentType: contentType,
    );
  }

  /// Admin-only decryption helper.
  /// Verifies [isAuthorizedAdmin] before decrypting and authenticating the GCM tag.
  Future<Uint8List> decryptBytes({
    required Uint8List cipherBytes,
    required String ivBase64,
    required String macBase64,
    required String originalFileName,
    required bool isAuthorizedAdmin,
    List<int>? associatedData,
  }) async {
    if (!isAuthorizedAdmin) {
      throw const UnauthorizedDocumentAccessException(
        'Only authorized Admins may decrypt compliance documents.',
      );
    }
    final nonce = base64Decode(ivBase64);
    final mac = Mac(base64Decode(macBase64));
    final secretBox = SecretBox(cipherBytes, nonce: nonce, mac: mac);
    final clear = await _aesGcm.decrypt(
      secretBox,
      secretKey: _secretKey,
      aad: associatedData ?? utf8.encode(originalFileName),
    );
    return Uint8List.fromList(clear);
  }

  /// Decrypts bytes downloaded from Firebase Storage using the Firestore [EncryptedDocumentRef].
  Future<Uint8List> decryptFromRef({
    required Uint8List encryptedStorageBytes,
    required EncryptedDocumentRef ref,
    required bool isAuthorizedAdmin,
  }) {
    return decryptBytes(
      cipherBytes: encryptedStorageBytes,
      ivBase64: ref.ivBase64,
      macBase64: ref.macBase64,
      originalFileName: ref.originalFileName,
      isAuthorizedAdmin: isAuthorizedAdmin,
    );
  }
}
