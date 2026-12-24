import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/rfdb_backend_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/core/storage/rfdb_crypto.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/core/storage/rfdb_drive_client.dart';

void main() {
  group('Email OTP verification via Apps Script MailApp (reneu.ev@gmail.com)', () {
    test('dispatches 6-digit OTP from reneu.ev@gmail.com, rejects wrong OTP, and marks emailVerified in rideflow.rfdb', () async {
      final key = RfdbCrypto.generateRandomKeyBase64();
      final crypto = RfdbCrypto.fromKeyString(key);

      var serverRev = 1;
      var serverDb = RfdbDatabase.empty().copyWith(
        users: const [
          {
            'userId': 'u_101',
            'fullName': 'Aarav Sharma',
            'email': 'aarav@rideflow.in',
            'phone': '+919876543210',
            'role': 'passenger',
            'emailVerified': false,
            'phoneVerified': false,
          },
        ],
      );
      var encryptedContent = await crypto.encryptString(serverDb.toJsonString());
      final activeOtps = <String, String>{};
      String? lastPurpose;

      final mockHttp = MockClient((req) async {
        if (req.method == 'POST' && req.url.path.endsWith('/exec')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final action = body['action'] as String;

          if (action == 'send_email_otp') {
            final email = (body['email'] as String).toLowerCase();
            lastPurpose = body['purpose'] as String?;
            activeOtps[email] = '739204';
            final payload = jsonEncode({
              'ok': true,
              'email': email,
              'from': 'reneu.ev@gmail.com',
              'purpose': lastPurpose ?? 'verification',
              'expiresInSeconds': 600,
            });
            // Simulate Apps Script 302 redirect!
            return http.Response('', 302, headers: {
              'location': 'https://script.googleusercontent.com/echo?body=${Uri.encodeComponent(payload)}',
            });
          }

          if (action == 'verify_email_otp') {
            final email = (body['email'] as String).toLowerCase();
            final otp = body['otp'] as String;
            if (activeOtps[email] != otp) {
              return http.Response(
                jsonEncode({
                  'ok': false,
                  'error': 'OTP_INVALID',
                  'message': 'Incorrect 6-digit OTP. 4 attempt(s) remaining.',
                  'remainingAttempts': 4,
                }),
                200,
              );
            }
            activeOtps.remove(email);
            return http.Response(
              jsonEncode({'ok': true, 'verified': true, 'email': email}),
              200,
            );
          }

          if (action == 'read') {
            return http.Response(
              jsonEncode({
                'ok': true,
                'rev': serverRev,
                'fileName': 'rideflow.rfdb',
                'content': encryptedContent,
              }),
              200,
            );
          }

          if (action == 'write') {
            serverRev += 1;
            encryptedContent = body['content'] as String;
            serverDb = RfdbDatabase.fromJsonString(await crypto.decryptString(encryptedContent));
            return http.Response(jsonEncode({'ok': true, 'rev': serverRev}), 200);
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
      final backend = RfdbBackendService(client: client);
      final ctrl = RideFlowController(rfdbService: backend);
      ctrl.currentUser = const UserProfile(
        id: 'u_101',
        firstName: 'Aarav',
        lastName: 'Sharma',
        email: 'aarav@rideflow.in',
        phone: '+919876543210',
        city: 'Mumbai',
      );
      ctrl.emailForOtp = 'aarav@rideflow.in';

      // 1. Send Email OTP -> confirms sender is reneu.ev@gmail.com
      final sendRes = await ctrl.sendEmailOtp();
      expect(sendRes.ok, isTrue);
      expect(sendRes.from, 'reneu.ev@gmail.com');
      expect(sendRes.email, 'aarav@rideflow.in');
      expect(ctrl.emailOtpSent, isTrue);
      expect(ctrl.otpSenderEmail, 'reneu.ev@gmail.com');

      // 2. Wrong OTP is rejected and does NOT verify email or mutate rideflow.rfdb
      final badRes = await ctrl.verifyEmailOtp('000000');
      expect(badRes.ok, isFalse);
      expect(badRes.verified, isFalse);
      expect(badRes.remainingAttempts, 4);
      expect(ctrl.currentUser.verification.emailVerified, isFalse);
      expect(serverRev, 1);

      // 3. Correct 6-digit OTP verifies email and persists emailVerified=true to rideflow.rfdb
      // while leaving phoneVerified=false until mobile SMS OTP is added later.
      final goodRes = await ctrl.verifyEmailOtp('739204');
      expect(goodRes.ok, isTrue);
      expect(goodRes.verified, isTrue);
      expect(ctrl.currentUser.verification.emailVerified, isTrue);
      expect(ctrl.currentUser.verification.phoneVerified, isFalse);
      expect(serverRev, 2);
      expect(serverDb.users.first['emailVerified'], isTrue);
      expect(serverDb.users.first['phoneVerified'], isFalse);

      // 4. Password reset also dispatches via reneu.ev@gmail.com with purpose=password_reset
      final resetRes = await ctrl.sendPasswordReset('aarav@rideflow.in');
      expect(resetRes.ok, isTrue);
      expect(resetRes.from, 'reneu.ev@gmail.com');
      expect(lastPurpose, 'password_reset');
    });

    test('surfaces clear deployment hint if Apps Script has not been updated with send_email_otp yet', () async {
      final key = RfdbCrypto.generateRandomKeyBase64();
      final mockHttp = MockClient((_) async => http.Response('{"ok":false,"error":"Invalid action"}', 200));
      final client = RfdbDriveClient(
        config: RfdbConfig(
          webAppUrl: 'https://script.google.com/macros/s/test/exec',
          encryptionKey: key,
          appSecret: 'test-secret',
        ),
        httpClient: mockHttp,
      );
      final backend = RfdbBackendService(client: client);

      final res = await backend.sendEmailOtp(email: 'rider@rideflow.in');
      expect(res.ok, isFalse);
      expect(res.error, contains('scripts/apps_script_rfdb.gs'));
    });

    test('rejects invalid email and non-6-digit OTP locally before network calls', () async {
      var networkCalls = 0;
      final key = RfdbCrypto.generateRandomKeyBase64();
      final mockHttp = MockClient((_) async {
        networkCalls++;
        return http.Response('{"ok":true}', 200);
      });
      final client = RfdbDriveClient(
        config: RfdbConfig(
          webAppUrl: 'https://script.google.com/macros/s/test/exec',
          encryptionKey: key,
          appSecret: 'test-secret',
        ),
        httpClient: mockHttp,
      );
      final backend = RfdbBackendService(client: client);

      final badEmail = await backend.sendEmailOtp(email: 'not-an-email');
      expect(badEmail.ok, isFalse);
      final badOtp = await backend.verifyEmailOtp(email: 'valid@rideflow.in', otp: '123');
      expect(badOtp.ok, isFalse);
      expect(networkCalls, 0);
    });
  });
}
