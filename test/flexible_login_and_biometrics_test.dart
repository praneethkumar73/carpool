import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/device_biometric_auth_service.dart';
import 'package:carpool/core/services/rfdb_backend_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/core/storage/rfdb_crypto.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/core/storage/rfdb_drive_client.dart';
import 'package:carpool/utils/validators.dart';

class _MockDriveDb {
  final String key;
  final RfdbCrypto crypto;
  int rev = 1;
  RfdbDatabase db = RfdbDatabase.empty();
  String encrypted = '';

  _MockDriveDb._(this.key, this.crypto);

  static Future<_MockDriveDb> create() async {
    final key = RfdbCrypto.generateRandomKeyBase64();
    final crypto = RfdbCrypto.fromKeyString(key);
    final m = _MockDriveDb._(key, crypto);
    m.encrypted = await crypto.encryptString(m.db.toJsonString());
    return m;
  }

  RfdbDriveClient client() {
    final mock = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final action = body['action'] as String;
      if (action == 'read') {
        return http.Response(
          jsonEncode({'ok': true, 'rev': rev, 'fileName': 'rideflow.rfdb', 'content': encrypted}),
          200,
        );
      }
      if (action == 'write') {
        rev += 1;
        encrypted = body['content'] as String;
        db = RfdbDatabase.fromJsonString(await crypto.decryptString(encrypted));
        return http.Response(jsonEncode({'ok': true, 'rev': rev}), 200);
      }
      return http.Response('Not found', 404);
    });
    return RfdbDriveClient(
      config: RfdbConfig(
        webAppUrl: 'https://script.google.com/macros/s/test/exec',
        encryptionKey: key,
        appSecret: 'secret',
      ),
      httpClient: mock,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Mandatory Email + Mobile Registration & Email/Mobile Login', () {
    test('Validators.validateEmailOrIndianMobile accepts valid emails and Indian mobiles and rejects invalid input', () {
      expect(Validators.validateEmailOrIndianMobile('user@rideflow.in'), isNull);
      expect(Validators.validateEmailOrIndianMobile('9876543210'), isNull);
      expect(Validators.validateEmailOrIndianMobile('+91 98765-43210'), isNull);
      expect(Validators.validateEmailOrIndianMobile('09876543210'), isNull);

      expect(Validators.validateEmailOrIndianMobile(''), isNotNull);
      expect(Validators.validateEmailOrIndianMobile('12345'), isNotNull);
      expect(Validators.validateEmailOrIndianMobile('bad@email'), isNotNull);
      expect(Validators.validateEmailOrIndianMobile('5123456789'), isNotNull);
    });

    test('registration strictly requires BOTH email and Indian mobile number', () async {
      final drive = await _MockDriveDb.create();
      final backend = RfdbBackendService(client: drive.client());

      // Missing mobile number -> rejected
      await expectLater(
        () => backend.registerWithEmail(
          userId: 'u_no_phone',
          fullName: 'Aarav',
          email: 'aarav@rideflow.in',
          phone: '',
          city: 'Mumbai',
          password: 'password123',
          role: UserRole.passenger,
        ),
        throwsA(isA<InputValidationException>()),
      );

      // Missing email -> rejected
      await expectLater(
        () => backend.registerWithEmail(
          userId: 'u_no_email',
          fullName: 'Aarav',
          email: '',
          phone: '9876543210',
          city: 'Mumbai',
          password: 'password123',
          role: UserRole.passenger,
        ),
        throwsA(isA<InputValidationException>()),
      );

      expect(drive.db.users, isEmpty);
    });

    test('registered user can log in with EITHER Email OR Mobile Number (any Indian format)', () async {
      final drive = await _MockDriveDb.create();
      final backend = RfdbBackendService(client: drive.client());
      final ctrl = RideFlowController(rfdbService: backend, autoLoadSession: false);
      await ctrl.hydrateFromStorage();

      await ctrl.registerUser(
        firstName: 'Aarav',
        lastName: 'Sharma',
        email: 'aarav@rideflow.in',
        phone: '9876543210',
        city: 'Pune',
        password: 'Password@26',
        role: UserRole.passenger,
      );
      await ctrl.logout();

      // Login via 10-digit mobile number
      await ctrl.signInWithIdentifier('9876543210', 'Password@26');
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.currentUser.email, 'aarav@rideflow.in');
      expect(ctrl.currentUser.phone, '+919876543210');
      await ctrl.logout();

      // Login via formatted +91 mobile number
      await ctrl.signInWithIdentifier('+91 98765-43210', 'Password@26');
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.currentUser.email, 'aarav@rideflow.in');
      await ctrl.logout();

      // Login via email ID
      await ctrl.signInWithIdentifier('AARAV@RIDEFLOW.IN', 'Password@26');
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.currentUser.phone, '+919876543210');
      await ctrl.logout();

      // Wrong password with mobile number rejected
      await expectLater(
        () => ctrl.signInWithIdentifier('9876543210', 'WrongPassword'),
        throwsA(isA<StateError>()),
      );
    });

    test('default Admin can log in via reneu.ev@gmail.com OR default admin mobile 9632361900', () async {
      final drive = await _MockDriveDb.create();
      final backend = RfdbBackendService(client: drive.client());
      final ctrl = RideFlowController(rfdbService: backend, autoLoadSession: false);
      await ctrl.hydrateFromStorage();

      await ctrl.signInWithIdentifier('9632361900', 'Reneu0612', role: UserRole.passenger);
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.activeRole, UserRole.admin);
      expect(ctrl.currentUser.email, 'reneu.ev@gmail.com');
    });
  });

  group('Device PIN & Fingerprint (Biometric) Quick Login', () {
    test('allows Fingerprint / Device PIN login after logout & cold restart, and respects disable / failure / suspension', () async {
      final drive = await _MockDriveDb.create();
      var allowBiometric = true;
      final bioService = DeviceBiometricAuthService(
        isSupportedOverride: () async => true,
        authenticateOverride: (_) async => allowBiometric
            ? const DeviceAuthResult(authenticated: true)
            : const DeviceAuthResult(authenticated: false, error: 'Fingerprint cancelled'),
      );

      final ctrl1 = RideFlowController(
        rfdbService: RfdbBackendService(client: drive.client()),
        biometricAuthService: bioService,
        autoLoadSession: false,
      );
      await ctrl1.hydrateFromStorage();

      // Sign in as default Admin, then log out (linked quickLoginUser persists!)
      await ctrl1.signInWithIdentifier('reneu.ev@gmail.com', 'Reneu0612');
      await ctrl1.logout();
      expect(ctrl1.isAuthenticated, isFalse);
      expect(ctrl1.canUseDevicePinOrBiometricLogin, isTrue);

      // Cold restart app -> quickLoginUser is still linked!
      final ctrl2 = RideFlowController(
        rfdbService: RfdbBackendService(client: drive.client()),
        biometricAuthService: bioService,
        autoLoadSession: false,
      );
      await ctrl2.hydrateFromStorage();
      expect(ctrl2.isAuthenticated, isFalse);
      expect(ctrl2.canUseDevicePinOrBiometricLogin, isTrue);

      // Cancelled fingerprint / PIN prompt must NOT log in
      allowBiometric = false;
      await expectLater(() => ctrl2.signInWithDeviceBiometrics(), throwsA(isA<StateError>()));
      expect(ctrl2.isAuthenticated, isFalse);

      // Approved fingerprint / Device PIN logs straight into Admin Console!
      allowBiometric = true;
      await ctrl2.signInWithDeviceBiometrics(role: UserRole.passenger);
      expect(ctrl2.isAuthenticated, isTrue);
      expect(ctrl2.activeRole, UserRole.admin);
      expect(ctrl2.currentUser.email, 'reneu.ev@gmail.com');

      // Disabling quick login in Settings blocks Device PIN / Fingerprint login
      await ctrl2.setQuickLoginEnabled(false);
      await ctrl2.logout();
      expect(ctrl2.canUseDevicePinOrBiometricLogin, isFalse);
      await expectLater(() => ctrl2.signInWithDeviceBiometrics(), throwsA(isA<StateError>()));
    });
  });
}
