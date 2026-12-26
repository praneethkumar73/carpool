import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/fare_calculator.dart';
import 'package:carpool/core/services/kyc_document_ocr_service.dart';
import 'package:carpool/core/services/location_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';
import 'package:carpool/core/storage/session_state_store.dart';
import 'package:carpool/core/theme/rideflow_visuals.dart';
import 'package:carpool/features/driver/driver_management_screens.dart';
import 'package:carpool/features/driver/kyc_upload_widget.dart';
import 'package:carpool/features/driver/publish_ride_screens.dart';
import 'package:carpool/features/profile/profile_screens_part1.dart';
import 'package:carpool/features/search/search_screens_part1.dart';
import 'package:carpool/features/search/search_screens_part2.dart';
import 'package:carpool/routing/app_router.dart';
import 'package:carpool/utils/validators.dart';

class _PassOcr extends KycDocumentOcrService {
  const _PassOcr();
}

String _fmtDate(DateTime dt) => DateFormat('MMM dd, yyyy').format(dt);

RideFlowController _makeAuthenticatedPublisher({int seats = 4, bool addDriver = true}) {
  final ctrl = RideFlowController(kycOcrService: _PassOcr(), autoLoadSession: false);
  ctrl.isAuthenticated = true;
  ctrl.currentUser = const UserProfile(
    id: 'u_dev_pub_1',
    firstName: 'Prem',
    lastName: 'Reddy',
    email: 'prem.reddy@rideflow.in',
    phone: '+919876543210',
    city: 'Hyderabad',
    role: UserRole.publisher,
  );
  ctrl.activeRole = UserRole.publisher;
  ctrl.createPublisherAccount(
    companyName: 'Deccan Mobility',
    ownerName: 'Prem Reddy',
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
        date: _fmtDate(DateTime.now().add(const Duration(days: 3))),
        departureTime: '09:00 AM',
        seatsAvailable: seats > 4 ? 4 : seats,
        pricePerSeat: 550.0,
      ));
  return ctrl;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SRC-004 & SRC-021: Stale decline protection, booking confirmation guards & seat sync', () {
    test('re-declining an already-declined booking NEVER frees a seat now held by Booking B; approveBooking blocks resurrection and cancelled rides', () async {
      final ctrl = _makeAuthenticatedPublisher(seats: 4);
      final ride = await ctrl.publishRide();
      ctrl.activeRole = UserRole.passenger;

      final bkA = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: 'A', messageToDriver: '');
      expect(ctrl.declineBooking(bkA.id), isTrue);
      // Declining again is rejected
      expect(ctrl.declineBooking(bkA.id), isFalse);
      // Resurrecting a declined booking is rejected
      expect(ctrl.approveBooking(bkA.id), isFalse);

      // Booking B now takes P1
      final bkB = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: 'B', messageToDriver: '');
      expect(ctrl.approveBooking(bkB.id), isTrue);
      expect(ctrl.getRideById(ride.id).seats.firstWhere((s) => s.seatId == 'P1').status, SeatStatus.booked);

      // Stale decline on A must NOT free P1 held by B!
      expect(ctrl.declineBooking(bkA.id), isFalse);
      expect(ctrl.getRideById(ride.id).seats.firstWhere((s) => s.seatId == 'P1').status, SeatStatus.booked);
      expect(ctrl.getRideById(ride.id).availableSeats, 3);

      // SRC-021: Booking C taking P2 also synchronizes embedded ride.availableSeats in Booking B!
      final bkC = await ctrl.createBooking(rideId: ride.id, seatIds: ['P2'], pickupNote: 'C', messageToDriver: '');
      expect(ctrl.bookings.firstWhere((b) => b.id == bkB.id).ride.availableSeats, 2);

      // Cancelling ride blocks approving pending Booking C
      ctrl.cancelRide(ride.id, 'Rain');
      expect(ctrl.approveBooking(bkC.id), isFalse);
    });
  });

  group('SRC-006: Midnight-crossing schedule overlap protection', () {
    test('rejects Jan 1 12:30 AM ride overlapping Dec 31 11:30 PM ride on same vehicle/driver', () async {
      final ctrl = _makeAuthenticatedPublisher();
      final day1 = DateTime.now().add(const Duration(days: 5));
      final day2 = day1.add(const Duration(days: 1));

      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(day1), departureTime: '11:30 PM'));
      await ctrl.publishRide();

      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(day2), departureTime: '12:30 AM'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));
    });
  });

  group('SRC-007, SRC-010, SRC-030: Strict driver trip progression, unassigned completion block, and ongoing/terminal edit guards', () {
    test('unassigned ride cannot complete; assigned published ride cannot skip to completed; revoked driver cannot complete ongoing ride', () async {
      final ctrl = _makeAuthenticatedPublisher(addDriver: false);
      final unassignedRide = await ctrl.publishRide();
      expect(ctrl.completeRide(unassignedRide.id), isFalse);
      expect(ctrl.getRideById(unassignedRide.id).status, RideStatus.published);

      final ctrl2 = _makeAuthenticatedPublisher(addDriver: true);
      final assignedRide = await ctrl2.publishRide();
      // Cannot skip directly from assigned -> tripCompleted
      expect(ctrl2.completeRide(assignedRide.id), isFalse);
      expect(ctrl2.advanceDriverTripPhase(assignedRide.id, DriverTripPhase.tripStarted), isFalse);
      // Must follow assigned -> arrivedAtPickup -> tripStarted
      expect(ctrl2.advanceDriverTripPhase(assignedRide.id, DriverTripPhase.arrivedAtPickup), isTrue);
      expect(ctrl2.advanceDriverTripPhase(assignedRide.id, DriverTripPhase.tripStarted), isTrue);
      expect(ctrl2.getRideById(assignedRide.id).status, RideStatus.ongoing);

      // SRC-010: Ongoing ride cannot reject assignment
      expect(ctrl2.rejectRideAssignment(assignedRide.id, 'Busy'), isFalse);
      expect(ctrl2.getRideById(assignedRide.id).assignedDriverId, 'drv_1');

      // SRC-010: Editing ongoing ride with stale published copy preserves ongoing status & driverPhase!
      ctrl2.updateRide(assignedRide.copyWith(pricePerSeat: 620.0));
      expect(ctrl2.getRideById(assignedRide.id).status, RideStatus.ongoing);
      expect(ctrl2.getRideById(assignedRide.id).pricePerSeat, 620.0);

      // SRC-007: Suspending driver mid-trip blocks completing trip until re-approved
      ctrl2.adminSuspendDriver('drv_1', 'Safety review');
      expect(ctrl2.completeRide(assignedRide.id), isFalse);
      ctrl2.adminApproveDriver('drv_1');
      expect(ctrl2.completeRide(assignedRide.id), isTrue);
      expect(ctrl2.getRideById(assignedRide.id).status, RideStatus.completed);

      // SRC-010: Editing completed or cancelled ride throws StateError
      expect(() => ctrl2.updateRide(ctrl2.getRideById(assignedRide.id).copyWith(pricePerSeat: 700)), throwsA(isA<StateError>()));
    });

    testWidgets('ActiveTripMapScreen disables Arrive & Complete Trip on unassigned ride', (tester) async {
      final ctrl = _makeAuthenticatedPublisher(addDriver: false);
      final ride = await ctrl.publishRide();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp(home: ActiveTripMapScreen(rideId: ride.id)),
        ),
      );
      await tester.pump();
      expect(find.text('Assign Driver & Start Trip First'), findsOneWidget);
      final btn = tester.widget<ElevatedButton>(find.byType(ElevatedButton).first);
      expect(btn.onPressed, isNull);
    });
  });

  group('SRC-020 (QA-DEC-20261225-HORIZON-001): 3-month configurable advance horizon & invalid date rejection', () {
    test('rejects invalid calendar dates, past dates, and cutoff + 1 day; accepts exact 3-month cutoff and respects Admin config', () async {
      final ctrl = _makeAuthenticatedPublisher();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final exactCutoff = FareCalculator.addCalendarMonths(today, 3);
      final overCutoff = exactCutoff.add(const Duration(days: 1));
      final pastDay = today.subtract(const Duration(days: 1));

      // Invalid calendar dates
      for (final bad in ['2027-02-29', '2026-04-31', '2026-13-01']) {
        expect(FareCalculator.parseRideDate(bad), isNull, reason: 'Invalid calendar date $bad must fail');
      }

      // Past date rejected
      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(pastDay), departureTime: '09:00 AM'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));

      // Cutoff + 1 day rejected
      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(overCutoff), departureTime: '09:00 AM'));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));

      // Exact 3-month cutoff accepted!
      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(exactCutoff), departureTime: '09:00 AM'));
      final cutoffRide = await ctrl.publishRide();
      expect(cutoffRide.status, RideStatus.published);

      // Admin extends window to 6 months -> 5 months ahead now accepted!
      ctrl.adminUpdatePlatformConfig(ctrl.platformConfig.copyWith(maxAdvanceBookingMonths: 6));
      final fiveMonths = FareCalculator.addCalendarMonths(today, 5);
      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(fiveMonths), departureTime: '09:00 AM'));
      final extendedRide = await ctrl.publishRide();
      expect(extendedRide.status, RideStatus.published);
    });

    testWidgets('PublishRideStep2Screen opens date picker gracefully even with 366-day far-future stale draft', (tester) async {
      final ctrl = _makeAuthenticatedPublisher();
      final farFuture = DateTime.now().add(const Duration(days: 366));
      ctrl.updatePublishDraft((d) => d.copyWith(date: _fmtDate(farFuture)));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: PublishRideStep2Screen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tap to open calendar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });
  });

  group('SRC-032 (QA-DEC-20261225-SEAT-RIGHT-001): India Right-Hand Drive Seat Map', () {
    testWidgets('defaultSeatLayout & TopDownSeatSelector render DRV on the RIGHT and P1 on the LEFT', (tester) async {
      final seats = defaultSeatLayout(totalPassengerSeats: 4);
      final drv = seats.firstWhere((s) => s.seatId == 'D1');
      final p1 = seats.firstWhere((s) => s.seatId == 'P1');
      expect(drv.row, 0);
      expect(drv.column, 2);
      expect(p1.row, 0);
      expect(p1.column, 0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TopDownSeatSelector(seats: seats, selectedSeatIds: const {'P1'}, onToggleSeat: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final drvCenter = tester.getCenter(find.text('DRV'));
      final p1Center = tester.getCenter(find.text('P1'));
      expect(drvCenter.dx, greaterThan(p1Center.dx), reason: 'India RHD driver seat must be on the RIGHT of P1');
    });
  });

  group('SRC-035 (QA-DEC-20261225-PUBLISHER-BOOK-001): Publisher Role Booking Blocked', () {
    testWidgets('blocks booking in Publisher role (controller & SeatSelectionScreen) and permits after switching to Passenger', (tester) async {
      final ctrl = _makeAuthenticatedPublisher();
      final ride = await ctrl.publishRide();

      // Controller rejects booking while activeRole == publisher
      await expectLater(
        () => ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: ''),
        throwsA(isA<StateError>()),
      );

      // UI disables booking and offers Switch to Passenger Role
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp(home: SeatSelectionScreen(rideId: ride.id)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Publisher Role Cannot Book Seats'), findsOneWidget);
      expect(find.text('Booking Blocked'), findsOneWidget);

      // Switch to Passenger -> booking succeeds
      await ctrl.switchRole(UserRole.passenger);
      final bk = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
      expect(bk.rideId, ride.id);
    });
  });

  group('SRC-031, SRC-033, SRC-034 & REQ-OWNER-11: Edit Ride fare validation, decimals, switch label & seat resize', () {
    testWidgets('EditRideDetailsScreen preserves decimal fare, validates <= 0, updates switch subtitle, and resizes offered seats safely', (tester) async {
      final ctrl = _makeAuthenticatedPublisher(seats: 6);
      ctrl.updatePublishDraft((d) => d.copyWith(pricePerSeat: 550.50, seatsAvailable: 4));
      final ride = await ctrl.publishRide();

      // Book 2 seats as passenger
      ctrl.activeRole = UserRole.passenger;
      await ctrl.createBooking(rideId: ride.id, seatIds: ['P1', 'P2'], pickupNote: '', messageToDriver: '');
      ctrl.activeRole = UserRole.publisher;

      // Controller rejects <= 0 fare and shrinking seats below booked count (2)
      expect(() => ctrl.updateRide(ride.copyWith(pricePerSeat: 0)), throwsA(isA<InputValidationException>()));
      expect(() => ctrl.updateRide(ride.copyWith(pricePerSeat: -10)), throwsA(isA<InputValidationException>()));
      expect(() => ctrl.updateRide(ride.copyWith(totalSeats: 1)), throwsA(isA<InputValidationException>()));
      expect(() => ctrl.updateRide(ride.copyWith(totalSeats: 7)), throwsA(isA<InputValidationException>()));

      // Growing seats to 6 preserves the 2 booked seats and yields 4 available!
      ctrl.updateRide(ctrl.getRideById(ride.id).copyWith(totalSeats: 6));
      final resized = ctrl.getRideById(ride.id);
      expect(resized.totalSeats, 6);
      expect(resized.availableSeats, 4);
      expect(resized.seats.where((s) => s.status == SeatStatus.booked).length, 2);

      // Widget check: preserves 550.50 without rounding & dynamic Instant Confirmation subtitle
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp(home: EditRideDetailsScreen(rideId: ride.id)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('550.50'), findsOneWidget);
      expect(find.text('Instant Confirmation'), findsOneWidget);
      expect(find.textContaining('Instant confirmation enabled'), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.textContaining('Manual approval required'), findsOneWidget);
    });
  });

  group('SRC-015, SRC-028, SRC-036, SRC-037, SRC-038, SRC-039, SRC-040, SRC-041, SRC-042, SRC-043, SRC-044, SRC-045, SRC-046, SRC-047, SRC-048', () {
    test('SRC-015: Rapid Admin approval/rejection notifications have strictly unique IDs', () {
      final ctrl = _makeAuthenticatedPublisher();
      for (var i = 0; i < 10; i++) {
        ctrl.adminApproveVehicle(ctrl.vehicles.first.id);
        ctrl.adminRejectDriver('drv_1', 'Note $i');
      }
      final ids = ctrl.notifications.map((n) => n.id).toSet();
      expect(ids.length, ctrl.notifications.length);
    });

    test('SRC-036 & SRC-039: Full state persists across restart & unknown persisted ride status fails closed to draft', () async {
      final ctrl1 = _makeAuthenticatedPublisher();
      await ctrl1.hydrateFromStorage();
      final th = ctrl1.openOrCreateThread('p_99', 'Sanya Verma', 'Hyd → Blr');
      ctrl1.sendMessage(th.id, 'See you at pickup');
      ctrl1.createRideAlert('Hyderabad', 'Bengaluru', 800);
      ctrl1.addEmergencyContact('Mom', '+919876543299');
      ctrl1.setLiveLocationShared(false);
      ctrl1.setPushNotificationsEnabled(false);
      ctrl1.setTripOffersEnabled(true);
      ctrl1.adminUpdatePlatformConfig(ctrl1.platformConfig.copyWith(maxAdvanceBookingMonths: 5));
      ctrl1.submitReview(rating: 5, tags: const ['Safe'], comment: 'Smooth ride');
      await ctrl1.saveFullStateNow();

      // Restart into fresh controller
      final ctrl2 = RideFlowController(autoLoadSession: false);
      await ctrl2.hydrateFromStorage();
      expect(ctrl2.chatThreads.length, 1);
      expect(ctrl2.messagesForThread(th.id).length, 1);
      expect(ctrl2.rideAlerts.length, 1);
      expect(ctrl2.emergencyContacts.length, 1);
      expect(ctrl2.reviews.length, 1);
      expect(ctrl2.liveLocationShared, isFalse);
      expect(ctrl2.pushNotificationsEnabled, isFalse);
      expect(ctrl2.tripOffersEnabled, isTrue);
      expect(ctrl2.platformConfig.maxAdvanceBookingMonths, 5);

      // SRC-039: Inject corrupted ride status "QA-UNKNOWN" into SharedPreferences -> must deserialize as draft!
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonDecode(prefs.getString('rf_full_state_v1')!) as Map<String, dynamic>;
      raw['rides'] = [
        {
          'id': 'ride_corrupt',
          'status': 'QA-UNKNOWN-STATUS',
          'departureDate': 'Jan 20, 2027',
          'departureTime': '09:00 AM',
          'pricePerSeat': 500,
          'totalSeats': 4,
          'availableSeats': 4,
        }
      ];
      await prefs.setString('rf_full_state_v1', jsonEncode(raw));
      final loaded = await SessionStateStore.load();
      expect(loaded!.rides.first.status, RideStatus.draft);
    });

    test('SRC-037: Logged-out controller blocks bookings, publishing, profile updates, chat sends & admin mutations', () async {
      final ctrl = _makeAuthenticatedPublisher();
      final ride = await ctrl.publishRide();
      final th = ctrl.openOrCreateThread('p_1', 'Ravi', 'Hyd → Pune');
      await ctrl.logout();

      await expectLater(() => ctrl.publishRide(), throwsA(isA<StateError>()));
      await expectLater(() => ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: '', messageToDriver: ''), throwsA(isA<StateError>()));
      await expectLater(
        () => ctrl.updateProfile(const UserProfile(id: 'u', firstName: 'A', lastName: 'B', email: 'a@b.com', phone: '9876543210', city: 'Hyd')),
        throwsA(isA<StateError>()),
      );
      expect(ctrl.sendMessage(th.id, 'Hi'), isFalse);
      expect(() => ctrl.adminUpdatePlatformConfig(const PlatformConfig()), throwsA(isA<StateError>()));
      expect(() => ctrl.adminToggleAccountSuspension('acc_1'), throwsA(isA<StateError>()));
    });

    testWidgets('SRC-037 & SRC-047: Unauthenticated protected routes redirect to /login; Back on restored root subpage never throws GoError', (tester) async {
      final ctrl = RideFlowController(autoLoadSession: false);
      ctrl.hasCompletedOnboarding = true;
      ctrl.isAuthenticated = false;

      final loggedOutRouter = createRideFlowRouter(controller: ctrl, initialLocation: '/admin');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp.router(routerConfig: loggedOutRouter),
        ),
      );
      await tester.pumpAndSettle();
      expect(loggedOutRouter.routerDelegate.currentConfiguration.uri.path, '/login');

      // SRC-047: Authenticated root subpage (/settings) pressing Back falls back to role home without GoError!
      ctrl.isAuthenticated = true;
      ctrl.activeRole = UserRole.passenger;
      ctrl.currentUser = const UserProfile(id: 'u1', firstName: 'Asha', lastName: 'Rao', email: 'asha@rideflow.in', phone: '+919876543210', city: 'Hyd');
      final subpageRouter = createRideFlowRouter(controller: ctrl, initialLocation: '/settings');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: MaterialApp.router(routerConfig: subpageRouter),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(subpageRouter.routerDelegate.currentConfiguration.uri.path, '/home');
    });

    test('SRC-038 & SRC-048: Offline profile edits persist across logout + re-login & updateProfile validates inputs', () async {
      final ctrl = RideFlowController(autoLoadSession: false);
      await ctrl.registerUser(
        firstName: 'Asha',
        lastName: 'Verma',
        email: 'asha.offline@rideflow.in',
        phone: '9876543211',
        city: 'Mumbai',
        password: 'Password123',
        role: UserRole.passenger,
      );

      // SRC-048: Rejects invalid email/phone/name
      await expectLater(() => ctrl.updateProfile(ctrl.currentUser.copyWith(email: 'bad-email')), throwsA(isA<InputValidationException>()));
      await expectLater(() => ctrl.updateProfile(ctrl.currentUser.copyWith(phone: '12345')), throwsA(isA<InputValidationException>()));
      await expectLater(() => ctrl.updateProfile(ctrl.currentUser.copyWith(firstName: 'A', lastName: '')), throwsA(isA<InputValidationException>()));

      // SRC-038: Valid offline profile edit persists across logout + sign-in!
      await ctrl.updateProfile(ctrl.currentUser.copyWith(
        firstName: 'AshaUpdated',
        bio: 'Verified daily commuter',
        city: 'Pune',
        preferences: const TravelPreferences(music: false, petsAllowed: false),
      ));
      await ctrl.logout();
      await ctrl.signInWithIdentifier('asha.offline@rideflow.in', 'Password123');
      expect(ctrl.currentUser.firstName, 'AshaUpdated');
      expect(ctrl.currentUser.bio, 'Verified daily commuter');
      expect(ctrl.currentUser.city, 'Pune');
      expect(ctrl.currentUser.preferences.music, isFalse);
    });

    test('SRC-028, SRC-040, SRC-041, SRC-042, SRC-043, SRC-044, SRC-045 (with DEC-OWNER-08 Aadhaar mandatory)', () async {
      final ctrl = _makeAuthenticatedPublisher(addDriver: false);

      // SRC-028: Blank chat participant rejected
      expect(() => ctrl.openOrCreateThread('', '', 'Hyd'), throwsA(isA<InputValidationException>()));

      // SRC-040: Driverless ride cannot be reviewed
      final driverlessRide = await ctrl.publishRide();
      ctrl.activeRole = UserRole.passenger;
      await ctrl.createBooking(rideId: driverlessRide.id, seatIds: ['P1'], pickupNote: '', messageToDriver: '');
      expect(
        () => ctrl.submitReview(rating: 5, tags: const [], comment: 'Test'),
        throwsA(isA<StateError>()),
      );
      ctrl.activeRole = UserRole.publisher;

      // SRC-041: One-sided swap clears previous non-null side
      ctrl.selectOrigin(LocationService.curatedIndianPlaces.first);
      expect(ctrl.searchQuery.origin, isNotNull);
      expect(ctrl.searchQuery.destination, isNull);
      ctrl.swapOriginAndDestination();
      expect(ctrl.searchQuery.origin, isNull);
      expect(ctrl.searchQuery.destination, isNotNull);

      // SRC-042: Whitespace-padded origin/destination still matches published ride
      ctrl.searchQuery = const SearchQuery(
        origin: LocationPoint(name: '  BKC  ', address: '', city: '  Mumbai  ', latitude: 19.06, longitude: 72.86),
        destination: LocationPoint(name: '  Hinjewadi  ', address: '', city: '  Pune  ', latitude: 18.59, longitude: 73.73),
      );
      expect(ctrl.filteredRides.any((r) => r.id == driverlessRide.id), isTrue);

      // SRC-043: Out-of-range coords rejected & failed live search returns empty list (no fake Mumbai!)
      expect(LocationService.isValidCoordinate(999.0, 72.0), isFalse);
      final failingLoc = LocationService(
        httpClient: MockClient((_) async => http.Response('error', 503)),
      );
      final results = await failingLoc.searchPlaces('ZzzNonExistentPlace999');
      expect(results, isEmpty);
      expect(failingLoc.lastSearchError, isNotNull);

      // SRC-044: Identical endpoints or out-of-range coordinates rejected in publishRide
      ctrl.updatePublishDraft((d) => d.copyWith(
            date: _fmtDate(DateTime.now().add(const Duration(days: 7))),
            origin: d.origin,
            destination: d.origin,
            intermediateStop: '',
          ));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));
      ctrl.updatePublishDraft((d) => d.copyWith(
            destination: const LocationPoint(name: 'Bad', address: 'Bad', city: 'Bad', latitude: 999.0, longitude: 72.0),
          ));
      await expectLater(() => ctrl.publishRide(), throwsA(isA<InputValidationException>()));

      // SRC-045 & DEC-OWNER-08: Resubmit driver KYC validates DL, mandatory Aadhaar, and non-past expiry
      final ctrlDrv = _makeAuthenticatedPublisher(addDriver: true);
      await expectLater(
        () => ctrlDrv.resubmitDriverLicense(driverId: 'drv_1', licenseNumber: 'BAD', expiryDate: DateTime.now().add(const Duration(days: 365))),
        throwsA(isA<InputValidationException>()),
      );
      await expectLater(
        () => ctrlDrv.resubmitDriverLicense(driverId: 'drv_1', licenseNumber: 'TS09 20260011223', aadhaarNumber: '123', expiryDate: DateTime.now().add(const Duration(days: 365))),
        throwsA(isA<InputValidationException>()),
      );
      await expectLater(
        () => ctrlDrv.resubmitDriverLicense(driverId: 'drv_1', licenseNumber: 'TS09 20260011223', expiryDate: DateTime.now().subtract(const Duration(days: 5))),
        throwsA(isA<InputValidationException>()),
      );
    });

    testWidgets('SRC-046: EditProfileScreen camera button opens real picker sheet without faking upload', (tester) async {
      final ctrl = _makeAuthenticatedPublisher();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.camera_alt));
      await tester.pumpAndSettle();
      expect(find.text('Update Profile Photo'), findsOneWidget);
      expect(find.text('Profile photo updated'), findsNothing);
    });
  });

  group('REQ-OWNER-05, 06, 07, 10 & SRC-014 & SRC-023: Requested Owner Capabilities & Compact/Keyboard Overflows', () {
    test('REQ-OWNER-05, 06, 10: Vehicle edit rules, custom seat layout, and republish cancelled ride', () async {
      final ctrl = _makeAuthenticatedPublisher(seats: 6);
      final vehId = ctrl.vehicles.first.id;

      // Cosmetic color edit preserves approved status
      final colorEdited = ctrl.editVehicleDetails(vehicleId: vehId, color: 'Midnight Blue');
      expect(colorEdited.color, 'Midnight Blue');
      expect(colorEdited.approvalStatus, VehicleApprovalStatus.approved);

      // Material plate edit queues pendingApproval
      final plateEdited = ctrl.editVehicleDetails(vehicleId: vehId, licensePlate: 'TS 09 ZZ 8888');
      expect(plateEdited.approvalStatus, VehicleApprovalStatus.pendingApproval);
      ctrl.adminApproveVehicle(vehId);

      // REQ-OWNER-06: Disable seat P5 in vehicle layout -> published ride excludes P5
      ctrl.updateVehicleSeatLayout(vehId, ['P5']);
      ctrl.updatePublishDraft((d) => d.copyWith(seatsAvailable: 5, disabledSeatIds: ['P5']));
      final rideWithCustomSeats = await ctrl.publishRide();
      expect(rideWithCustomSeats.seats.any((s) => s.seatId == 'P5'), isFalse);
      expect(rideWithCustomSeats.seats.where((s) => s.status != SeatStatus.driver).length, 5);

      // REQ-OWNER-10: Cancel ride and republish as brand-new ride leaving cancelled ride untouched
      ctrl.cancelRide(rideWithCustomSeats.id, 'Schedule change');
      expect(ctrl.getRideById(rideWithCustomSeats.id).status, RideStatus.cancelled);
      final republished = await ctrl.republishCancelledRide(
        rideWithCustomSeats.id,
        newDepartureDate: _fmtDate(DateTime.now().add(const Duration(days: 10))),
      );
      expect(republished.id, isNot(rideWithCustomSeats.id));
      expect(republished.status, RideStatus.published);
      expect(ctrl.getRideById(rideWithCustomSeats.id).status, RideStatus.cancelled);
    });

    testWidgets('SRC-014 & REQ-OWNER-06: PublishRideStep3Screen renders 6 seats for 6-seater vehicle + RHD cabin map', (tester) async {
      final ctrl = _makeAuthenticatedPublisher(seats: 6);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
          child: const MaterialApp(home: PublishRideStep3Screen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('6'), findsOneWidget);
      expect(find.text('Cabin Seat Layout (India RHD)'), findsOneWidget);
    });

    testWidgets('REQ-OWNER-07: In-app document crop/rotate confirmation dialog renders and confirms cleanly', (tester) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await DriverKycDocsUploader.showDocumentCropDialog(
                    context: ctx,
                    docLabel: 'Driving Licence (Front)',
                    imagePath: 'mock_dl_front.jpg',
                  );
                },
                child: const Text('Open Crop'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Crop'));
      await tester.pumpAndSettle();
      expect(find.text('Rotate 90°'), findsOneWidget);
      await tester.tap(find.text('Rotate 90°'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use Cropped Photo'));
      await tester.pumpAndSettle();
      expect(result, 'mock_dl_front.jpg');
    });

    testWidgets('SRC-023: PassengerHomeScreen at 320x568 @130% AND SearchLocationsScreen at 360x640 @200% + 300px keyboard have ZERO overflows', (tester) async {
      Future<void> verifyNoOverflow({
        required Widget screen,
        required Size size,
        required double scale,
        double keyboard = 0.0,
        required String label,
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewInsets = keyboard > 0 ? FakeViewPadding(bottom: keyboard) : FakeViewPadding.zero;
        addTearDown(tester.view.reset);

        final ctrl = _makeAuthenticatedPublisher();
        ctrl.activeRole = UserRole.passenger;
        ctrl.locationPermission = LocationPermissionState.denied;

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d);
        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [rideFlowProvider.overrideWith((_) => ctrl)],
              child: MaterialApp(
                builder: (ctx, child) => MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: screen,
              ),
            ),
          );
          await tester.pumpAndSettle();
        } finally {
          FlutterError.onError = prev;
        }
        final overflows = errors.where((e) => e.toString().contains('overflowed')).toList();
        expect(overflows, isEmpty, reason: 'Overflow on $label: $overflows');
      }

      await verifyNoOverflow(
        screen: const PassengerHomeScreen(),
        size: const Size(320, 568),
        scale: 1.3,
        label: 'PassengerHomeScreen 320x568 @130%',
      );

      await verifyNoOverflow(
        screen: const SearchLocationsScreen(),
        size: const Size(360, 640),
        scale: 2.0,
        keyboard: 300.0,
        label: 'SearchLocationsScreen 360x640 @200% + 300px keyboard',
      );
    });
  });
}
