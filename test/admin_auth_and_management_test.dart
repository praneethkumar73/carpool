import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/rfdb_backend_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/core/storage/rfdb_crypto.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/core/storage/rfdb_drive_client.dart';
import 'package:carpool/features/admin/admin_screens.dart';
import 'package:carpool/utils/validators.dart';

class _InMemoryRfdbServer {
  final String key;
  final RfdbCrypto crypto;
  int rev = 1;
  RfdbDatabase db = RfdbDatabase.empty();
  String encrypted = '';

  _InMemoryRfdbServer._(this.key, this.crypto);

  static Future<_InMemoryRfdbServer> create() async {
    final key = RfdbCrypto.generateRandomKeyBase64();
    final crypto = RfdbCrypto.fromKeyString(key);
    final s = _InMemoryRfdbServer._(key, crypto);
    s.encrypted = await crypto.encryptString(s.db.toJsonString());
    return s;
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

  group('Default Admin (reneu.ev@gmail.com), Add Admin & Change Password', () {
    test('reneu.ev@gmail.com logs in as default Admin with Reneu0612, rejects wrong password, and never stores plaintext', () async {
      final server = await _InMemoryRfdbServer.create();
      final backend = RfdbBackendService(client: server.client());
      final ctrl = RideFlowController(rfdbService: backend, autoLoadSession: false);
      await ctrl.hydrateFromStorage();

      // Wrong password rejected
      await expectLater(
        () => ctrl.signInWithEmail('reneu.ev@gmail.com', 'WrongPass123', role: UserRole.passenger),
        throwsA(isA<StateError>()),
      );
      expect(ctrl.isAuthenticated, isFalse);

      // Correct password logs in as Admin EVEN IF Passenger chip was passed!
      await ctrl.signInWithEmail('RENEU.EV@GMAIL.COM', 'Reneu0612', role: UserRole.passenger);
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.activeRole, UserRole.admin);
      expect(ctrl.routeForRole(ctrl.activeRole), '/admin');
      expect(ctrl.currentUser.email, 'reneu.ev@gmail.com');

      // Stored in rideflow.rfdb with salted PBKDF2-SHA256 hash (no plaintext!)
      final stored = server.db.users.firstWhere((u) => u['email'] == 'reneu.ev@gmail.com');
      expect(stored['role'], 'admin');
      expect((stored['passwordHash'] as String).startsWith('pbkdf2_sha256\$'), isTrue);
      expect(stored.toString().contains('Reneu0612'), isFalse);

      // Public Sign Up cannot hijack reneu.ev@gmail.com
      await expectLater(
        () => backend.registerWithEmail(
          userId: 'u_hijack',
          fullName: 'Fake Admin',
          email: 'reneu.ev@gmail.com',
          phone: '9876543210',
          city: 'Delhi',
          password: 'password123',
          role: UserRole.passenger,
        ),
        throwsA(isA<DuplicateEmailException>()),
      );
    });

    test('logged-in Admin can add another Admin who logs in directly to /admin', () async {
      final server = await _InMemoryRfdbServer.create();
      final backend = RfdbBackendService(client: server.client());
      final ctrl = RideFlowController(rfdbService: backend, autoLoadSession: false);
      await ctrl.hydrateFromStorage();

      // Non-admin cannot call adminAddAdmin
      await expectLater(
        () => ctrl.adminAddAdmin(
          fullName: 'Unauthorized',
          email: 'unauth@rideflow.in',
          phone: '9876500001',
          password: 'password123',
        ),
        throwsA(isA<StateError>()),
      );

      // Log in as default admin
      await ctrl.signInWithEmail('reneu.ev@gmail.com', 'Reneu0612');

      // Add second admin
      final secondAdmin = await ctrl.adminAddAdmin(
        fullName: 'Prem Kumar',
        email: 'prem.admin@rideflow.in',
        phone: '+91 98765 43219',
        password: 'PremAdmin@26',
        city: 'Hyderabad',
      );
      expect(secondAdmin.role, UserRole.admin);
      expect(ctrl.adminAuditLogs.any((l) => l.actionTaken == 'ADD_ADMIN'), isTrue);

      // Log out and sign in as the newly added Admin (even with Passenger chip selected!)
      await ctrl.logout();
      await ctrl.signInWithEmail('prem.admin@rideflow.in', 'PremAdmin@26', role: UserRole.passenger);
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.activeRole, UserRole.admin);
      expect(ctrl.currentUser.email, 'prem.admin@rideflow.in');
    });

    test('Admin can change password in Admin Settings, invalidating the old password immediately', () async {
      final server = await _InMemoryRfdbServer.create();
      final backend = RfdbBackendService(client: server.client());
      final ctrl = RideFlowController(rfdbService: backend, autoLoadSession: false);
      await ctrl.hydrateFromStorage();

      await ctrl.signInWithEmail('reneu.ev@gmail.com', 'Reneu0612');

      // Wrong current password rejected
      final badRes = await ctrl.changePassword(
        currentPassword: 'WrongCurrent',
        newPassword: 'NewSecure@2026',
      );
      expect(badRes.ok, isFalse);

      // Valid current password updates hash in rideflow.rfdb
      final okRes = await ctrl.changePassword(
        currentPassword: 'Reneu0612',
        newPassword: 'NewSecure@2026',
      );
      expect(okRes.ok, isTrue);
      expect(ctrl.adminAuditLogs.any((l) => l.actionTaken == 'CHANGE_PASSWORD'), isTrue);

      // Log out: old password Reneu0612 MUST fail, new password MUST succeed!
      await ctrl.logout();
      await expectLater(
        () => ctrl.signInWithEmail('reneu.ev@gmail.com', 'Reneu0612'),
        throwsA(isA<StateError>()),
      );
      await ctrl.signInWithEmail('reneu.ev@gmail.com', 'NewSecure@2026');
      expect(ctrl.isAuthenticated, isTrue);
      expect(ctrl.activeRole, UserRole.admin);
    });

    testWidgets('AdminDashboardScreen displays Add Admin & Change Password buttons and opens sheets cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final ctrl = RideFlowController(autoLoadSession: false);
      await tester.runAsync(() async {
        await ctrl.hydrateFromStorage();
        await ctrl.signInWithEmail('reneu.ev@gmail.com', 'Reneu0612');
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: AdminDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll slightly if needed so buttons are within the 360x640 viewport
      await tester.ensureVisible(find.text('Add Admin'));
      await tester.pumpAndSettle();
      expect(find.text('Add Admin'), findsOneWidget);
      expect(find.text('Change Password'), findsOneWidget);

      // Tap Add Admin -> opens Add New Admin sheet
      await tester.tap(find.text('Add Admin'));
      await tester.pumpAndSettle();
      expect(find.text('Add New Admin'), findsOneWidget);
      Navigator.of(tester.element(find.text('Add New Admin'))).pop();
      await tester.pumpAndSettle();

      // Tap Change Password -> opens Change Password sheet
      await tester.ensureVisible(find.text('Change Password'));
      await tester.tap(find.text('Change Password'));
      await tester.pumpAndSettle();
      expect(find.text('Update Password'), findsOneWidget);
    });
  });
}
