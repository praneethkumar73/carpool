import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/kyc_document_ocr_service.dart';
import 'package:carpool/core/services/location_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/core/theme/rideflow_visuals.dart';
import 'package:carpool/features/auth/auth_screens.dart';
import 'package:carpool/features/driver/driver_management_screens.dart';
import 'package:carpool/features/driver/driver_role_screens.dart';
import 'package:carpool/features/driver/kyc_upload_widget.dart';
import 'package:carpool/features/driver/publish_ride_screens.dart';
import 'package:carpool/features/search/search_screens_part1.dart';
import 'package:carpool/features/search/search_screens_part2.dart';
import 'package:carpool/utils/validators.dart';

class _PassingOcr extends KycDocumentOcrService {
  @override
  Future<KycOcrCheckResult> verifyDriverDocuments({
    required String enteredDl,
    required String enteredAadhaar,
    required String dlFrontPath,
    required String dlBackPath,
    required String aadhaarFrontPath,
    required String aadhaarBackPath,
  }) async =>
      const KycOcrCheckResult(isValid: true, ocrExecuted: true, message: 'OK');
}

RideFlowController _publisherFixture({int seats = 4, bool addDriver = true}) {
  final ctrl = RideFlowController(kycOcrService: _PassingOcr(), autoLoadSession: false);
  ctrl.isAuthenticated = true;
  ctrl.currentUser = const UserProfile(
    id: 'u_v29_pub',
    firstName: 'Prem',
    lastName: 'Kumar',
    email: 'prem@rideflow.in',
    phone: '+919876543210',
    city: 'Hyderabad',
    role: UserRole.publisher,
  );
  ctrl.activeRole = UserRole.publisher;
  ctrl.createPublisherAccount(
    companyName: 'Deccan Fleet',
    ownerName: 'Prem',
    city: 'Hyderabad',
    phone: '+919876543210',
  );
  ctrl.addVehicleWithCompliance(
    make: 'Toyota',
    model: 'Innova Hycross',
    color: 'Silver',
    plate: 'TS 09 AB 4567',
    rcNumber: 'RC-TS09-4567',
    insuranceExpiry: '2028-12-31',
    pucExpiry: '2028-06-30',
    totalPassengerSeats: seats,
  );
  ctrl.adminApproveVehicle(ctrl.vehicles.first.id);
  if (addDriver) {
    ctrl.drivers = [
      DriverRecord(
        driverId: 'drv_1',
        fullName: 'Kiran Rao',
        phone: '+919876500011',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20260011223',
        aadhaarNumber: '4821 9034 7712',
        licenseExpiryDate: DateTime.now().add(const Duration(days: 730)),
        assignedPublisherId: ctrl.activePublisherId,
        approvalStatus: DriverApprovalStatus.approved,
        isShiftActive: true,
        dlFrontImage: 'licenses/drv_1/dl_front.enc',
        dlBackImage: 'licenses/drv_1/dl_back.enc',
        aadhaarFrontImage: 'licenses/drv_1/aadhaar_front.enc',
        aadhaarBackImage: 'licenses/drv_1/aadhaar_back.enc',
      ),
    ];
    ctrl.activeDriverId = 'drv_1';
  }
  ctrl.updatePublishDraft((d) => d.copyWith(
        selectedVehicleId: ctrl.vehicles.first.id,
        selectedDriverId: addDriver ? 'drv_1' : '',
        date: 'Dec 31, 2026',
        departureTime: '09:00 AM',
        seatsAvailable: seats > 3 ? 3 : seats,
        pricePerSeat: 550,
      ));
  return ctrl;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SRC-001: Approved vehicle publishes without driver; Step 4 Next & Preview Publish enabled; selected-driver ride opens immediately', (tester) async {
    final ctrl = _publisherFixture(addDriver: false);

    // Step 4 Next button must be enabled with approved car and no driver
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
        child: const MaterialApp(home: PublishRideStep4Screen()),
      ),
    );
    await tester.pumpAndSettle();
    final step4Next = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Next'));
    expect(step4Next.onPressed, isNotNull);

    // Preview Publish button must be enabled with approved car and no driver
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
        child: const MaterialApp(home: RidePreviewScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final previewPublish = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Publish'));
    expect(previewPublish.onPressed, isNotNull);

    // Publish without driver -> published & bookable immediately
    final rideNoDriver = await ctrl.publishRide();
    expect(rideNoDriver.status, RideStatus.published);
    expect(ctrl.filteredRides.any((r) => r.id == rideNoDriver.id), isTrue);

    // Selected-driver ride -> published immediately without waiting for acceptance
    final ctrl2 = _publisherFixture(addDriver: true);
    final rideWithDriver = await ctrl2.publishRide();
    expect(rideWithDriver.status, RideStatus.published);
    expect(ctrl2.filteredRides.any((r) => r.id == rideWithDriver.id), isTrue);
  });

  test('SRC-002: Global min/max fare bounds intentionally removed; route-specific positive fares accepted and <= 0 rejected', () async {
    final ctrl = _publisherFixture(addDriver: false);
    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', pricePerSeat: 120));
    final low = await ctrl.publishRide();
    expect(low.pricePerSeat, 120);

    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 11, 2027', pricePerSeat: 3500));
    final high = await ctrl.publishRide();
    expect(high.pricePerSeat, 3500);

    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 12, 2027', pricePerSeat: 0));
    await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
  });

  test('SRC-003: Calling local simulated payment twice for same booking creates ONLY ONE ledger entry', () async {
    final ctrl = _publisherFixture();
    final ride = await ctrl.publishRide();
    ctrl.activeRole = UserRole.passenger;
    final bk = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');

    final p1 = await ctrl.processPayment(bookingId: bk.id);
    final p2 = await ctrl.processPayment(bookingId: bk.id);
    expect(p1, isTrue);
    expect(p2, isTrue);
    expect(ctrl.transactions.where((t) => t.bookingId == bk.id).length, 1);
  });

  test('SRC-004: Rejects unknown/driver/duplicate/empty/over-capacity seats AND blocks re-booking P1 after manual approval without payment', () async {
    final ctrl = _publisherFixture(seats: 4);
    ctrl.updatePublishDraft((d) => d.copyWith(seatsAvailable: 2));
    final ride = await ctrl.publishRide();
    ctrl.activeRole = UserRole.passenger;

    await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: ['Z9'], pickupNote: '', messageToDriver: ''), throwsA(isA<InputValidationException>()));
    await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: ['D'], pickupNote: '', messageToDriver: ''), throwsA(isA<InputValidationException>()));
    await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: ['P1', 'P1'], pickupNote: '', messageToDriver: ''), throwsA(isA<InputValidationException>()));
    await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: [], pickupNote: '', messageToDriver: ''), throwsA(isA<InputValidationException>()));
    await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: ['P1', 'P2', 'P3'], pickupNote: '', messageToDriver: ''), throwsA(isA<Exception>()));

    final bk = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
    // Manually accept P1 without payment
    ctrl.approveBooking(bk.id);
    expect(ctrl.getRideById(ride.id).availableSeats, 1);
    expect(ctrl.getRideById(ride.id).seats.firstWhere((s) => s.seatId == 'P1').status, SeatStatus.booked);
    // Requesting P1 again must be rejected
    await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: ''), throwsA(isA<StateError>()));
  });

  test('SRC-005: Offline registered passenger restores non-empty identity or requires login cleanly on new controller', () async {
    final ctrl1 = RideFlowController(kycOcrService: _PassingOcr());
    await ctrl1.registerUser(
      firstName: 'Asha',
      lastName: 'Verma',
      email: 'asha.verma@example.com',
      phone: '9876543210',
      city: 'Hyderabad',
      password: 'Password123',
      role: UserRole.passenger,
    );
    expect(ctrl1.isAuthenticated, isTrue);
    expect(ctrl1.currentUser.id, isNotEmpty);

    // Same-session / process restore preserves user identity
    final ctrl2 = RideFlowController(kycOcrService: _PassingOcr());
    await ctrl2.hydrateFromStorage(requireLoginOnColdStart: false);
    expect(ctrl2.isAuthenticated, isTrue);
    expect(ctrl2.currentUser.id, ctrl1.currentUser.id);
    expect(ctrl2.currentUser.email, 'asha.verma@example.com');

    // Cold-start relaunch requires authentication again (never authenticated with empty ID)
    final ctrl3 = RideFlowController(kycOcrService: _PassingOcr());
    await ctrl3.hydrateFromStorage(requireLoginOnColdStart: true);
    expect(ctrl3.isAuthenticated, isFalse);
    expect(ctrl3.quickLoginUser?.id, ctrl1.currentUser.id);
  });

  test('SRC-006: Blocks same-vehicle, same-driver, edit-into-overlap, reassign-into-overlap, and simultaneous starts', () async {
    final ctrl = _publisherFixture();
    final r1 = await ctrl.publishRide();

    // Same vehicle overlap
    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Dec 31, 2026', departureTime: '09:30 AM'));
    await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));

    // Second vehicle + same driver overlap
    ctrl.addVehicleWithCompliance(
      make: 'Maruti Suzuki',
      model: 'Ertiga',
      color: 'White',
      plate: 'TS 09 XY 9999',
      rcNumber: 'RC2',
      insuranceExpiry: '2028-12-31',
      pucExpiry: '2028-06-30',
      totalPassengerSeats: 4,
    );
    final v2 = ctrl.vehicles.first;
    ctrl.adminApproveVehicle(v2.id);
    ctrl.updatePublishDraft((d) => d.copyWith(selectedVehicleId: v2.id, selectedDriverId: 'drv_1', date: 'Dec 31, 2026', departureTime: '10:00 AM'));
    await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));

    // Non-overlapping date succeeds, but editing into overlap fails
    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 02, 2027', departureTime: '09:00 AM'));
    final r2 = await ctrl.publishRide();
    expect(() => ctrl.updateRide(r2.copyWith(departureDate: 'Dec 31, 2026', departureTime: '09:30 AM')), throwsA(isA<StateError>()));

    // Simultaneous ongoing trip starts blocked
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.arrivedAtPickup), isTrue);
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.tripStarted), isTrue);
    expect(ctrl.advanceDriverTripPhase(r2.id, DriverTripPhase.arrivedAtPickup), isTrue);
    expect(ctrl.advanceDriverTripPhase(r2.id, DriverTripPhase.tripStarted), isFalse);
  });

  test('SRC-007: Expired driver cannot be reassigned; revoked driver/vehicle cannot accept or start', () async {
    final ctrl = _publisherFixture();
    final r1 = await ctrl.publishRide();

    // Add an expired approved driver -> reassignment must fail
    ctrl.drivers.add(
      DriverRecord(
        driverId: 'drv_expired',
        fullName: 'Expired Driver',
        phone: '+919876500088',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20150011223',
        aadhaarNumber: '9988 7766 5544',
        licenseExpiryDate: DateTime.now().subtract(const Duration(days: 5)),
        assignedPublisherId: ctrl.activePublisherId,
        approvalStatus: DriverApprovalStatus.approved,
        isShiftActive: true,
      ),
    );
    expect(ctrl.reassignDriverToRide(r1.id, 'drv_expired'), isFalse);

    // Revoke driver -> cannot advance/start
    ctrl.adminRejectDriver('drv_1', 'Suspended');
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.arrivedAtPickup), isFalse);

    // Re-approve driver, revoke vehicle -> cannot start
    ctrl.adminApproveDriver('drv_1');
    ctrl.adminRejectVehicle(ctrl.vehicles.first.id, 'Expired PUC');
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.arrivedAtPickup), isFalse);
  });

  test('SRC-008: Same driver identity cannot be registered or online under two partners', () async {
    final ctrl = _publisherFixture();
    final pub2 = ctrl.createPublisherAccount(companyName: 'Partner 2', ownerName: 'Raj', city: 'Pune', phone: '+919876543219');

    final err = await ctrl.submitDriverLicense(
      fullName: 'Kiran Rao',
      phone: '+919876500099',
      homeTerminal: 'Pune',
      licenseNumber: 'MH12 20260011223',
      aadhaarNumber: '4821 9034 7712',
      expiryDate: DateTime.now().add(const Duration(days: 365)),
      publisherId: pub2.publisherId,
      dlFrontImage: 'f',
      dlBackImage: 'b',
      aadhaarFrontImage: 'af',
      aadhaarBackImage: 'ab',
    );
    expect(err, isNotNull);

    final base = ctrl.drivers.first;
    ctrl.drivers.add(DriverRecord(
      driverId: 'drv_twin',
      fullName: base.fullName,
      phone: base.phone,
      homeTerminal: 'Pune',
      licenseNumber: base.licenseNumber,
      aadhaarNumber: base.aadhaarNumber,
      licenseExpiryDate: base.licenseExpiryDate,
      assignedPublisherId: pub2.publisherId,
      approvalStatus: DriverApprovalStatus.approved,
      isShiftActive: false,
    ));
    ctrl.toggleDriverShift('drv_twin', true);
    expect(ctrl.drivers.firstWhere((d) => d.driverId == 'drv_twin').isShiftActive, isFalse);
  });

  test('SRC-009: Missing driver/ride/vehicle IDs never fall back to unrelated first record', () async {
    final ctrl = _publisherFixture();
    await ctrl.publishRide();

    ctrl.activeDriverId = 'missing_driver';
    expect(ctrl.activeDriver, isNull);

    await expectLater(
      () => ctrl.createBooking(rideId: 'missing_ride', seatIds: ['P1'], pickupNote: '', messageToDriver: ''),
      throwsA(isA<StateError>()),
    );

    ctrl.updatePublishDraft((d) => d.copyWith(selectedVehicleId: 'missing_veh'));
    await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));
  });

  test('SRC-010: Terminal rides cannot restart and trip phase cannot move backward', () async {
    final ctrl = _publisherFixture();
    final r1 = await ctrl.publishRide();
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.arrivedAtPickup), isTrue);
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.tripStarted), isTrue);
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.arrivedAtPickup), isFalse);
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.tripCompleted), isTrue);
    expect(ctrl.advanceDriverTripPhase(r1.id, DriverTripPhase.tripStarted), isFalse);

    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 03, 2027'));
    final r2 = await ctrl.publishRide();
    ctrl.cancelRide(r2.id, 'Cancel');
    expect(ctrl.acceptRideAssignment(r2.id), isFalse);
    expect(ctrl.advanceDriverTripPhase(r2.id, DriverTripPhase.arrivedAtPickup), isFalse);
  });

  test('SRC-011 & SRC-012: Search honours date & timePreference; Earliest sorts 10:00 AM before 09:00 PM', () async {
    final ctrl = _publisherFixture();
    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Dec 31, 2026', departureTime: '09:00 PM'));
    final eveningRide = await ctrl.publishRide();

    ctrl.updatePublishDraft((d) => d.copyWith(date: 'Dec 31, 2026', departureTime: '10:00 AM'));
    final morningRide = await ctrl.publishRide();

    // Wrong date returns empty
    ctrl.searchQuery = const SearchQuery(date: 'Jan 05, 2027');
    expect(ctrl.filteredRides, isEmpty);

    // Morning preference excludes evening ride
    ctrl.searchQuery = const SearchQuery(date: 'Dec 31, 2026', timePreference: TimePreference.morning);
    expect(ctrl.filteredRides.map((r) => r.id).toList(), [morningRide.id]);

    // Earliest sort puts 10:00 AM before 09:00 PM
    ctrl.searchQuery = const SearchQuery(date: 'Dec 31, 2026', sortOption: SortOption.earliest);
    expect(ctrl.filteredRides.map((r) => r.id).toList(), [morningRide.id, eveningRide.id]);
  });

  test('SRC-013: Declining a booking updates BOTH bookings list and activeBooking', () async {
    final ctrl = _publisherFixture();
    final r = await ctrl.publishRide();
    ctrl.activeRole = UserRole.passenger;
    final bk = await ctrl.createBooking(rideId: r.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
    ctrl.declineBooking(bk.id);
    expect(ctrl.bookings.firstWhere((b) => b.id == bk.id).status, BookingStatus.declined);
    expect(ctrl.activeBooking?.status, BookingStatus.declined);
  });

  testWidgets('SRC-014: Rejects 0/-1/over-capacity seats AND 6-seat vehicle offering 5 seats renders all 5 seats', (tester) async {
    final ctrl = _publisherFixture(seats: 6);
    for (final invalid in [0, -1, 7]) {
      ctrl.updatePublishDraft((d) => d.copyWith(seatsAvailable: invalid));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
    }

    ctrl.updatePublishDraft((d) => d.copyWith(seatsAvailable: 5));
    final ride = await ctrl.publishRide();
    expect(ride.totalSeats, 5);
    expect(ride.seats.where((s) => s.status != SeatStatus.driver).length, 5);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: TopDownSeatSelector(
              seats: ride.seats,
              selectedSeatIds: const {},
              onToggleSeat: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final id in ['P1', 'P2', 'P3', 'P4', 'P5']) {
      expect(find.text(id), findsOneWidget);
    }
  });

  test('SRC-015: 100 rapid consecutive chat threads and 100 ride alerts have 100 unique IDs and isolated delete', () {
    final ctrl = _publisherFixture();
    final threadIds = <String>{};
    for (var i = 0; i < 100; i++) {
      final th = ctrl.openOrCreateThread('user_$i', 'User $i', 'Hyd -> Blr');
      threadIds.add(th.id);
      ctrl.createRideAlert('City$i', 'Dest$i', 500 + i.toDouble());
    }
    expect(threadIds.length, 100);
    expect(ctrl.rideAlerts.map((a) => a.id).toSet().length, 100);

    final firstAlertId = ctrl.rideAlerts.first.id;
    ctrl.deleteRideAlert(firstAlertId);
    expect(ctrl.rideAlerts.length, 99);
    expect(ctrl.rideAlerts.any((a) => a.id == firstAlertId), isFalse);
  });

  test('SRC-016, SRC-017, SRC-018: Offline duplicate registration preserves original password, rejects QA-NO-AT-SIGN, and failed registration preserves logged-in user/role', () async {
    final ctrl = RideFlowController(kycOcrService: _PassingOcr());

    // SRC-017: Malformed email rejected
    await expectLater(
      () => ctrl.registerUser(
        firstName: 'Bad',
        lastName: 'Email',
        email: 'QA-NO-AT-SIGN',
        phone: '9876543210',
        city: 'Hyderabad',
        password: 'Password123',
        role: UserRole.passenger,
      ),
      throwsA(isA<InputValidationException>()),
    );

    // Valid registration
    await ctrl.registerUser(
      firstName: 'Priya',
      lastName: 'Nair',
      email: 'priya.nair@example.com',
      phone: '9876543211',
      city: 'Kochi',
      password: 'OriginalPassword1',
      role: UserRole.passenger,
    );
    final originalId = ctrl.currentUser.id;
    expect(ctrl.activeRole, UserRole.passenger);

    // SRC-016: Duplicate email with different password rejected & original password still works
    await expectLater(
      () => ctrl.registerUser(
        firstName: 'Attacker',
        lastName: 'Dup',
        email: 'priya.nair@example.com',
        phone: '9876543299',
        city: 'Kochi',
        password: 'NewPassword999',
        role: UserRole.passenger,
      ),
      throwsA(isA<DuplicateEmailException>()),
    );

    // SRC-018: Failed registration with short password & Publisher role preserves identity and role!
    await expectLater(
      () => ctrl.registerUser(
        firstName: 'Other',
        lastName: 'Person',
        email: 'other.person@example.com',
        phone: '9876543288',
        city: 'Delhi',
        password: '123',
        role: UserRole.publisher,
      ),
      throwsA(isA<InputValidationException>()),
    );
    expect(ctrl.currentUser.id, originalId);
    expect(ctrl.currentUser.email, 'priya.nair@example.com');
    expect(ctrl.activeRole, UserRole.passenger);

    // Sign in with original password still succeeds!
    await ctrl.signInWithEmail('priya.nair@example.com', 'OriginalPassword1');
    expect(ctrl.isAuthenticated, isTrue);
    expect(ctrl.currentUser.id, originalId);
  });

  test('SRC-019: Cancelled, completed, and draft journeys reject new bookings', () async {
    final ctrl = _publisherFixture();
    final r = await ctrl.publishRide();
    ctrl.activeRole = UserRole.passenger;
    for (final status in [RideStatus.cancelled, RideStatus.completed, RideStatus.draft]) {
      ctrl.rides[0] = r.copyWith(status: status);
      await expectLater(
        () => ctrl.createBooking(rideId: r.id, seatIds: ['P1'], pickupNote: '', messageToDriver: ''),
        throwsA(isA<StateError>()),
      );
    }
  });

  test('SRC-020: All 6 invalid date/time inputs rejected by publishRide', () async {
    final ctrl = _publisherFixture();
    final badSchedules = [
      ('', '09:00 AM'),
      ('   ', '09:00 AM'),
      ('Not-A-Date', '09:00 AM'),
      ('Dec 31, 2026', ''),
      ('Dec 31, 2026', 'bad-time'),
      ('Dec 31, 2026', '25:61 PM'),
    ];
    for (final (date, time) in badSchedules) {
      ctrl.updatePublishDraft((d) => d.copyWith(date: date, departureTime: time));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
    }
  });

  test('SRC-021: Reassign driver, edit date, and cancel ride all synchronize activeBooking.ride', () async {
    final ctrl = _publisherFixture();
    ctrl.drivers.add(DriverRecord(
      driverId: 'drv_2',
      fullName: 'Backup Driver',
      phone: '+919876500022',
      homeTerminal: 'Hyderabad',
      licenseNumber: 'TS09 20260099887',
      aadhaarNumber: '1122 3344 5566',
      licenseExpiryDate: DateTime.now().add(const Duration(days: 500)),
      assignedPublisherId: ctrl.activePublisherId,
      approvalStatus: DriverApprovalStatus.approved,
      isShiftActive: true,
    ));
    final r = await ctrl.publishRide();
    ctrl.activeRole = UserRole.passenger;
    final bk = await ctrl.createBooking(rideId: r.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
    ctrl.approveBooking(bk.id);

    expect(ctrl.reassignDriverToRide(r.id, 'drv_2'), isTrue);
    expect(ctrl.activeBooking?.ride.assignedDriverId, 'drv_2');

    ctrl.updateRide(ctrl.getRideById(r.id).copyWith(departureDate: 'Jan 10, 2027'));
    expect(ctrl.activeBooking?.ride.departureDate, 'Jan 10, 2027');

    ctrl.cancelRide(r.id, 'Weather');
    expect(ctrl.activeBooking?.ride.status, RideStatus.cancelled);
  });

  test('SRC-022: RfdbDatabase.upsertById collapses duplicate entity IDs into 1 row', () {
    final rows = <Map<String, dynamic>>[
      {'id': 'e1', 'val': 1},
      {'id': 'e1', 'val': 2},
      {'id': 'e2', 'val': 3},
    ];
    final next = RfdbDatabase.upsertById(rows, 'id', {'id': 'e1', 'val': 99});
    expect(next.where((r) => r['id'] == 'e1').length, 1);
    expect(next.firstWhere((r) => r['id'] == 'e1')['val'], 99);
    expect(next.length, 2);
  });

  testWidgets('SRC-023: PassengerCountScreen and PublishRideStep1Screen pass 360x640 at 200% text scale, 640x360 landscape, and SearchLocationsScreen passes 360x640 with 300px keyboard inset', (tester) async {
    Future<void> checkNoOverflow({
      required Widget screen,
      required Size size,
      double textScale = 1.0,
      double keyboardBottomInset = 0.0,
      bool tapTextField = false,
      String? label,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      if (keyboardBottomInset > 0) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboardBottomInset);
      } else {
        tester.view.viewInsets = FakeViewPadding.zero;
      }
      addTearDown(tester.view.reset);

      final errors = <FlutterErrorDetails>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d);
      addTearDown(() => FlutterError.onError = prev);

      final ctrl = _publisherFixture();
      ctrl.locationPermission = LocationPermissionState.denied;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp(
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (tapTextField) {
        final field = find.byType(TextField).first;
        await tester.tap(field);
        await tester.enterText(field, 'Hyd');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      final overflows = errors.where((e) => e.toString().contains('overflowed')).toList();
      expect(overflows, isEmpty, reason: 'Overflow on $label: $overflows');
    }

    // 200% text scale at 360x640
    await checkNoOverflow(
      screen: const PassengerCountScreen(),
      size: const Size(360, 640),
      textScale: 2.0,
      label: 'PassengerCountScreen 360x640 @200%',
    );
    await checkNoOverflow(
      screen: const PublishRideStep1Screen(),
      size: const Size(360, 640),
      textScale: 2.0,
      label: 'PublishRideStep1Screen 360x640 @200%',
    );

    // Extension 1: Passenger Count in landscape (640x360)
    await checkNoOverflow(
      screen: const PassengerCountScreen(),
      size: const Size(640, 360),
      label: 'PassengerCountScreen 640x360 landscape',
    );
    // Extension 2: Publish Ride Step 1 in landscape (640x360)
    await checkNoOverflow(
      screen: const PublishRideStep1Screen(),
      size: const Size(640, 360),
      label: 'PublishRideStep1Screen 640x360 landscape',
    );
    // Extension 3: Search Locations at 360x640 with 300px keyboard inset and focused search field
    await checkNoOverflow(
      screen: const SearchLocationsScreen(),
      size: const Size(360, 640),
      keyboardBottomInset: 300.0,
      tapTextField: true,
      label: 'SearchLocationsScreen 360x640 + 300px keyboard',
    );
    // Bonus: Search Locations in landscape (640x360)
    await checkNoOverflow(
      screen: const SearchLocationsScreen(),
      size: const Size(640, 360),
      label: 'SearchLocationsScreen 640x360 landscape',
    );
  });

  testWidgets('SRC-024 & SRC-025: All 6 audited screens pass labeledTapTargetGuideline and androidTapTargetGuideline', (tester) async {
    final seatCtrl = _publisherFixture(seats: 6);
    final ride = await seatCtrl.publishRide();
    final paxCtrl = _publisherFixture();
    paxCtrl.activeRole = UserRole.passenger;
    paxCtrl.locationPermission = LocationPermissionState.denied;

    final targets = <(Widget, RideFlowController)>[
      (const LoginScreen(), _publisherFixture()),
      (const PassengerHomeScreen(), paxCtrl),
      (SeatSelectionScreen(rideId: ride.id), seatCtrl),
      (const SearchFiltersScreen(), _publisherFixture()),
      (const DriverPortalScreen(), _publisherFixture()),
      (const DriverDashboardScreen(), _publisherFixture()),
    ];

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final handle = tester.ensureSemantics();
    try {
      for (final (screen, ctrl) in targets) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
            child: MaterialApp(home: screen),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
    } finally {
      handle.dispose();
    }
  });

  testWidgets('SRC-026: DriverPublicProfileScreen reflects unverified state without hardcoded verified claims', (tester) async {
    final ctrl = _publisherFixture();
    final r = await ctrl.publishRide();
    ctrl.rides[0] = r.copyWith(
      driver: r.driver.copyWith(
        verification: const VerificationState(
          governmentIdStatus: VerificationStatus.unverified,
          driverLicenseStatus: VerificationStatus.unverified,
          phoneVerified: false,
          emailVerified: false,
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
        child: MaterialApp(home: DriverPublicProfileScreen(rideId: r.id)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verified Driver'), findsNothing);
    expect(find.text('Verification Pending'), findsOneWidget);
  });

  test('SRC-027 & SRC-028: Unknown default vehicle preserves valid default; unknown chat thread rejects orphan message', () {
    final ctrl = _publisherFixture();
    final vId = ctrl.vehicles.first.id;
    expect(ctrl.setDefaultVehicle(vId), isTrue);
    expect(ctrl.setDefaultVehicle('unknown_id'), isFalse);
    expect(ctrl.vehicles.firstWhere((v) => v.id == vId).isDefault, isTrue);

    expect(ctrl.chatThreads, isEmpty);
    expect(ctrl.sendMessage('missing_thread', 'orphan'), isFalse);
    expect(ctrl.messagesByThread.containsKey('missing_thread'), isFalse);
  });

  testWidgets('SRC-029: Admin KYC preview renders real local PNG and Close button without RenderIntrinsicWidth crash', (tester) async {
    final pngBytes = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
    final tmpDir = Directory.systemTemp.createTempSync('rf_src029_');
    addTearDown(() => tmpDir.deleteSync(recursive: true));
    final file = File('${tmpDir.path}${Platform.pathSeparator}dl.png')..writeAsBytesSync(pngBytes);

    final driver = DriverRecord(
      driverId: 'd1',
      fullName: 'Test Driver',
      phone: '+919876543210',
      homeTerminal: 'Hyderabad',
      licenseNumber: 'TS09 20260011223',
      aadhaarNumber: '4821 9034 7712',
      licenseExpiryDate: DateTime.now().add(const Duration(days: 365)),
      assignedPublisherId: 'PUB-1001',
      dlFrontImage: file.path,
      dlBackImage: file.path,
      aadhaarFrontImage: file.path,
      aadhaarBackImage: file.path,
    );

    final errors = <FlutterErrorDetails>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d);
    addTearDown(() => FlutterError.onError = prev);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DriverKycPreviewStrip(driver: driver))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DL Front'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(errors, isEmpty);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });
}
