import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// Client-side AES-256-GCM encryption/decryption for the custom `.rfdb` database format
/// and standalone encrypted `.enc` document blobs stored in Google Drive (`RideFlow_Data`).
///
/// Wire format:
///   `RFDB1|<base64_iv>|<base64_ciphertext_and_tag>`
/// where:
///   - `iv` is a fresh random 12-byte (96-bit) GCM nonce
///   - `ciphertext_and_tag` is `ciphertext || 16-byte GCM authentication tag`
class RfdbCrypto {
  static const String formatPrefix = 'RFDB1';
  static const int ivLengthBytes = 12;
  static const int tagLengthBytes = 16;

  final AesGcm _aesGcm = AesGcm.with256bits();
  final SecretKey _secretKey;

  RfdbCrypto._(this._secretKey);

  /// Creates an [RfdbCrypto] instance from a 32-byte key encoded as Base64 (44 chars) or Hex (64 chars).
  factory RfdbCrypto.fromKeyString(String rawKey) {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('RFDB encryption key is empty.');
    }
    final Uint8List keyBytes;
    if (RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(trimmed)) {
      keyBytes = Uint8List.fromList(
        List<int>.generate(32, (i) => int.parse(trimmed.substring(i * 2, i * 2 + 2), radix: 16)),
      );
    } else {
      keyBytes = Uint8List.fromList(base64Decode(trimmed));
    }
    if (keyBytes.length != 32) {
      throw ArgumentError('AES-256-GCM requires a 32-byte key; got ${keyBytes.length} bytes.');
    }
    return RfdbCrypto._(SecretKey(keyBytes));
  }

  /// Generates a cryptographically secure random 32-byte Base64 AES-256 key.
  static String generateRandomKeyBase64() {
    final rng = Random.secure();
    return base64Encode(List<int>.generate(32, (_) => rng.nextInt(256)));
  }

  /// Encrypts raw bytes into `RFDB1|<base64_iv>|<base64_ciphertext_and_tag>`.
  Future<String> encryptBytes(Uint8List plaintextBytes) async {
    final nonce = _aesGcm.newNonce(); // 12 random bytes
    final box = await _aesGcm.encrypt(
      plaintextBytes,
      secretKey: _secretKey,
      nonce: nonce,
    );
    final combined = Uint8List(box.cipherText.length + box.mac.bytes.length)
      ..setRange(0, box.cipherText.length, box.cipherText)
      ..setRange(box.cipherText.length, box.cipherText.length + box.mac.bytes.length, box.mac.bytes);

    return '$formatPrefix|${base64Encode(box.nonce)}|${base64Encode(combined)}';
  }

  /// Decrypts an `RFDB1|<base64_iv>|<base64_ciphertext_and_tag>` envelope back to raw bytes.
  Future<Uint8List> decryptBytes(String envelope) async {
    final parts = envelope.trim().split('|');
    if (parts.length != 3 || parts[0] != formatPrefix) {
      throw const FormatException('Invalid .rfdb envelope format (expected RFDB1|<iv>|<ciphertext_and_tag>).');
    }
    final iv = base64Decode(parts[1]);
    if (iv.length != ivLengthBytes) {
      throw FormatException('Invalid AES-256-GCM IV length: ${iv.length} bytes.');
    }
    final combined = base64Decode(parts[2]);
    if (combined.length < tagLengthBytes) {
      throw const FormatException('Corrupt .rfdb payload: shorter than 16-byte GCM auth tag.');
    }
    final splitAt = combined.length - tagLengthBytes;
    final cipherText = combined.sublist(0, splitAt);
    final macBytes = combined.sublist(splitAt);

    final box = SecretBox(cipherText, nonce: iv, mac: Mac(macBytes));
    final clear = await _aesGcm.decrypt(box, secretKey: _secretKey);
    return Uint8List.fromList(clear);
  }

  /// Encrypts a UTF-8 string (e.g., JSON database snapshot) into `RFDB1|...`.
  Future<String> encryptString(String plaintext) {
    return encryptBytes(Uint8List.fromList(utf8.encode(plaintext)));
  }

  /// Decrypts an `RFDB1|...` envelope back into a UTF-8 string.
  Future<String> decryptString(String envelope) async {
    final bytes = await decryptBytes(envelope);
    return utf8.decode(bytes);
  }
}

/// Salted PBKDF2-HMAC-SHA256 password hashing for local auth against `rideflow.rfdb`.
/// Never stores or compares plaintext passwords.
class PasswordHasher {
  static const int _iterations = 100000;
  static const int _bits = 256;
  static const int _saltBytes = 16;

  static Future<String> hashPassword(String password) async {
    final rng = Random.secure();
    final salt = List<int>.generate(_saltBytes, (_) => rng.nextInt(256));
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: _bits,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(password: password, nonce: salt);
    final hashBytes = await secretKey.extractBytes();
    return 'pbkdf2_sha256\$$_iterations\$${base64Encode(salt)}\$${base64Encode(hashBytes)}';
  }

  static Future<bool> verifyPassword(String password, String storedHash) async {
    final parts = storedHash.split('\$');
    if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations <= 0) return false;
    final salt = base64Decode(parts[2]);
    final expected = base64Decode(parts[3]);

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: expected.length * 8,
    );
    final derived = await pbkdf2.deriveKeyFromPassword(password: password, nonce: salt);
    final actual = await derived.extractBytes();
    if (actual.length != expected.length) return false;

    // Constant-time comparison
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual[i] ^ expected[i];
    }
    return diff == 0;
  }
}
