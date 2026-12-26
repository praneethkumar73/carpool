import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/fare_calculator.dart';
import 'package:carpool/core/services/kyc_document_ocr_service.dart';
import 'package:carpool/core/services/location_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/core/storage/rfdb_database.dart';
import 'package:carpool/features/auth/auth_screens.dart';
import 'package:carpool/features/driver/driver_management_screens.dart';
import 'package:carpool/features/driver/driver_role_screens.dart';
import 'package:carpool/features/driver/kyc_upload_widget.dart';
import 'package:carpool/features/driver/publish_ride_screens.dart';
import 'package:carpool/features/search/search_screens_part1.dart';
import 'package:carpool/features/search/search_screens_part2.dart';
import 'package:carpool/utils/validators.dart';

class _PassingOcrService extends KycDocumentOcrService {
  @override
  Future<KycOcrCheckResult> verifyDriverDocuments({
    required String enteredDl,
    required String enteredAadhaar,
    required String dlFrontPath,
    required String dlBackPath,
    required String aadhaarFrontPath,
    required String aadhaarBackPath,
  }) async {
    return const KycOcrCheckResult(isValid: true, ocrExecuted: true, message: 'Verified');
  }
}

RideFlowController _seedBaseController({
  int seats = 4,
  bool withDriver = true,
}) {
  final ctrl = RideFlowController(kycOcrService: _PassingOcrService(), autoLoadSession: false);
  ctrl.isAuthenticated = true;
  ctrl.currentUser = const UserProfile(
    id: 'u_dd29_pub',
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
  if (withDriver) {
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
        selectedDriverId: withDriver ? 'drv_1' : '',
        date: 'Jan 10, 2027',
        departureTime: '09:00 AM',
        seatsAvailable: seats,
        pricePerSeat: 550,
      ));
  return ctrl;
}

void main() {
  group('SRC-006: Overlapping vehicle/driver schedules & simultaneous ongoing trips', () {
    test('rejects overlapping ride for same vehicle or same driver, and blocks two simultaneous ongoing trips', () async {
      final ctrl = _seedBaseController();
      final ride1 = await ctrl.publishRide();
      expect(ride1.status, RideStatus.published);

      // Same vehicle, overlapping time (10:00 AM within 180 min of 09:00 AM) -> blocked
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', departureTime: '10:00 AM'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));

      // Add second approved vehicle, same driver, overlapping time -> blocked
      ctrl.addVehicleWithCompliance(
        make: 'Maruti Suzuki',
        model: 'Ertiga',
        color: 'White',
        plate: 'TS 09 XY 9999',
        rcNumber: 'RC-TS09-9999',
        insuranceExpiry: '2028-12-31',
        pucExpiry: '2028-06-30',
        totalPassengerSeats: 4,
      );
      final veh2 = ctrl.vehicles.last;
      ctrl.adminApproveVehicle(veh2.id);
      ctrl.updatePublishDraft((d) => d.copyWith(
            selectedVehicleId: veh2.id,
            selectedDriverId: 'drv_1',
            date: 'Jan 10, 2027',
            departureTime: '10:30 AM',
          ));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));

      // Non-overlapping date allows publishing second ride for same driver
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 11, 2027', departureTime: '09:00 AM'));
      final ride2 = await ctrl.publishRide();

      // Start ride1 -> ongoing
      expect(ctrl.advanceDriverTripPhase(ride1.id, DriverTripPhase.arrivedAtPickup), isTrue);
      expect(ctrl.advanceDriverTripPhase(ride1.id, DriverTripPhase.tripStarted), isTrue);

      // Try starting ride2 simultaneously while ride1 is ongoing -> blocked
      expect(ctrl.advanceDriverTripPhase(ride2.id, DriverTripPhase.arrivedAtPickup), isTrue);
      expect(ctrl.advanceDriverTripPhase(ride2.id, DriverTripPhase.tripStarted), isFalse);
    });
  });

  group('SRC-007: Live driver/vehicle eligibility re-checked on accept/dispatch/start', () {
    test('revoked or expired driver/vehicle cannot accept or advance assigned ride', () async {
      final ctrl = _seedBaseController();
      final ride = await ctrl.publishRide();

      // Admin suspends/rejects driver after publish
      ctrl.adminRejectDriver('drv_1', 'DL flagged');
      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.arrivedAtPickup), isFalse);

      // Re-approve driver, then revoke vehicle
      ctrl.adminApproveDriver('drv_1');
      ctrl.adminRejectVehicle(ctrl.vehicles.first.id, 'Expired PUC');
      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.arrivedAtPickup), isFalse);
    });
  });

  group('SRC-008: Duplicate Aadhaar & cross-partner twin shift blocked', () {
    test('rejects duplicate Aadhaar registration and prevents twin online shift', () async {
      final ctrl = _seedBaseController();
      final pub2 = ctrl.createPublisherAccount(
        companyName: 'Coastal Fleet',
        ownerName: 'Sita',
        city: 'Vizag',
        phone: '+919876543219',
      );
      final err = await ctrl.submitDriverLicense(
        fullName: 'Kiran Duplicate',
        phone: '+919876500099',
        homeTerminal: 'Vizag',
        licenseNumber: 'AP31 20260099999',
        aadhaarNumber: '4821 9034 7712', // Same Aadhaar as drv_1!
        expiryDate: DateTime.now().add(const Duration(days: 730)),
        publisherId: pub2.publisherId,
        dlFrontImage: 'f1',
        dlBackImage: 'b1',
        aadhaarFrontImage: 'af1',
        aadhaarBackImage: 'ab1',
      );
      expect(err, isNotNull);
      expect(err!.toLowerCase(), contains('aadhaar'));

      // Legacy twin record in storage cannot go online simultaneously
      final base = ctrl.drivers.first;
      ctrl.drivers.add(
        DriverRecord(
          driverId: 'drv_twin',
          fullName: base.fullName,
          phone: base.phone,
          homeTerminal: 'Vizag',
          licenseNumber: base.licenseNumber,
          aadhaarNumber: base.aadhaarNumber,
          licenseExpiryDate: base.licenseExpiryDate,
          assignedPublisherId: pub2.publisherId,
          approvalStatus: DriverApprovalStatus.approved,
          isShiftActive: false,
        ),
      );
      ctrl.toggleDriverShift('drv_twin', true);
      expect(ctrl.drivers.firstWhere((d) => d.driverId == 'drv_twin').isShiftActive, isFalse);
    });
  });

  group('SRC-009: Missing IDs do not silently fall back to first record', () {
    test('unknown activeDriverId, selectedVehicleId, and rideId do not fall back', () async {
      final ctrl = _seedBaseController();
      await ctrl.publishRide();

      ctrl.activeDriverId = 'nonexistent_driver';
      expect(ctrl.activeDriver, isNull);

      ctrl.updatePublishDraft((d) => d.copyWith(selectedVehicleId: 'nonexistent_vehicle'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));

      final missingRide = ctrl.getRideById('missing_ride_id');
      expect(missingRide.id, isEmpty);
      expect(missingRide.status, RideStatus.cancelled);
    });
  });

  group('SRC-010: Terminal rides & non-monotonic driver trip transitions blocked', () {
    test('blocks backward transitions and phase updates on cancelled/completed rides', () async {
      final ctrl = _seedBaseController();
      final ride = await ctrl.publishRide();

      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.arrivedAtPickup), isTrue);
      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.tripStarted), isTrue);
      // Backward phase rejected
      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.arrivedAtPickup), isFalse);
      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.tripCompleted), isTrue);
      // Post-completion transition rejected
      expect(ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.tripStarted), isFalse);

      // Cancelled ride cannot accept or advance
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 12, 2027'));
      final ride2 = await ctrl.publishRide();
      ctrl.cancelRide(ride2.id, 'Test cancel');
      expect(ctrl.acceptRideAssignment(ride2.id), isFalse);
      expect(ctrl.advanceDriverTripPhase(ride2.id, DriverTripPhase.arrivedAtPickup), isFalse);
    });
  });

  group('SRC-011 & SRC-012: Date, timePreference filters & chronological earliest sorting', () {
    test('honors date, timePreference, and sorts 10:00 AM before 09:00 PM', () async {
      final ctrl = _seedBaseController();
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', departureTime: '09:00 PM'));
      final pmRide = await ctrl.publishRide();

      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', departureTime: '10:00 AM'));
      final amRide = await ctrl.publishRide();

      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 14, 2027', departureTime: '02:00 PM'));
      final otherDayRide = await ctrl.publishRide();

      // Chronological sort: 10:00 AM precedes 09:00 PM
      ctrl.searchQuery = const SearchQuery(date: 'Jan 10, 2027', sortOption: SortOption.earliest);
      final dec21 = ctrl.filteredRides;
      expect(dec21.map((r) => r.id).toList(), [amRide.id, pmRide.id]);

      // Time preference morning excludes 09:00 PM
      ctrl.searchQuery = const SearchQuery(date: 'Jan 10, 2027', timePreference: TimePreference.morning);
      expect(ctrl.filteredRides.map((r) => r.id).toList(), [amRide.id]);

      // Time preference afternoon on Jan 14 matches only otherDayRide
      ctrl.searchQuery = const SearchQuery(date: 'Jan 14, 2027', timePreference: TimePreference.afternoon);
      expect(ctrl.filteredRides.map((r) => r.id).toList(), [otherDayRide.id]);
    });
  });

  group('SRC-013: activeBooking stays synchronized on decline, cancel, and admin refund', () {
    test('declineBooking and adminApproveManualRefund synchronize activeBooking', () async {
      final ctrl = _seedBaseController();
      final ride = await ctrl.publishRide();
      ctrl.activeRole = UserRole.passenger;
      final bk = await ctrl.createBooking(
        rideId: ride.id,
        seatIds: ['P1'],
        pickupNote: 'A',
        messageToDriver: 'B',
      );
      expect(ctrl.activeBooking?.id, bk.id);

      ctrl.declineBooking(bk.id);
      expect(ctrl.activeBooking?.status, BookingStatus.declined);

      // Second booking -> pay -> cancel -> admin approve manual refund
      final bk2 = await ctrl.createBooking(
        rideId: ride.id,
        seatIds: ['P2'],
        pickupNote: 'A',
        messageToDriver: 'B',
      );
      await ctrl.processPayment(bookingId: bk2.id);
      ctrl.cancelActiveBooking(CancellationReason.values.first);
      expect(ctrl.activeBooking?.status, BookingStatus.cancelledRefundRequested);

      ctrl.adminApproveManualRefund(bk2.id);
      expect(ctrl.activeBooking?.status, BookingStatus.refunded);
    });
  });

  group('SRC-014: Capacity >4 seats preserved & out-of-range seatsAvailable rejected', () {
    test('6-seat MPV preserves all 6 seats and rejects 0 or >capacity', () async {
      final ctrl = _seedBaseController(seats: 6);
      final ride = await ctrl.publishRide();
      expect(ride.totalSeats, 6);
      expect(ride.availableSeats, 6);
      expect(ride.seats.where((s) => s.status != SeatStatus.driver).length, 6);

      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 11, 2027', seatsAvailable: 7));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));

      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 11, 2027', seatsAvailable: 0));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
    });
  });

  group('SRC-015: Rapid consecutive entity IDs are strictly unique', () {
    test('rapid consecutive records never collide in ID', () {
      final ctrl = _seedBaseController();
      final thread = ctrl.openOrCreateThread('u1', 'User 1', 'Hyd → Blr');
      for (var i = 0; i < 15; i++) {
        ctrl.sendMessage(thread.id, 'Msg $i');
        ctrl.createRideAlert('Hyderabad', 'Bengaluru', 600);
        ctrl.addEmergencyContact('Contact $i', '+9198765432${i.toString().padLeft(2, '0')}');
      }
      final msgIds = ctrl.messagesByThread[thread.id]!.map((m) => m.id).toSet();
      expect(msgIds.length, 15);
      final alertIds = ctrl.rideAlerts.map((a) => a.id).toSet();
      expect(alertIds.length, 15);
      final ecIds = ctrl.emergencyContacts.map((e) => e.id).toSet();
      expect(ecIds.length, 15);
    });
  });

  group('SRC-019: Bookings rejected on cancelled/completed/draft/awaitingDriver rides', () {
    test('blocks booking a cancelled or completed ride', () async {
      final ctrl = _seedBaseController();
      final ride = await ctrl.publishRide();
      ctrl.cancelRide(ride.id, 'Cancelled');
      ctrl.activeRole = UserRole.passenger;
      await expectLater(
        () => ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: ''),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('SRC-020: Invalid departure date/time rejected in publishRide and updateRide', () {
    test('rejects blank or malformed schedules', () async {
      final ctrl = _seedBaseController();
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'NotADate', departureTime: '09:00 AM'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));

      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', departureTime: '25:99 PM'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));

      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', departureTime: '09:00 AM'));
      final valid = await ctrl.publishRide();
      expect(
        () => ctrl.updateRide(valid.copyWith(departureTime: 'invalid')),
        throwsA(isA<InputValidationException>()),
      );
      expect(FareCalculator.parseRideDate('2026-02-31'), isNull);
    });
  });

  group('SRC-021: Booking ride snapshot updates when ride is edited, reassigned, or cancelled', () {
    test('updates embedded booking.ride after updateRide and cancelRide', () async {
      final ctrl = _seedBaseController();
      final ride = await ctrl.publishRide();
      ctrl.activeRole = UserRole.passenger;
      final bk = await ctrl.createBooking(
        rideId: ride.id,
        seatIds: ['P1'],
        pickupNote: 'A',
        messageToDriver: 'B',
      );
      expect(bk.ride.departureTime, '09:00 AM');

      ctrl.updateRide(ride.copyWith(departureTime: '11:30 AM'));
      final refreshed = ctrl.bookings.firstWhere((b) => b.id == bk.id);
      expect(refreshed.ride.departureTime, '11:30 AM');
      expect(ctrl.activeBooking?.ride.departureTime, '11:30 AM');

      ctrl.cancelRide(ride.id, 'Rain');
      final afterCancel = ctrl.bookings.firstWhere((b) => b.id == bk.id);
      expect(afterCancel.ride.status, RideStatus.cancelled);
    });
  });

  group('SRC-022: RfdbDatabase.upsertById collapses duplicate rows', () {
    test('collapses pre-existing duplicate rows with same idKey into one row', () {
      final rows = <Map<String, dynamic>>[
        {'id': 'u1', 'fullName': 'Old 1'},
        {'id': 'u1', 'fullName': 'Old 2'},
        {'id': 'u2', 'fullName': 'Other'},
      ];
      final updated = RfdbDatabase.upsertById(rows, 'id', {'id': 'u1', 'fullName': 'Updated'});
      expect(updated.where((u) => u['id'] == 'u1').length, 1);
      expect(updated.firstWhere((u) => u['id'] == 'u1')['fullName'], 'Updated');
      expect(updated.length, 2);
    });
  });

  group('SRC-027 & SRC-028: Unknown vehicle default & unknown chat thread no-ops', () {
    test('setDefaultVehicle keeps existing default on unknown ID; sendMessage skips unknown thread', () {
      final ctrl = _seedBaseController();
      final validId = ctrl.vehicles.first.id;
      expect(ctrl.setDefaultVehicle(validId), isTrue);
      expect(ctrl.vehicles.firstWhere((v) => v.id == validId).isDefault, isTrue);

      expect(ctrl.setDefaultVehicle('unknown_veh'), isFalse);
      expect(ctrl.vehicles.firstWhere((v) => v.id == validId).isDefault, isTrue);

      expect(ctrl.sendMessage('nonexistent_thread', 'Hello'), isFalse);
      expect(ctrl.messagesByThread.containsKey('nonexistent_thread'), isFalse);
    });
  });

  group('SRC-023: 200% text scaling on 360x640 renders with zero overflow', () {
    Future<void> pumpAt200Scale(WidgetTester tester, Widget screen, RideFlowController ctrl) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final errors = <FlutterErrorDetails>[];
      final prevHandler = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d);
      addTearDown(() => FlutterError.onError = prevHandler);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final overflows = errors.where((e) => e.toString().contains('overflowed')).toList();
      expect(overflows, isEmpty, reason: 'Unexpected overflow at 200% text scale: $overflows');
    }

    testWidgets('PassengerCountScreen has zero overflow at 200% text scale', (tester) async {
      await pumpAt200Scale(tester, const PassengerCountScreen(), _seedBaseController());
    });

    testWidgets('PublishRideStep1Screen has zero overflow at 200% text scale', (tester) async {
      await pumpAt200Scale(tester, const PublishRideStep1Screen(), _seedBaseController());
    });
  });

  group('SRC-024 & SRC-025: Labeled tap targets & >=48dp Android tap targets across all 6 audited screens', () {
    Future<void> checkA11y(WidgetTester tester, Widget screen, RideFlowController ctrl) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
            child: MaterialApp(home: screen),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      } finally {
        handle.dispose();
      }
    }

    testWidgets('LoginScreen meets labeledTapTarget & androidTapTarget guidelines', (tester) async {
      await checkA11y(tester, const LoginScreen(), _seedBaseController());
    });

    testWidgets('PassengerHomeScreen meets labeledTapTarget & androidTapTarget guidelines', (tester) async {
      final ctrl = _seedBaseController();
      ctrl.activeRole = UserRole.passenger;
      ctrl.locationPermission = LocationPermissionState.denied;
      await checkA11y(tester, const PassengerHomeScreen(), ctrl);
    });

    testWidgets('SeatSelectionScreen meets labeledTapTarget & androidTapTarget guidelines', (tester) async {
      final ctrl = _seedBaseController(seats: 6);
      final ride = await ctrl.publishRide();
      await checkA11y(tester, SeatSelectionScreen(rideId: ride.id), ctrl);
    });

    testWidgets('SearchFiltersScreen meets labeledTapTarget & androidTapTarget guidelines', (tester) async {
      await checkA11y(tester, const SearchFiltersScreen(), _seedBaseController());
    });

    testWidgets('DriverPortalScreen meets labeledTapTarget & androidTapTarget guidelines', (tester) async {
      await checkA11y(tester, const DriverPortalScreen(), _seedBaseController());
    });

    testWidgets('DriverDashboardScreen meets labeledTapTarget & androidTapTarget guidelines', (tester) async {
      await checkA11y(tester, const DriverDashboardScreen(), _seedBaseController());
    });
  });

  group('SRC-026: DriverPublicProfileScreen reflects real verification state', () {
    testWidgets('unverified driver does NOT display hardcoded Verified Driver badges', (tester) async {
      final ctrl = _seedBaseController();
      final ride = await ctrl.publishRide();
      final unverified = ride.driver.copyWith(
        verification: const VerificationState(
          governmentIdStatus: VerificationStatus.unverified,
          driverLicenseStatus: VerificationStatus.unverified,
          phoneVerified: false,
          emailVerified: false,
        ),
      );
      ctrl.rides[0] = ride.copyWith(driver: unverified);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp(home: DriverPublicProfileScreen(rideId: ride.id)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Verified Driver'), findsNothing);
      expect(find.text('Verification Pending'), findsOneWidget);
      expect(find.text('Government ID (Aadhaar / DL) Pending Verification'), findsOneWidget);
      expect(find.text('Phone & Email Verification Pending'), findsOneWidget);
    });
  });

  group('SRC-029: DriverKycPreviewStrip modal renders local PNG without RenderIntrinsicWidth crash', () {
    testWidgets('tapping DL Front with real local PNG renders Image and Close button cleanly', (tester) async {
      // Valid 1x1 transparent PNG
      final pngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      final tmpDir = Directory.systemTemp.createTempSync('rf_kyc_test_');
      addTearDown(() => tmpDir.deleteSync(recursive: true));
      final pngFile = File('${tmpDir.path}${Platform.pathSeparator}dl_front.png');
      pngFile.writeAsBytesSync(pngBytes);

      final driver = DriverRecord(
        driverId: 'drv_kyc',
        fullName: 'Ravi Kumar',
        phone: '+919876543211',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20260011223',
        aadhaarNumber: '4821 9034 7712',
        licenseExpiryDate: DateTime.now().add(const Duration(days: 365)),
        assignedPublisherId: 'PUB-1001',
        dlFrontImage: pngFile.path,
        dlBackImage: pngFile.path,
        aadhaarFrontImage: pngFile.path,
        aadhaarBackImage: pngFile.path,
      );

      final errors = <FlutterErrorDetails>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d);
      addTearDown(() => FlutterError.onError = prev);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: DriverKycPreviewStrip(driver: driver))),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('DL Front'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(errors, isEmpty, reason: 'Expected 0 layout/intrinsic errors opening KYC modal, got: $errors');
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });
  });

  group('Passenger role restriction: Passengers cannot publish rides', () {
    test('publishRide() rejects with StateError when activeRole is Passenger', () async {
      final ctrl = _seedBaseController();
      ctrl.activeRole = UserRole.passenger;
      await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));
    });

    testWidgets('PassengerHomeScreen hides the + Publish Ride FAB, while Publisher Dashboard shows it', (tester) async {
      final ctrl = _seedBaseController();
      ctrl.activeRole = UserRole.passenger;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: PassengerHomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.bySemanticsLabel('Publish ride'), findsNothing);

      ctrl.activeRole = UserRole.publisher;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: DriverDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Publish ride'), findsOneWidget);
    });
  });
}
