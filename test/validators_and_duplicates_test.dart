import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/rfdb_backend_service.dart';
import 'package:carpool/core/storage/rfdb_crypto.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/core/storage/rfdb_drive_client.dart';
import 'package:carpool/utils/validators.dart';

class _MockRfdbServer {
  final String key;
  final RfdbCrypto crypto;
  int rev;
  RfdbDatabase db;
  String encryptedContent = '';
  int readCalls = 0;
  int writeCalls = 0;
  bool injectConflictOnce = false;
  RfdbDatabase? conflictDb;

  _MockRfdbServer._({
    required this.key,
    required this.crypto,
    required this.rev,
    required this.db,
  });

  static Future<_MockRfdbServer> create({
    int initialRev = 1,
    RfdbDatabase? initialDb,
  }) async {
    final key = RfdbCrypto.generateRandomKeyBase64();
    final crypto = RfdbCrypto.fromKeyString(key);
    final server = _MockRfdbServer._(
      key: key,
      crypto: crypto,
      rev: initialRev,
      db: initialDb ?? RfdbDatabase.empty(),
    );
    server.encryptedContent = await crypto.encryptString(server.db.toJsonString());
    return server;
  }

  RfdbDriveClient createClient() {
    final mockHttp = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/exec')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final action = body['action'] as String;

        if (action == 'read') {
          readCalls++;
          return http.Response(
            jsonEncode({
              'ok': true,
              'rev': rev,
              'fileName': 'rideflow.rfdb',
              'content': encryptedContent,
            }),
            200,
          );
        }

        if (action == 'write') {
          writeCalls++;
          final expectedRev = body['expectedRev'] as int;

          if (injectConflictOnce && conflictDb != null) {
            injectConflictOnce = false;
            rev += 1;
            db = conflictDb!;
            encryptedContent = await crypto.encryptString(db.toJsonString());
            return http.Response(
              jsonEncode({
                'ok': false,
                'error': 'CONFLICT',
                'rev': rev,
                'content': encryptedContent,
              }),
              200,
            );
          }

          if (expectedRev != rev) {
            return http.Response(
              jsonEncode({
                'ok': false,
                'error': 'CONFLICT',
                'rev': rev,
                'content': encryptedContent,
              }),
              200,
            );
          }

          rev += 1;
          encryptedContent = body['content'] as String;
          db = RfdbDatabase.fromJsonString(await crypto.decryptString(encryptedContent));
          return http.Response(jsonEncode({'ok': true, 'rev': rev}), 200);
        }
      }
      return http.Response('Not found', 404);
    });

    return RfdbDriveClient(
      config: RfdbConfig(
        webAppUrl: 'https://script.google.com/macros/s/test/exec',
        encryptionKey: key,
        appSecret: 'test-secret',
      ),
      httpClient: mockHttp,
    );
  }
}

void main() {
  group('Validators — Indian mobile numbers, email IDs, name, password, role', () {
    test('normalizes valid Indian mobile numbers to canonical +91XXXXXXXXXX format', () {
      expect(Validators.normalizeIndianMobile('9876543210'), '+919876543210');
      expect(Validators.normalizeIndianMobile('+91 98765-43210'), '+919876543210');
      expect(Validators.normalizeIndianMobile('919876543210'), '+919876543210');
      expect(Validators.normalizeIndianMobile('09876543210'), '+919876543210');
      expect(Validators.normalizeIndianMobile('(+91) 61234 56789'), '+916123456789');
      expect(Validators.normalizeIndianMobile('70000.11111'), '+917000011111');
      expect(Validators.normalizeIndianMobile('89999-88888'), '+918999988888');

      expect(Validators.validateIndianMobile('9876543210'), isNull);
      expect(Validators.validateIndianMobile('+91 98765 43210'), isNull);
      expect(Validators.validateIndianMobile('919876543210'), isNull);
    });

    test('rejects invalid, non-numeric, short, long, or non-6..9 Indian mobile numbers', () {
      for (final bad in [
        '',
        '   ',
        '+91',
        '5876543210', // starts with 5
        '1234567890', // starts with 1
        '98765', // too short
        '98765432101', // 11 digits not starting with 0
        '9876543210123', // too long
        '98765abc10', // non-numeric
        '+44 7911 123456', // foreign country code
      ]) {
        expect(Validators.normalizeIndianMobile(bad), isNull, reason: 'Should reject "$bad"');
        expect(Validators.validateIndianMobile(bad), isNotNull, reason: 'Should return error for "$bad"');
      }
    });

    test('normalizes emails (trim + lowercase) and validates standard email format', () {
      expect(Validators.normalizeEmail('  Aarav.Sharma+1@Example.COM  '), 'aarav.sharma+1@example.com');
      expect(Validators.validateEmail('  Aarav.Sharma@Example.CO.IN  '), isNull);

      for (final bad in [
        '',
        '   ',
        'notanemail',
        'missing-domain@',
        '@example.com',
        'user@localhost',
        'user name@example.com',
        'user@example.c',
      ]) {
        expect(Validators.validateEmail(bad), isNotNull, reason: 'Should reject "$bad"');
      }
    });

    test('validates full name, password, and RideFlow role', () {
      expect(Validators.validateName(''), isNotNull);
      expect(Validators.validateName('   '), isNotNull);
      expect(Validators.validateName('A'), isNotNull);
      expect(Validators.validateName('  Ananya Deshmukh  '), isNull);

      expect(Validators.validatePassword(''), isNotNull);
      expect(Validators.validatePassword('     '), isNotNull);
      expect(Validators.validatePassword('12345'), isNotNull);
      expect(Validators.validatePassword(' pass123'), isNotNull);
      expect(Validators.validatePassword('pass123 '), isNotNull);
      expect(Validators.validatePassword('RideFlow@26'), isNull);

      expect(Validators.validateRole('Passenger'), isNull);
      expect(Validators.validateRole('driver'), isNull);
      expect(Validators.validateRole('PUBLISHER'), isNull);
      expect(Validators.validateRole('admin'), isNull);
      expect(Validators.validateRole('superadmin'), isNotNull);
      expect(Validators.validateRole(''), isNotNull);
    });
  });

  group('Duplicate registration blocking in rideflow.rfdb (RfdbDriveClient)', () {
    test('blocks duplicate email (case-insensitive & trimmed) without writing or incrementing rev', () async {
      final server = await _MockRfdbServer.create(
        initialRev: 5,
        initialDb: RfdbDatabase.empty().copyWith(
          users: const [
            {
              'userId': 'u_1',
              'fullName': 'Aarav Sharma',
              'email': 'aarav@rideflow.in',
              'phone': '+919876543210',
              'role': 'passenger',
            },
          ],
        ),
      );
      final backend = RfdbBackendService(client: server.createClient());

      await expectLater(
        () => backend.registerWithEmail(
          userId: 'u_2',
          fullName: 'Duplicate Email User',
          email: '  AARAV@RideFlow.IN ',
          phone: '9123456789',
          city: 'Mumbai',
          password: 'password123',
          role: UserRole.passenger,
        ),
        throwsA(
          isA<DuplicateEmailException>().having(
            (e) => e.message,
            'message',
            'An account with this email ID already exists. Please log in instead.',
          ),
        ),
      );

      expect(server.writeCalls, 0, reason: 'Must abort before sending any write');
      expect(server.rev, 5, reason: 'rev must not increment');
      expect(server.db.users.length, 1);
    });

    test('blocks duplicate mobile number across formats (+91, 91, 0, spaces, dashes) without writing', () async {
      final server = await _MockRfdbServer.create(
        initialRev: 3,
        initialDb: RfdbDatabase.empty().copyWith(
          users: const [
            {
              'userId': 'u_1',
              'fullName': 'Priya Nair',
              'email': 'priya@rideflow.in',
              'phone': '9876543210', // legacy 10-digit stored format
              'role': 'passenger',
            },
          ],
        ),
      );
      final backend = RfdbBackendService(client: server.createClient());

      for (final variant in ['+91 98765-43210', '919876543210', '09876543210', '9876543210']) {
        await expectLater(
          () => backend.registerWithEmail(
            userId: 'u_dup',
            fullName: 'Another User',
            email: 'unique_${variant.hashCode}@rideflow.in',
            phone: variant,
            city: 'Pune',
            password: 'password123',
            role: UserRole.driver,
          ),
          throwsA(
            isA<DuplicatePhoneException>().having(
              (e) => e.message,
              'message',
              'An account with this mobile number already exists. Please log in instead.',
            ),
          ),
        );
      }

      expect(server.writeCalls, 0);
      expect(server.rev, 3);
      expect(server.db.users.length, 1);
    });

    test('blocks concurrent race-condition duplicate email during CONFLICT retry without overwriting', () async {
      final server = await _MockRfdbServer.create(initialRev: 1);
      // Simulate User A committing the same email while User B's write is in flight
      server.injectConflictOnce = true;
      server.conflictDb = RfdbDatabase.empty().copyWith(
        users: const [
          {
            'userId': 'u_first',
            'fullName': 'First User',
            'email': 'race@rideflow.in',
            'phone': '+919988776655',
            'role': 'passenger',
          },
        ],
      );

      final backend = RfdbBackendService(client: server.createClient());

      await expectLater(
        () => backend.registerWithEmail(
          userId: 'u_second',
          fullName: 'Second User',
          email: 'RACE@rideflow.in',
          phone: '9000012345',
          city: 'Hyderabad',
          password: 'password123',
          role: UserRole.passenger,
        ),
        throwsA(isA<DuplicateEmailException>()),
      );

      // Exactly 1 write attempted (which got CONFLICT), then retry detected duplicate and aborted!
      expect(server.writeCalls, 1);
      expect(server.rev, 2);
      expect(server.db.users.length, 1);
      expect(server.db.users.first['userId'], 'u_first');
    });

    test('blocks concurrent race-condition duplicate mobile number during CONFLICT retry', () async {
      final server = await _MockRfdbServer.create(initialRev: 1);
      server.injectConflictOnce = true;
      server.conflictDb = RfdbDatabase.empty().copyWith(
        users: const [
          {
            'userId': 'u_first',
            'fullName': 'First User',
            'email': 'first@rideflow.in',
            'phone': '+919876500099',
            'role': 'publisher',
          },
        ],
      );

      final backend = RfdbBackendService(client: server.createClient());

      await expectLater(
        () => backend.registerWithEmail(
          userId: 'u_second',
          fullName: 'Second User',
          email: 'second@rideflow.in',
          phone: '98765-00099',
          city: 'Bengaluru',
          password: 'password123',
          role: UserRole.passenger,
        ),
        throwsA(isA<DuplicatePhoneException>()),
      );

      expect(server.writeCalls, 1);
      expect(server.rev, 2);
      expect(server.db.users.length, 1);
      expect(server.db.users.first['userId'], 'u_first');
    });

    test('stores canonical lowercase email and +91XXXXXXXXXX mobile on successful registration', () async {
      final server = await _MockRfdbServer.create(initialRev: 1);
      final backend = RfdbBackendService(client: server.createClient());

      final res = await backend.registerWithEmail(
        userId: 'u_new',
        fullName: '  Rohan Kulkarni  ',
        email: '  Rohan.K@RideFlow.IN ',
        phone: '98765 43210',
        city: '  Pune  ',
        password: 'password123',
        role: UserRole.publisher,
      );

      expect(res.ok, isTrue);
      expect(res.phone, '+919876543210');
      expect(server.rev, 2);
      expect(server.db.users.length, 1);
      expect(server.db.users.first['email'], 'rohan.k@rideflow.in');
      expect(server.db.users.first['phone'], '+919876543210');
      expect(server.db.users.first['fullName'], 'Rohan Kulkarni');
    });

    test('blocks duplicate email/phone on profile update, duplicate driver DL/phone, and duplicate vehicle plate', () async {
      final server = await _MockRfdbServer.create(
        initialRev: 10,
        initialDb: RfdbDatabase.empty().copyWith(
          users: const [
            {
              'userId': 'u_1',
              'fullName': 'User One',
              'email': 'one@rideflow.in',
              'phone': '+919800000001',
              'role': 'passenger',
            },
            {
              'userId': 'u_2',
              'fullName': 'User Two',
              'email': 'two@rideflow.in',
              'phone': '+919800000002',
              'role': 'passenger',
            },
          ],
          drivers: const [
            {
              'driverId': 'drv_1',
              'fullName': 'Driver One',
              'phone': '+919800000010',
              'licenseNumber': 'MH02 20260088120',
            },
          ],
          vehicles: const [
            {
              'vehicleId': 'veh_1',
              'plateNumber': 'MH 02 FZ 4821',
            },
          ],
        ),
      );
      final backend = RfdbBackendService(client: server.createClient());

      // Profile edit colliding with another user's email
      await expectLater(
        () => backend.syncUserProfile(
          const UserProfile(
            id: 'u_2',
            firstName: 'User',
            lastName: 'Two',
            email: 'ONE@rideflow.in',
            phone: '+919800000002',
            city: 'Mumbai',
          ),
        ),
        throwsA(isA<DuplicateEmailException>()),
      );

      // Profile edit colliding with another user's mobile number
      await expectLater(
        () => backend.syncUserProfile(
          const UserProfile(
            id: 'u_2',
            firstName: 'User',
            lastName: 'Two',
            email: 'two@rideflow.in',
            phone: '9800000001',
            city: 'Mumbai',
          ),
        ),
        throwsA(isA<DuplicatePhoneException>()),
      );

      // Duplicate driver license (ignoring spaces/case)
      await expectLater(
        () => backend.syncDriverRecord(
          DriverRecord(
            driverId: 'drv_2',
            fullName: 'Driver Two',
            phone: '+919800000020',
            homeTerminal: 'Mumbai',
            licenseNumber: 'mh02-20260088120',
            licenseExpiryDate: DateTime(2030, 1, 1),
          ),
        ),
        throwsA(isA<DuplicateDriverLicenseException>()),
      );

      // Duplicate vehicle registration plate (ignoring spaces/hyphens/case)
      await expectLater(
        () => backend.syncVehicle(
          const Vehicle(
            id: 'veh_2',
            ownerId: 'PUB-1001',
            make: 'Tata Motors',
            model: 'Nexon EV',
            year: 2026,
            color: 'White',
            licensePlate: 'mh02-fz-4821',
          ),
        ),
        throwsA(isA<DuplicateVehiclePlateException>()),
      );

      expect(server.writeCalls, 0);
      expect(server.rev, 10);

      // Updating own profile with same email/phone succeeds!
      await backend.syncUserProfile(
        const UserProfile(
          id: 'u_2',
          firstName: 'User',
          lastName: 'Two Updated',
          email: 'two@rideflow.in',
          phone: '9800000002',
          city: 'Bengaluru',
        ),
      );
      expect(server.writeCalls, 1);
      expect(server.rev, 11);
    });
  });
}
