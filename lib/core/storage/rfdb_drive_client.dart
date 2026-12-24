import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'rfdb_crypto.dart';
import 'rfdb_database.dart';

/// Runtime configuration for connecting to `rideflow.rfdb` in Google Drive
/// via the RideFlow Google Apps Script Web App.
///
/// Provide values via `--dart-define`:
///   `--dart-define=RFDB_WEB_APP_URL=https://script.google.com/macros/s/.../exec`
///   `--dart-define=BACKUP_ENCRYPTION_KEY=<32-byte-base64-key>`
///   `--dart-define=RFDB_APP_SECRET=<shared-secret>`
/// Never hardcode secrets or encryption keys in source control.
class RfdbConfig {
  static const String defaultFileName = 'rideflow.rfdb';

  final String webAppUrl;
  final String encryptionKey;
  final String appSecret;
  final String dbFileName;

  const RfdbConfig({
    required this.webAppUrl,
    required this.encryptionKey,
    required this.appSecret,
    this.dbFileName = defaultFileName,
  });

  bool get hasWebAppUrl => webAppUrl.trim().isNotEmpty;
  bool get hasEncryptionKey => encryptionKey.trim().isNotEmpty;
  bool get hasAppSecret => appSecret.trim().isNotEmpty;
  bool get isConfigured => hasWebAppUrl && hasEncryptionKey;

  factory RfdbConfig.fromEnvironment() {
    const url = String.fromEnvironment('RFDB_WEB_APP_URL', defaultValue: '');
    const key1 = String.fromEnvironment('BACKUP_ENCRYPTION_KEY', defaultValue: '');
    const key2 = String.fromEnvironment('RFDB_ENCRYPTION_KEY', defaultValue: '');
    const secret = String.fromEnvironment('RFDB_APP_SECRET', defaultValue: '');
    return RfdbConfig(
      webAppUrl: url,
      encryptionKey: key1.isNotEmpty ? key1 : key2,
      appSecret: secret,
    );
  }
}

class RfdbConflictException implements Exception {
  final int serverRev;
  final String message;
  const RfdbConflictException(this.serverRev, [this.message = 'Optimistic concurrency conflict after max retries.']);

  @override
  String toString() => 'RfdbConflictException(serverRev: $serverRev): $message';
}

class RfdbTransportException implements Exception {
  final String message;
  final int? statusCode;
  const RfdbTransportException(this.message, {this.statusCode});

  @override
  String toString() => 'RfdbTransportException(${statusCode ?? 'net'}): $message';
}

/// Snapshot returned after reading or mutating `rideflow.rfdb`.
class RfdbSnapshot {
  final int rev;
  final RfdbDatabase database;
  final DateTime fetchedAt;

  const RfdbSnapshot({
    required this.rev,
    required this.database,
    required this.fetchedAt,
  });
}

/// Result of dispatching a 6-digit Email OTP from `reneu.ev@gmail.com` via Apps Script MailApp.
class EmailOtpSendResult {
  final bool ok;
  final String email;
  final String from;
  final int expiresInSeconds;
  final int? retryAfterSeconds;
  final String? error;

  const EmailOtpSendResult({
    required this.ok,
    required this.email,
    this.from = 'reneu.ev@gmail.com',
    this.expiresInSeconds = 600,
    this.retryAfterSeconds,
    this.error,
  });
}

/// Result of verifying a 6-digit Email OTP against the Apps Script OTP cache.
class EmailOtpVerifyResult {
  final bool ok;
  final bool verified;
  final String email;
  final int? remainingAttempts;
  final String? error;

  const EmailOtpVerifyResult({
    required this.ok,
    required this.verified,
    required this.email,
    this.remainingAttempts,
    this.error,
  });
}

/// Direct Google Drive encrypted `.rfdb` client over Google Apps Script Web App.
///
/// Features:
/// - AES-256-GCM local encryption (`RFDB1|<base64_iv>|<base64_ciphertext_and_tag>`)
/// - Automatic HTTP 302 redirect handling for Apps Script `POST` endpoints
/// - Optimistic concurrency control (`expectedRev`) with automatic 3x conflict retry
/// - Lightweight in-memory cache + manual `refresh()` so UI rebuilds never re-fetch Drive
/// - Separate AES-256-GCM encrypted `.enc` document file save/get for KYC & vehicle docs
/// - Clear `debugPrint` diagnostics (never prints encryption key or app secret values)
class RfdbDriveClient {
  final RfdbConfig config;
  final RfdbCrypto _crypto;
  final http.Client _http;
  final int maxConflictRetries;

  RfdbSnapshot? _cache;

  RfdbDriveClient({
    required this.config,
    http.Client? httpClient,
    this.maxConflictRetries = 3,
  })  : _crypto = RfdbCrypto.fromKeyString(config.encryptionKey),
        _http = httpClient ?? http.Client() {
    debugPrint(
      '[RFDB] Client initialized: webAppUrlConfigured=${config.hasWebAppUrl}, '
      'encryptionKeyConfigured=${config.hasEncryptionKey}, '
      'appSecretConfigured=${config.hasAppSecret}, '
      'dbFileName=${config.dbFileName}',
    );
  }

  RfdbSnapshot? get cachedSnapshot => _cache;
  int get cachedRev => _cache?.rev ?? 0;

  void clearCache() {
    _cache = null;
  }

  /// Sends HTTP POST with `Content-Type: application/json` and follows Google Apps Script
  /// 302 echo redirects (`POST` -> `Location` -> `GET`) reliably on all Flutter platforms.
  Future<Map<String, dynamic>> _postJson(Map<String, dynamic> payload) async {
    final action = (payload['action'] ?? 'unknown').toString();
    final uri = Uri.parse(config.webAppUrl.trim());
    final req = http.Request('POST', uri)
      ..followRedirects = false
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json, text/plain;q=0.9'
      ..body = jsonEncode(payload);

    final streamed = await _http.send(req).timeout(const Duration(seconds: 25));
    var response = await http.Response.fromStream(streamed);
    final initialStatus = response.statusCode;

    // Follow Google Apps Script 302 redirect chain using GET
    var hops = 0;
    while (const {301, 302, 303, 307, 308}.contains(response.statusCode) && hops < 5) {
      final location = response.headers['location'];
      if (location == null || location.isEmpty) break;
      final nextUri = uri.resolve(location);
      final getReq = http.Request('GET', nextUri)
        ..followRedirects = false
        ..headers['Accept'] = 'application/json, text/plain;q=0.9';
      final nextStreamed = await _http.send(getReq).timeout(const Duration(seconds: 25));
      response = await http.Response.fromStream(nextStreamed);
      hops++;
    }

    final trimmedBody = response.body.trim();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugPrint('[RFDB] action=$action HTTP=$initialStatus->${response.statusCode} (hops=$hops) ERROR=non-2xx');
      throw RfdbTransportException(
        'Apps Script HTTP ${response.statusCode}: ${trimmedBody.substring(0, trimmedBody.length.clamp(0, 240))}',
        statusCode: response.statusCode,
      );
    }

    if (trimmedBody.startsWith('<!DOCTYPE') || trimmedBody.startsWith('<html') || trimmedBody.startsWith('<HTML')) {
      debugPrint('[RFDB] action=$action HTTP=$initialStatus->${response.statusCode} (hops=$hops) ERROR=HTML_RESPONSE');
      throw RfdbTransportException(
        'Apps Script returned HTML instead of JSON (check Web App deployment access = "Anyone").',
        statusCode: response.statusCode,
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmedBody);
    } catch (e) {
      debugPrint('[RFDB] action=$action HTTP=$initialStatus->${response.statusCode} ERROR=INVALID_JSON');
      throw RfdbTransportException(
        'Apps Script returned invalid JSON: ${trimmedBody.substring(0, trimmedBody.length.clamp(0, 200))}',
        statusCode: response.statusCode,
      );
    }

    final map = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{'ok': true, 'data': decoded};
    debugPrint(
      '[RFDB] action=$action HTTP=$initialStatus->${response.statusCode} (hops=$hops) '
      'ok=${map['ok']} rev=${map['rev']} error=${map['error'] ?? 'none'}',
    );
    return map;
  }

  /// Reads `rideflow.rfdb` from Drive (or returns the lightweight in-memory cache unless [forceRefresh] is true).
  Future<RfdbSnapshot> readDatabase({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) {
      return _cache!;
    }

    final resp = await _postJson({
      'action': 'read',
      'secret': config.appSecret,
      'fileName': config.dbFileName,
    });

    if (resp['ok'] != true) {
      throw RfdbTransportException('Failed to read ${config.dbFileName}: ${resp['error'] ?? resp}');
    }

    final rev = (resp['rev'] as num?)?.toInt() ?? 0;
    final rawContent = (resp['content'] as String?)?.trim() ?? '';
    final db = rawContent.isEmpty ? RfdbDatabase.empty() : await _decryptDatabase(rawContent);

    _cache = RfdbSnapshot(rev: rev, database: db, fetchedAt: DateTime.now().toUtc());
    return _cache!;
  }

  /// Forces a fresh read from Google Drive, bypassing the in-memory cache.
  Future<RfdbSnapshot> refresh() => readDatabase(forceRefresh: true);

  /// Atomically mutates `rideflow.rfdb` with optimistic concurrency retry.
  ///
  /// When [forceRefreshBeforeWrite] is `true` (used for duplicate-sensitive writes like
  /// user registration), fetches the latest encrypted `rideflow.rfdb` before running [mutator].
  ///
  /// On `CONFLICT`, decrypts the server's returned latest `content`, re-applies [mutator]
  /// on top of the latest database state, re-encrypts as `RFDB1|...`, and retries up to
  /// [maxConflictRetries] (default 3) times. If [mutator] throws (e.g., `DuplicateEmailException`
  /// or `DuplicatePhoneException`), the write is aborted immediately without incrementing `rev`.
  Future<RfdbSnapshot> mutate(
    RfdbDatabase Function(RfdbDatabase current) mutator, {
    bool forceRefreshBeforeWrite = false,
  }) async {
    var snapshot = (forceRefreshBeforeWrite || _cache == null)
        ? await readDatabase(forceRefresh: forceRefreshBeforeWrite)
        : _cache!;

    for (var attempt = 0; attempt <= maxConflictRetries; attempt++) {
      final expectedRev = snapshot.rev;
      final mutated = mutator(snapshot.database).copyWith(
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );
      final encryptedContent = await _crypto.encryptString(mutated.toJsonString());

      final resp = await _postJson({
        'action': 'write',
        'secret': config.appSecret,
        'fileName': config.dbFileName,
        'expectedRev': expectedRev,
        'content': encryptedContent,
      });

      if (resp['ok'] == true) {
        final newRev = (resp['rev'] as num?)?.toInt() ?? (expectedRev + 1);
        _cache = RfdbSnapshot(rev: newRev, database: mutated, fetchedAt: DateTime.now().toUtc());
        return _cache!;
      }

      final errorCode = (resp['error'] ?? '').toString().toUpperCase();
      if (errorCode == 'CONFLICT') {
        final serverRev = (resp['rev'] as num?)?.toInt() ?? expectedRev;
        final serverContent = (resp['content'] as String?)?.trim() ?? '';
        debugPrint('[RFDB] write CONFLICT on expectedRev=$expectedRev (serverRev=$serverRev), retry ${attempt + 1}/$maxConflictRetries');
        final latestDb = serverContent.isEmpty
            ? RfdbDatabase.empty()
            : await _decryptDatabase(serverContent);

        snapshot = RfdbSnapshot(rev: serverRev, database: latestDb, fetchedAt: DateTime.now().toUtc());
        _cache = snapshot;

        if (attempt == maxConflictRetries) {
          throw RfdbConflictException(
            serverRev,
            'Write to ${config.dbFileName} conflicted $maxConflictRetries times (latest rev: $serverRev).',
          );
        }
        continue;
      }

      throw RfdbTransportException('Write to ${config.dbFileName} failed: ${resp['error'] ?? resp}');
    }

    throw RfdbConflictException(snapshot.rev);
  }

  /// Encrypts a sensitive document (Driving Licence, Aadhaar, RC, Insurance, PUC) locally
  /// using AES-256-GCM (`RFDB1|...`) and uploads it as a standalone `.enc` file in `RideFlow_Data`.
  Future<String> saveEncryptedDocument({
    required String fileName,
    required Uint8List rawBytes,
  }) async {
    final safeName = fileName.endsWith('.enc') ? fileName : '$fileName.enc';
    final encryptedEnvelope = await _crypto.encryptBytes(rawBytes);
    final contentBase64 = base64Encode(utf8.encode(encryptedEnvelope));

    final resp = await _postJson({
      'action': 'save',
      'secret': config.appSecret,
      'fileName': safeName,
      'content': contentBase64,
    });

    if (resp['ok'] != true) {
      throw RfdbTransportException('Failed to save encrypted document $safeName: ${resp['error'] ?? resp}');
    }
    return safeName;
  }

  /// Fetches a standalone encrypted `.enc` document from `RideFlow_Data` and decrypts it locally.
  Future<Uint8List> getEncryptedDocument({required String fileName}) async {
    final resp = await _postJson({
      'action': 'get',
      'secret': config.appSecret,
      'fileName': fileName,
    });

    if (resp['ok'] == false) {
      throw RfdbTransportException('Failed to fetch encrypted document $fileName: ${resp['error'] ?? resp}');
    }

    final rawContent = (resp['content'] ?? resp['data'] ?? '').toString().trim();
    if (rawContent.isEmpty) {
      throw RfdbTransportException('Empty content returned for encrypted document $fileName.');
    }

    // Support both Base64-wrapped RFDB1 envelope and direct RFDB1 envelope
    final envelope = rawContent.startsWith('${RfdbCrypto.formatPrefix}|')
        ? rawContent
        : utf8.decode(base64Decode(rawContent));
    return _crypto.decryptBytes(envelope);
  }

  /// Dispatches a 6-digit verification OTP email directly from `reneu.ev@gmail.com`
  /// via our Google Apps Script Web App (`MailApp.sendEmail`).
  Future<EmailOtpSendResult> sendEmailOtp({
    required String email,
    String? fullName,
    String purpose = 'verification',
  }) async {
    final resp = await _postJson({
      'action': 'send_email_otp',
      'secret': config.appSecret,
      'email': email,
      if (fullName != null && fullName.trim().isNotEmpty) 'fullName': fullName.trim(),
      'purpose': purpose,
    });

    if (resp['ok'] == true) {
      return EmailOtpSendResult(
        ok: true,
        email: (resp['email'] ?? email).toString(),
        from: (resp['from'] ?? 'reneu.ev@gmail.com').toString(),
        expiresInSeconds: (resp['expiresInSeconds'] as num?)?.toInt() ?? 600,
      );
    }

    final rawError = (resp['error'] ?? '').toString();
    final msg = rawError == 'Invalid action'
        ? 'Email OTP endpoint is not deployed yet on Apps Script. Update Code.gs with scripts/apps_script_rfdb.gs and deploy a New Version.'
        : (resp['message'] ?? resp['error'] ?? 'Could not send OTP email from reneu.ev@gmail.com.').toString();

    return EmailOtpSendResult(
      ok: false,
      email: email,
      retryAfterSeconds: (resp['retryAfterSeconds'] as num?)?.toInt(),
      error: msg,
    );
  }

  /// Verifies a 6-digit Email OTP against the Apps Script Web App cache.
  Future<EmailOtpVerifyResult> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final resp = await _postJson({
      'action': 'verify_email_otp',
      'secret': config.appSecret,
      'email': email,
      'otp': otp,
    });

    if (resp['ok'] == true && resp['verified'] == true) {
      return EmailOtpVerifyResult(
        ok: true,
        verified: true,
        email: (resp['email'] ?? email).toString(),
      );
    }

    final rawError = (resp['error'] ?? '').toString();
    final msg = rawError == 'Invalid action'
        ? 'Email OTP endpoint is not deployed yet on Apps Script. Update Code.gs with scripts/apps_script_rfdb.gs and deploy a New Version.'
        : (resp['message'] ?? resp['error'] ?? 'Invalid or expired OTP. Please try again.').toString();

    return EmailOtpVerifyResult(
      ok: false,
      verified: false,
      email: email,
      remainingAttempts: (resp['remainingAttempts'] as num?)?.toInt(),
      error: msg,
    );
  }

  /// Lists files currently stored in Google Drive (`RideFlow_Data`).
  Future<List<Map<String, dynamic>>> listFiles() async {
    final resp = await _postJson({
      'action': 'list',
      'secret': config.appSecret,
    });
    final rawFiles = resp['files'] ?? resp['data'];
    if (rawFiles is! List) return const [];
    return rawFiles
        .map((e) => e is Map ? Map<String, dynamic>.from(e) : {'name': e.toString()})
        .toList();
  }

  Future<RfdbDatabase> _decryptDatabase(String encryptedContent) async {
    final plaintextJson = await _crypto.decryptString(encryptedContent);
    return RfdbDatabase.fromJsonString(plaintextJson);
  }

  void dispose() {
    _http.close();
  }
}
