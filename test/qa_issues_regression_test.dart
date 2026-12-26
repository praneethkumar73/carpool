import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/kyc_document_ocr_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/features/driver/publish_ride_screens.dart';
import 'package:carpool/utils/validators.dart';

RideFlowController _createControllerWithApprovedVehicle({
  KycDocumentOcrService? ocrService,
  bool addApprovedDriver = false,
}) {
  final ctrl = RideFlowController(kycOcrService: ocrService, autoLoadSession: false);
  ctrl.isAuthenticated = true;
  ctrl.currentUser = const UserProfile(
    id: 'u_qa_pub_1',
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
    phone: '+91 98765 43210',
  );
  ctrl.addVehicleWithCompliance(
    make: 'Toyota',
    model: 'Innova Hycross',
    color: 'Silver',
    plate: 'TS 09 AB 4567',
    rcNumber: 'RC-TS09-4567',
    insuranceExpiry: '2028-12-31',
    pucExpiry: '2028-06-30',
    totalPassengerSeats: 4,
  );
  ctrl.adminApproveVehicle(ctrl.vehicles.first.id);
  ctrl.updatePublishDraft((d) => d.copyWith(
        selectedVehicleId: ctrl.vehicles.first.id,
        selectedDriverId: '',
        seatsAvailable: 4,
        pricePerSeat: 600,
      ));
  if (addApprovedDriver) {
    ctrl.drivers = [
      DriverRecord(
        driverId: 'drv_test_1',
        fullName: 'Kiran Rao',
        phone: '+919876500011',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20260011223',
        aadhaarNumber: '4821 9034 7712',
        licenseExpiryDate: DateTime.now().add(const Duration(days: 730)),
        assignedPublisherId: ctrl.activePublisherId,
        approvalStatus: DriverApprovalStatus.approved,
        isShiftActive: false, // Even offline or unaccepted!
      ),
    ];
  }
  return ctrl;
}

void main() {
  group('SRC-001 (POL-006): Publish & book without driver or driver acceptance', () {
    test('approved vehicle publishes immediately WITHOUT any driver selected and allows booking', () async {
      final ctrl = _createControllerWithApprovedVehicle(addApprovedDriver: false);
      expect(ctrl.drivers, isEmpty);

      final ride = await ctrl.publishRide();
      expect(ride.status, RideStatus.published);
      expect(ride.assignedDriverId, isEmpty);
      expect(ctrl.filteredRides.any((r) => r.id == ride.id), isTrue);

      ctrl.activeRole = UserRole.passenger;
      final booking = await ctrl.createBooking(
        rideId: ride.id,
        seatIds: ['P1'],
        pickupNote: 'Hitec City',
        messageToDriver: 'On time',
      );
      expect(booking.rideId, ride.id);
      expect(booking.seatIds, ['P1']);
    });

    test('selected-driver ride publishes immediately without waiting for driver acceptance', () async {
      final ctrl = _createControllerWithApprovedVehicle(addApprovedDriver: true);
      ctrl.updatePublishDraft((d) => d.copyWith(selectedDriverId: 'drv_test_1'));

      final ride = await ctrl.publishRide();
      expect(ride.status, RideStatus.published);
      expect(ride.assignedDriverId, 'drv_test_1');
      expect(ctrl.filteredRides.any((r) => r.id == ride.id), isTrue);
    });

    testWidgets('RidePreviewScreen keeps Publish button ENABLED when no driver is selected', (tester) async {
      final ctrl = _createControllerWithApprovedVehicle(addApprovedDriver: false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: RidePreviewScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final publishBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Publish'));
      expect(publishBtn.onPressed, isNotNull, reason: 'Publish must be enabled with approved vehicle even without driver');
    });
  });

  group('SRC-002 (POL-004): Global min/max fare bounds completely removed', () {
    test('allows route-specific fares below ₹200 and above ₹2,000, while rejecting <= ₹0', () async {
      final ctrl = _createControllerWithApprovedVehicle();

      // Low short-hop fare (₹80)
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 10, 2027', departureTime: '08:00 AM', pricePerSeat: 80));
      final lowRide = await ctrl.publishRide();
      expect(lowRide.pricePerSeat, 80);
      expect(ctrl.filteredRides.any((r) => r.id == lowRide.id), isTrue);

      // High long-distance fare (₹4,500) on a non-conflicting schedule
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 11, 2027', departureTime: '08:00 AM', pricePerSeat: 4500));
      final highRide = await ctrl.publishRide();
      expect(highRide.pricePerSeat, 4500);
      expect(ctrl.filteredRides.any((r) => r.id == highRide.id), isTrue);

      // Zero or negative fare is still rejected
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 12, 2027', pricePerSeat: 0));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
      ctrl.updatePublishDraft((d) => d.copyWith(date: 'Jan 12, 2027', pricePerSeat: -50));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
    });
  });

  group('SRC-003: Idempotent payment processing (no duplicate ledger entries)', () {
    test('repeated sequential and concurrent processPayment calls create ONLY ONE ledger entry', () async {
      final ctrl = _createControllerWithApprovedVehicle();
      final ride = await ctrl.publishRide();
      ctrl.activeRole = UserRole.passenger;
      final bk = await ctrl.createBooking(
        rideId: ride.id,
        seatIds: ['P1'],
        pickupNote: 'Pickup',
        messageToDriver: 'Hi',
      );

      // Concurrent double-invocation
      final results = await Future.wait([
        ctrl.processPayment(bookingId: bk.id),
        ctrl.processPayment(bookingId: bk.id),
      ]);
      expect(results.where((r) => r).length, 1);

      // Subsequent repeated call after confirmation
      final third = await ctrl.processPayment(bookingId: bk.id);
      expect(third, isTrue);

      final paymentRows = ctrl.transactions
          .where((t) => t.bookingId == bk.id && t.type == TransactionType.payment)
          .toList();
      expect(paymentRows.length, 1, reason: 'Must NEVER create duplicate payment ledger entries for one booking');
    });
  });

  group('SRC-004: Strict seat existence & sequential double-booking protection', () {
    test('rejects nonexistent seats, driver seat D1, empty seats, and duplicate seat bookings', () async {
      final ctrl = _createControllerWithApprovedVehicle();
      final ride = await ctrl.publishRide();
      ctrl.activeRole = UserRole.passenger;

      // Nonexistent seats and driver seat must fail
      for (final badSeats in [
        <String>[],
        ['P99'],
        ['X1'],
        ['D1'],
        ['P1', 'P1'],
      ]) {
        await expectLater(
          () => ctrl.createBooking(rideId: ride.id, seatIds: badSeats, pickupNote: '', messageToDriver: ''),
          throwsA(isA<InputValidationException>()),
          reason: 'Should reject invalid seat selection $badSeats',
        );
      }
      expect(ctrl.bookings, isEmpty);

      // First booking of P1 succeeds and locks P1
      final bk1 = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
      await ctrl.processPayment(bookingId: bk1.id);
      expect(ctrl.getRideById(ride.id).availableSeats, 3);

      // Sequential second booking of already-confirmed seat P1 MUST FAIL!
      await expectLater(
        () => ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: ''),
        throwsA(isA<StateError>()),
      );
      expect(ctrl.bookings.length, 1);

      // Booking a different available seat P2 succeeds
      final bk2 = await ctrl.createBooking(rideId: ride.id, seatIds: ['P2'], pickupNote: '', messageToDriver: '');
      expect(bk2.seatIds, ['P2']);
      expect(ctrl.getRideById(ride.id).availableSeats, 2);

      // Cancelling bk1 releases seat P1 so it can be booked again
      ctrl.activeBooking = bk1;
      ctrl.cancelActiveBooking(CancellationReason.changeOfPlans);
      final bk3 = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
      expect(bk3.seatIds, ['P1']);
    });
  });

  group('Issue #5: Pre-Admin Driver KYC OCR verification (rejects keyboard / mismatched photos)', () {
    test('rejects keyboard/random photo immediately before Admin approval queue', () async {
      final keyboardOcr = KycDocumentOcrService(
        textExtractor: (_) async => 'ESC F1 F2 QWERTY ASDFG CTRL ALT SHIFT',
      );
      final ctrl = _createControllerWithApprovedVehicle(ocrService: keyboardOcr);

      final err = await ctrl.addDriverByPublisher(
        fullName: 'Ravi Kumar',
        phone: '+91 98765 43211',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20260011223',
        aadhaarNumber: '4821 9034 7712',
        expiryDate: DateTime.now().add(const Duration(days: 730)),
        dlFrontImage: '/tmp/keyboard_dl.jpg',
        dlBackImage: '/tmp/keyboard_dl_b.jpg',
        aadhaarFrontImage: '/tmp/keyboard_aad.jpg',
        aadhaarBackImage: '/tmp/keyboard_aad_b.jpg',
      );

      expect(err, isNotNull);
      expect(err, contains('NOT found'));
      expect(ctrl.drivers, isEmpty, reason: 'Keyboard photo must be rejected BEFORE reaching Admin queue');
    });

    test('rejects mismatched Aadhaar photo even when DL photo matches', () async {
      final mismatchAadhaarOcr = KycDocumentOcrService(
        textExtractor: (path) async {
          if (path.contains('dl')) return 'DRIVING LICENCE UNION OF INDIA TS09 20260011223';
          return 'GOVERNMENT OF INDIA AADHAAR 9999 8888 7777';
        },
      );
      final ctrl = _createControllerWithApprovedVehicle(ocrService: mismatchAadhaarOcr);

      final err = await ctrl.addDriverByPublisher(
        fullName: 'Ravi Kumar',
        phone: '+91 98765 43211',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20260011223',
        aadhaarNumber: '4821 9034 7712',
        expiryDate: DateTime.now().add(const Duration(days: 730)),
        dlFrontImage: '/tmp/dl_front.jpg',
        dlBackImage: '/tmp/dl_back.jpg',
        aadhaarFrontImage: '/tmp/aad_front.jpg',
        aadhaarBackImage: '/tmp/aad_back.jpg',
      );

      expect(err, isNotNull);
      expect(err, contains('Aadhaar number'));
      expect(ctrl.drivers, isEmpty);
    });

    test('accepts matching DL & Aadhaar photos (including OCR O/0 tolerance) and queues for Admin', () async {
      final matchingOcr = KycDocumentOcrService(
        textExtractor: (path) async {
          if (path.contains('dl')) return 'INDIAN UNION DRIVING LICENCE TS09 2O26OO11223';
          return 'GOVERNMENT OF INDIA UIDAI AADHAAR 4821 9034 7712';
        },
      );
      final ctrl = _createControllerWithApprovedVehicle(ocrService: matchingOcr);

      final err = await ctrl.addDriverByPublisher(
        fullName: 'Ravi Kumar',
        phone: '+91 98765 43211',
        homeTerminal: 'Hyderabad',
        licenseNumber: 'TS09 20260011223',
        aadhaarNumber: '4821 9034 7712',
        expiryDate: DateTime.now().add(const Duration(days: 730)),
        dlFrontImage: '/tmp/dl_front.jpg',
        dlBackImage: '/tmp/dl_back.jpg',
        aadhaarFrontImage: '/tmp/aad_front.jpg',
        aadhaarBackImage: '/tmp/aad_back.jpg',
      );

      expect(err, isNull);
      expect(ctrl.drivers.length, 1);
      expect(ctrl.drivers.first.approvalStatus, DriverApprovalStatus.pendingVerification);
    });
  });

  group('Issue #6: Calendar pop-up on Publish Ride Step 2', () {
    testWidgets('tapping Departure Date opens Material Calendar DatePickerDialog', (tester) async {
      final ctrl = _createControllerWithApprovedVehicle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: PublishRideStep2Screen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tap to open calendar'));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(find.byType(CalendarDatePicker), findsOneWidget);
    });
  });
}
