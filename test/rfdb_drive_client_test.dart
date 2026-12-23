import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:carpool/core/storage/rfdb_crypto.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/core/storage/rfdb_drive_client.dart';

void main() {
  group('RfdbCrypto (RFDB1 AES-256-GCM) & PasswordHasher', () {
    test('encrypts and decrypts RFDB1|<iv>|<ciphertext_and_tag> format accurately', () async {
      final key = RfdbCrypto.generateRandomKeyBase64();
      final crypto = RfdbCrypto.fromKeyString(key);

      final db = RfdbDatabase.empty().copyWith(
        users: const [
          {'userId': 'u_1', 'email': 'reneu.ev@gmail.com', 'role': 'admin'},
        ],
      );

      final envelope = await crypto.encryptString(db.toJsonString());
      expect(envelope.startsWith('RFDB1|'), isTrue);
      expect(envelope.split('|').length, 3);

      final decryptedJson = await crypto.decryptString(envelope);
      final parsed = RfdbDatabase.fromJsonString(decryptedJson);
      expect(parsed.version, 1);
      expect(parsed.users.length, 1);
      expect(parsed.users.first['email'], 'reneu.ev@gmail.com');

      // Tampering with ciphertext must fail GCM tag authentication
      final parts = envelope.split('|');
      final combined = base64Decode(parts[2]);
      combined[0] ^= 0xFF;
      final tampered = '${parts[0]}|${parts[1]}|${base64Encode(combined)}';
      await expectLater(() => crypto.decryptString(tampered), throwsA(anything));
    });

    test('PasswordHasher hashes with PBKDF2-SHA256 and never stores plaintext', () async {
      final hash = await PasswordHasher.hashPassword('MySecretPass!2026');
      expect(hash.startsWith('pbkdf2_sha256\$'), isTrue);
      expect(hash.contains('MySecretPass!2026'), isFalse);
      expect(await PasswordHasher.verifyPassword('MySecretPass!2026', hash), isTrue);
      expect(await PasswordHasher.verifyPassword('WrongPassword', hash), isFalse);
    });
  });

  group('RfdbDriveClient (302 redirects, caching, optimistic concurrency retry & .enc docs)', () {
    test('handles 302 redirect, caches reads, retries on CONFLICT, and saves/gets .enc docs', () async {
      final key = RfdbCrypto.generateRandomKeyBase64();
      final serverCrypto = RfdbCrypto.fromKeyString(key);

      var serverRev = 1;
      var serverDb = RfdbDatabase.empty().copyWith(
        users: const [
          {'userId': 'u_existing', 'email': 'existing@rideflow.in', 'role': 'passenger'},
        ],
      );
      var serverContent = await serverCrypto.encryptString(serverDb.toJsonString());
      final savedDocs = <String, String>{};
      var readCount = 0;
      var simulatedConflictOnce = true;

      final mockHttp = MockClient((req) async {
        // Simulate Google Apps Script 302 echo redirect on first POST!
        if (req.method == 'POST' && req.url.path.endsWith('/exec')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final action = body['action'] as String;

          if (action == 'read') {
            readCount++;
            final payload = jsonEncode({
              'ok': true,
              'rev': serverRev,
              'fileName': 'rideflow.rfdb',
              'content': serverContent,
            });
            return http.Response('', 302, headers: {
              'location': 'https://script.googleusercontent.com/echo?body=${Uri.encodeComponent(payload)}',
            });
          }

          if (action == 'write') {
            final expectedRev = body['expectedRev'] as int;
            // Force one concurrent write on the server before accepting!
            if (simulatedConflictOnce) {
              simulatedConflictOnce = false;
              serverRev += 1;
              serverDb = serverDb.copyWith(
                drivers: const [
                  {'driverId': 'drv_concurrent', 'approvalStatus': 'approved'},
                ],
              );
              serverContent = await serverCrypto.encryptString(serverDb.toJsonString());
              return http.Response(
                jsonEncode({
                  'ok': false,
                  'error': 'CONFLICT',
                  'rev': serverRev,
                  'content': serverContent,
                }),
                200,
              );
            }

            if (expectedRev != serverRev) {
              return http.Response(
                jsonEncode({'ok': false, 'error': 'CONFLICT', 'rev': serverRev, 'content': serverContent}),
                200,
              );
            }
            serverRev += 1;
            serverContent = body['content'] as String;
            serverDb = RfdbDatabase.fromJsonString(await serverCrypto.decryptString(serverContent));
            return http.Response(jsonEncode({'ok': true, 'rev': serverRev}), 200);
          }

          if (action == 'save') {
            savedDocs[body['fileName'] as String] = body['content'] as String;
            return http.Response(jsonEncode({'ok': true, 'fileName': body['fileName']}), 200);
          }

          if (action == 'get') {
            return http.Response(
              jsonEncode({'ok': true, 'content': savedDocs[body['fileName'] as String]}),
              200,
            );
          }
        }

        if (req.method == 'GET' && req.url.host == 'script.googleusercontent.com') {
          return http.Response(req.url.queryParameters['body']!, 200);
        }

        return http.Response('Not found', 404);
      });

      final client = RfdbDriveClient(
        config: RfdbConfig(
          webAppUrl: 'https://script.google.com/macros/s/test/exec',
          encryptionKey: key,
          appSecret: 'test-secret',
        ),
        httpClient: mockHttp,
      );

      // 1. Read follows 302 redirect and caches result
      final snap1 = await client.readDatabase();
      expect(snap1.rev, 1);
      expect(snap1.database.users.length, 1);
      expect(readCount, 1);

      // Second read hits in-memory cache (no network call)
      await client.readDatabase();
      expect(readCount, 1);

      // Manual refresh hits network again
      await client.refresh();
      expect(readCount, 2);

      // 2. Mutate hits simulated CONFLICT -> decrypts latest (including drv_concurrent!), re-applies mutator, succeeds!
      final snapAfter = await client.mutate((db) {
        return db.copyWith(
          vehicles: RfdbDatabase.upsertById(db.vehicles, 'vehicleId', {'vehicleId': 'veh_1', 'make': 'Tata Motors'}),
        );
      });
      expect(snapAfter.rev, 3);
      expect(snapAfter.database.drivers.any((d) => d['driverId'] == 'drv_concurrent'), isTrue);
      expect(snapAfter.database.vehicles.any((v) => v['vehicleId'] == 'veh_1'), isTrue);

      // 3. Separate encrypted .enc document upload & decrypt round-trip
      final dlBytes = Uint8List.fromList(utf8.encode('DRIVING_LICENCE_IMAGE_BYTES'));
      final storedName = await client.saveEncryptedDocument(fileName: 'doc_license_drv_1.enc', rawBytes: dlBytes);
      expect(storedName, 'doc_license_drv_1.enc');
      expect(savedDocs['doc_license_drv_1.enc'], isNotNull);
      final decryptedBytes = await client.getEncryptedDocument(fileName: storedName);
      expect(decryptedBytes, equals(dlBytes));
    });
  });
}
