import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/state/rideflow_controller.dart';

void main() {
  group('Session & Full Workspace Persistence across App Switches / Process Restarts', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('preserves login session, user profile, publishers, vehicles, rides, bookings, payments, and last route across cold restart', () async {
      // 1. First app session: register, create fleet, approve vehicle, publish ride, book & pay
      final ctrl1 = RideFlowController(autoLoadSession: false);
      await ctrl1.hydrateFromStorage();

      await ctrl1.registerUser(
        firstName: 'Praneeth',
        lastName: 'Kumar',
        email: 'praneeth@rideflow.in',
        phone: '+91 98765 43210',
        city: 'Hyderabad',
        password: 'password123',
        role: UserRole.publisher,
      );
      ctrl1.addVehicleWithCompliance(
        make: 'Tata Motors',
        model: 'Nexon EV',
        color: 'White',
        plate: 'TS 09 EV 9999',
        rcNumber: 'RC-TS09-9999',
        insuranceExpiry: '2028-12-31',
        pucExpiry: 'Exempt',
      );
      ctrl1.adminApproveVehicle(ctrl1.vehicles.first.id);
      ctrl1.updatePublishDraft((d) => d.copyWith(
            selectedVehicleId: ctrl1.vehicles.first.id,
            pricePerSeat: 750,
            seatsAvailable: 4,
          ));
      final ride = await ctrl1.publishRide();
      await ctrl1.switchRole(UserRole.passenger);
      final booking = await ctrl1.createBooking(
        rideId: ride.id,
        seatIds: ['P1'],
        pickupNote: 'Gachibowli',
        messageToDriver: 'At gate 2',
      );
      await ctrl1.processPayment(bookingId: booking.id);
      await ctrl1.switchRole(UserRole.publisher);
      ctrl1.recordRoute('/driver-dashboard');

      // App goes to background (switching to another app) -> flush immediately
      await ctrl1.saveFullStateNow();

      // 2. Simulate Android killing the process & launching fresh controller from storage
      final ctrl2 = RideFlowController(autoLoadSession: false);
      await ctrl2.hydrateFromStorage();

      expect(ctrl2.isAuthenticated, isTrue);
      expect(ctrl2.hasCompletedOnboarding, isTrue);
      expect(ctrl2.activeRole, UserRole.publisher);
      expect(ctrl2.resolveInitialRoute(), '/driver-dashboard');
      expect(ctrl2.currentUser.email, 'praneeth@rideflow.in');
      expect(ctrl2.currentUser.phone, '+919876543210');
      expect(ctrl2.currentUser.fullName, 'Praneeth Kumar');
      expect(ctrl2.publishers.length, 1);
      expect(ctrl2.vehicles.length, 1);
      expect(ctrl2.vehicles.first.approvalStatus, VehicleApprovalStatus.approved);
      expect(ctrl2.rides.length, 1);
      expect(ctrl2.rides.first.availableSeats, 3);
      expect(ctrl2.bookings.length, 1);
      expect(ctrl2.bookings.first.status, BookingStatus.confirmed);
      expect(ctrl2.transactions.length, 1);
    });

    test('preserves /otp screen and emailForOtp when user switches to Gmail to read OTP and returns', () async {
      final ctrl1 = RideFlowController(autoLoadSession: false);
      await ctrl1.hydrateFromStorage();

      await ctrl1.registerUser(
        firstName: 'Ananya',
        lastName: 'Rao',
        email: 'ananya@rideflow.in',
        phone: '9123456789',
        city: 'Pune',
        password: 'password123',
        role: UserRole.passenger,
      );
      await ctrl1.sendEmailOtp(email: 'ananya@rideflow.in', fullName: 'Ananya Rao');
      ctrl1.recordRoute('/otp');
      await ctrl1.saveFullStateNow();

      // Return after Android process kill while user was in Gmail
      final ctrl2 = RideFlowController(autoLoadSession: false);
      await ctrl2.hydrateFromStorage();

      expect(ctrl2.isAuthenticated, isTrue);
      expect(ctrl2.resolveInitialRoute(), '/otp');
      expect(ctrl2.emailForOtp, 'ananya@rideflow.in');
      expect(ctrl2.emailOtpSent, isTrue);
    });

    test('explicit logout clears authentication and routes to /login on next launch', () async {
      final ctrl1 = RideFlowController(autoLoadSession: false);
      await ctrl1.hydrateFromStorage();

      await ctrl1.registerUser(
        firstName: 'Rohan',
        lastName: 'Das',
        email: 'rohan@rideflow.in',
        phone: '9988776655',
        city: 'Mumbai',
        password: 'password123',
        role: UserRole.passenger,
      );
      ctrl1.recordRoute('/home');
      await ctrl1.saveFullStateNow();

      await ctrl1.logout();

      final ctrl2 = RideFlowController(autoLoadSession: false);
      await ctrl2.hydrateFromStorage();

      expect(ctrl2.isAuthenticated, isFalse);
      expect(ctrl2.hasCompletedOnboarding, isTrue);
      expect(ctrl2.resolveInitialRoute(), '/login');
    });

    test('closing and relaunching the app (requireLoginOnColdStart: true) ALWAYS asks for login while preserving workspace data & quick-login user', () async {
      final ctrl1 = RideFlowController(autoLoadSession: false);
      await ctrl1.hydrateFromStorage();

      await ctrl1.registerUser(
        firstName: 'Prem',
        lastName: 'Rao',
        email: 'prem@rideflow.in',
        phone: '+91 98765 11122',
        city: 'Hyderabad',
        password: 'password123',
        role: UserRole.publisher,
      );
      ctrl1.addVehicleWithCompliance(
        make: 'Hyundai',
        model: 'Creta',
        color: 'Black',
        plate: 'TS 09 AB 1122',
        rcNumber: 'RC-TS09-1122',
        insuranceExpiry: '2028-12-31',
        pucExpiry: '2028-06-30',
      );
      ctrl1.recordRoute('/driver-dashboard');
      await ctrl1.saveFullStateNow();

      // App closed and relaunched -> main() calls hydrateFromStorage(requireLoginOnColdStart: true)
      final ctrl2 = RideFlowController(autoLoadSession: false);
      await ctrl2.hydrateFromStorage(requireLoginOnColdStart: true);

      expect(ctrl2.isAuthenticated, isFalse, reason: 'Closed & relaunched app must always ask for login');
      expect(ctrl2.hasCompletedOnboarding, isTrue);
      expect(ctrl2.resolveInitialRoute(), '/login');
      expect(ctrl2.canUseDevicePinOrBiometricLogin, isTrue, reason: 'Fingerprint / Device PIN quick login stays ready');
      expect(ctrl2.quickLoginUser?.email, 'prem@rideflow.in');
      // All workspace data remains intact once user logs back in!
      expect(ctrl2.publishers.length, 1);
      expect(ctrl2.vehicles.length, 1);
    });
  });
}
