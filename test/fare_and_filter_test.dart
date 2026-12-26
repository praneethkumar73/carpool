import 'package:flutter_test/flutter_test.dart';
import 'package:carpool/core/data/indian_car_catalog.dart';
import 'package:carpool/core/models/rideflow_models.dart';
import 'package:carpool/core/services/fare_calculator.dart';
import 'package:carpool/core/services/location_service.dart';
import 'package:carpool/core/state/rideflow_controller.dart';

void main() {
  test('INR formatter displays Indian Rupee symbol and formatting', () {
    expect(InrFormatter.format(650.0), contains('₹'));
    expect(InrFormatter.formatWhole(18450), '₹18,450');
  });

  test('FareCalculator computes subtotal, dynamic commission %, GST %, and total accurately', () {
    final f = FareCalculator.calculate(
      pricePerSeat: 600,
      seatCount: 2,
      promoDiscount: 50,
      commissionPercent: 10.0,
      gstPercent: 5.0,
    );
    expect(f.seatSubtotal, 1200.0);
    expect(f.platformFee, 120.0);
    expect(f.taxAmount, 60.0);
    expect(f.promoDiscount, 50.0);
    expect(f.totalAmount, 1330.0);
  });

  test('FareCalculator 3-tier refund gives >24h (100% - fee), 4-24h (50%), and <4h (0%)', () {
    final tier1 = FareCalculator.calculateRefund(originalTotal: 736.5, platformFee: 54.0, hoursBeforeDeparture: 36);
    expect(tier1.cancellationFee, 54.0);
    expect(tier1.refundAmount, 682.5);

    final tier2 = FareCalculator.calculateRefund(originalTotal: 700.0, platformFee: 54.0, hoursBeforeDeparture: 12);
    expect(tier2.cancellationFee, 350.0);
    expect(tier2.refundAmount, 350.0);

    final tier3 = FareCalculator.calculateRefund(originalTotal: 700.0, platformFee: 54.0, hoursBeforeDeparture: 2);
    expect(tier3.cancellationFee, 700.0);
    expect(tier3.refundAmount, 0.0);
  });

  test('filterAndSort hides awaiting_driver & draft rides from passengers and sorts published cheapest first', () {
    const driver = UserProfile(id: 'd1', firstName: 'Ananya', lastName: 'D', email: 'a@b.in', phone: '+91', city: 'Mumbai');
    const vehicle = Vehicle(id: 'v1', ownerId: 'd1', make: 'Honda', model: 'City', year: 2024, color: 'White', licensePlate: 'MH01');
    const mum = LocationPoint(name: 'BKC', address: 'Mumbai', city: 'Mumbai', latitude: 19.06, longitude: 72.86);
    const pun = LocationPoint(name: 'Hub', address: 'Pune', city: 'Pune', latitude: 18.53, longitude: 73.84);

    final r1 = Ride(id: '1', driver: driver, vehicle: vehicle, origin: mum, destination: pun, departureDate: 'Dec 20', departureTime: '09:00', arrivalTime: '12:00', durationText: '3h', distanceKm: 150, pricePerSeat: 850, totalSeats: 4, availableSeats: 3, status: RideStatus.published);
    final r2 = Ride(id: '2', driver: driver, vehicle: vehicle, origin: mum, destination: pun, departureDate: 'Dec 20', departureTime: '07:00', arrivalTime: '10:00', durationText: '3h', distanceKm: 150, pricePerSeat: 550, totalSeats: 4, availableSeats: 3, status: RideStatus.published);
    final r3 = Ride(id: '3', driver: driver, vehicle: vehicle, origin: mum, destination: pun, departureDate: 'Dec 20', departureTime: '06:00', arrivalTime: '09:00', durationText: '3h', distanceKm: 150, pricePerSeat: 400, totalSeats: 4, availableSeats: 3, status: RideStatus.awaitingDriver);

    final sorted = FareCalculator.filterAndSort([r1, r2, r3], const SearchQuery(passengerCount: 1, sortOption: SortOption.cheapest));
    expect(sorted.length, 2);
    expect(sorted.first.id, '2');
  });

  test('Clean slate starts with zero testing/seed data and full 4-role lifecycle works from scratch', () async {
    final ctrl = RideFlowController();

    // 0. Clean slate verification: ZERO pre-seeded test data!
    expect(ctrl.publishers, isEmpty);
    expect(ctrl.drivers, isEmpty);
    expect(ctrl.vehicles, isEmpty);
    expect(ctrl.rides, isEmpty);
    expect(ctrl.popularRoutes, isEmpty);
    expect(ctrl.bookings, isEmpty);
    expect(ctrl.transactions, isEmpty);
    expect(ctrl.safetyReports, isEmpty);
    expect(ctrl.adminAuditLogs, isEmpty);
    expect(ctrl.managedAccounts, isEmpty);
    expect(ctrl.chatThreads, isEmpty);
    expect(ctrl.notifications, isEmpty);
    expect(ctrl.reviews, isEmpty);
    expect(ctrl.emergencyContacts, isEmpty);

    // 1. Publisher creates Fleet Account (generates PUB-1001)
    ctrl.isAuthenticated = true;
    ctrl.currentUser = const UserProfile(
      id: 'u_clean_1',
      firstName: 'Praneeth',
      lastName: 'Kumar',
      email: 'praneeth@rideflow.in',
      phone: '+919876500001',
      city: 'Hyderabad',
      role: UserRole.publisher,
    );
    ctrl.activeRole = UserRole.publisher;
    final pub = ctrl.createPublisherAccount(
      companyName: 'Sunrise Mobility',
      ownerName: 'Praneeth',
      city: 'Hyderabad',
      phone: '+91 98765 00001',
    );
    expect(pub.publisherId, 'PUB-1001');

    // 2. Publisher adds Vehicle -> Admin rejects -> Publisher resubmits -> Admin approves
    ctrl.addVehicleWithCompliance(
      make: 'Tata Motors',
      model: 'Nexon EV',
      color: 'White',
      plate: 'TS 09 EV 1001',
      rcNumber: 'RC-TS09-1001',
      insuranceExpiry: '2028-01-01',
      pucExpiry: 'Exempt (EV)',
    );
    final vehId = ctrl.vehicles.first.id;
    ctrl.adminRejectVehicle(vehId, 'Expired Commercial Insurance');
    expect(ctrl.vehicles.firstWhere((v) => v.id == vehId).approvalStatus, VehicleApprovalStatus.rejected);
    ctrl.resubmitVehicleCompliance(vehicleId: vehId, rcNumber: 'RC-NEW', insuranceExpiry: '2028-12-31', pucExpiry: '2027-12-31');
    expect(ctrl.vehicles.firstWhere((v) => v.id == vehId).approvalStatus, VehicleApprovalStatus.pendingApproval);
    ctrl.adminApproveVehicle(vehId);
    expect(ctrl.approvedVehicles.length, 1);

    // 3. Publisher adds Driver with DL & Aadhaar (Front/Back) -> Admin approves -> Driver goes Online
    final addErr = await ctrl.addDriverByPublisher(
      fullName: 'Kiran Rao',
      phone: '+91 98765 00002',
      homeTerminal: 'Hyderabad',
      licenseNumber: 'TS09 20260011223',
      aadhaarNumber: '4821 9034 7712',
      expiryDate: DateTime.now().add(const Duration(days: 730)),
      dlFrontImage: 'dl_f.jpg',
      dlBackImage: 'dl_b.jpg',
      aadhaarFrontImage: 'aad_f.jpg',
      aadhaarBackImage: 'aad_b.jpg',
    );
    expect(addErr, isNull);
    final drvId = ctrl.activeDriverId;
    final prevLogs = ctrl.adminAuditLogs.length;
    ctrl.adminApproveDriver(drvId);
    expect(ctrl.drivers.firstWhere((d) => d.driverId == drvId).approvalStatus, DriverApprovalStatus.approved);
    expect(ctrl.adminAuditLogs.length, prevLogs + 1);
    expect(ctrl.adminAuditLogs.first.actionTaken, 'APPROVE_DRIVER');
    ctrl.toggleDriverShift(drvId, true);

    // 4. Publisher publishes ride -> published immediately for passenger booking (SRC-001)
    ctrl.updatePublishDraft((d) => d.copyWith(selectedVehicleId: vehId, selectedDriverId: drvId, pricePerSeat: 550));
    final ride = await ctrl.publishRide();
    expect(ride.status, RideStatus.published);
    expect(ctrl.filteredRides.any((r) => r.id == ride.id), isTrue);

    // 5. Passenger books ride -> pays -> Driver verifies 4-digit Boarding OTP -> checked_in
    ctrl.activeRole = UserRole.passenger;
    final bk = await ctrl.createBooking(rideId: ride.id, seatIds: ['P1'], pickupNote: 'Hitec City', messageToDriver: 'On time');
    expect(ctrl.verifyPassengerBoardingOtp(bk.id, '0000'), isFalse);
    expect(ctrl.verifyPassengerBoardingOtp(bk.id, bk.boardingOtp), isTrue);
    expect(ctrl.bookings.firstWhere((b) => b.id == bk.id).status, BookingStatus.checkedIn);

    // 6. Account suspension audit
    ctrl.adminToggleAccountSuspension(pub.publisherId);
    expect(ctrl.managedAccounts.firstWhere((a) => a.accountId == pub.publisherId).isSuspended, isTrue);
  });

  test('IndianCarCatalog contains all major Indian car brands and brand-specific models', () {
    expect(IndianCarCatalog.brands.length, greaterThanOrEqualTo(25));
    expect(IndianCarCatalog.brands, containsAll(['Maruti Suzuki', 'Hyundai', 'Tata Motors', 'Mahindra', 'Toyota', 'Honda', 'Kia', 'MG Motor', 'Skoda', 'Volkswagen']));
    final marutiModels = IndianCarCatalog.modelsForBrand('Maruti Suzuki').map((m) => m.name).toList();
    expect(marutiModels, containsAll(['Swift', 'Baleno', 'Dzire', 'Brezza', 'Grand Vitara', 'Ertiga', 'Fronx']));
    final tataModels = IndianCarCatalog.modelsForBrand('Tata Motors').map((m) => m.name).toList();
    expect(tataModels, containsAll(['Punch', 'Nexon', 'Nexon EV', 'Curvv', 'Harrier', 'Safari']));
  });

  test('Strict Publisher-ID driver isolation: drivers are visible and assignable ONLY by their registered Publisher', () async {
    final ctrl = RideFlowController(autoLoadSession: false);
    ctrl.isAuthenticated = true;
    ctrl.currentUser = const UserProfile(
      id: 'u_iso_1',
      firstName: 'Owner',
      lastName: 'One',
      email: 'owner1@rideflow.in',
      phone: '+919876500011',
      city: 'Mumbai',
      role: UserRole.publisher,
    );
    ctrl.activeRole = UserRole.publisher;
    final pub1 = ctrl.createPublisherAccount(companyName: 'Fleet One', ownerName: 'Owner 1', city: 'Mumbai', phone: '+91 90001');
    final pub2 = ctrl.createPublisherAccount(companyName: 'Fleet Two', ownerName: 'Owner 2', city: 'Bengaluru', phone: '+91 90002');

    // Add & approve vehicles for both publishers
    ctrl.selectActivePublisher(pub1.publisherId);
    ctrl.addVehicleWithCompliance(make: 'Honda', model: 'City', color: 'White', plate: 'MH 01 AA 1111', rcNumber: 'RC1', insuranceExpiry: '2028', pucExpiry: '2028');
    final v1 = ctrl.vehiclesForActivePublisher.first.id;
    ctrl.adminApproveVehicle(v1);

    ctrl.selectActivePublisher(pub2.publisherId);
    ctrl.addVehicleWithCompliance(make: 'Toyota', model: 'Innova Hycross', color: 'Silver', plate: 'KA 01 BB 2222', rcNumber: 'RC2', insuranceExpiry: '2028', pucExpiry: '2028');
    final v2 = ctrl.vehiclesForActivePublisher.first.id;
    ctrl.adminApproveVehicle(v2);

    // Invalid Publisher ID must be rejected
    final err = await ctrl.submitDriverLicense(
      fullName: 'Ravi Verma',
      phone: '+91 90000 11111',
      homeTerminal: 'Bengaluru',
      licenseNumber: 'KA01 20250099999',
      expiryDate: DateTime.now().add(const Duration(days: 365)),
      publisherId: 'PUB-INVALID',
      dlFrontImage: 'dl_f.jpg',
      dlBackImage: 'dl_b.jpg',
      aadhaarFrontImage: 'aad_f.jpg',
      aadhaarBackImage: 'aad_b.jpg',
    );
    expect(err, isNotNull);

    // Register & approve Driver A under PUB-1001, Driver B under PUB-1002
    expect(
      await ctrl.submitDriverLicense(
        fullName: 'Driver One',
        phone: '+91 90000 10001',
        homeTerminal: 'Mumbai',
        licenseNumber: 'MH01 20250011111',
        expiryDate: DateTime.now().add(const Duration(days: 365)),
        publisherId: pub1.publisherId,
        dlFrontImage: 'dl_f.jpg',
        dlBackImage: 'dl_b.jpg',
        aadhaarFrontImage: 'aad_f.jpg',
        aadhaarBackImage: 'aad_b.jpg',
      ),
      isNull,
    );
    final drv1Id = ctrl.activeDriverId;
    ctrl.adminApproveDriver(drv1Id);
    ctrl.toggleDriverShift(drv1Id, true);

    expect(
      await ctrl.submitDriverLicense(
        fullName: 'Ravi Verma',
        phone: '+91 90000 11111',
        homeTerminal: 'Bengaluru',
        licenseNumber: 'KA01 20250099999',
        expiryDate: DateTime.now().add(const Duration(days: 365)),
        publisherId: pub2.publisherId,
        dlFrontImage: 'dl_f.jpg',
        dlBackImage: 'dl_b.jpg',
        aadhaarFrontImage: 'aad_f.jpg',
        aadhaarBackImage: 'aad_b.jpg',
      ),
      isNull,
    );
    final drv2Id = ctrl.activeDriverId;
    ctrl.adminApproveDriver(drv2Id);
    ctrl.toggleDriverShift(drv2Id, true);

    // Publish one ride per publisher
    ctrl.selectActivePublisher(pub1.publisherId);
    ctrl.updatePublishDraft((d) => d.copyWith(selectedVehicleId: v1, selectedDriverId: drv1Id));
    final ride1 = await ctrl.publishRide();

    ctrl.selectActivePublisher(pub2.publisherId);
    ctrl.updatePublishDraft((d) => d.copyWith(selectedVehicleId: v2, selectedDriverId: drv2Id));
    final ride2 = await ctrl.publishRide();

    // PUB-1001 cannot see PUB-1002's driver and cannot assign him to PUB-1001's ride
    ctrl.selectActivePublisher(pub1.publisherId);
    expect(ctrl.driversForActivePublisher.any((d) => d.driverId == drv2Id), isFalse);
    expect(ctrl.availableApprovedDrivers.any((d) => d.driverId == drv2Id), isFalse);
    expect(ctrl.reassignDriverToRide(ride1.id, drv2Id), isFalse);

    // PUB-1002 sees Ravi Verma and does NOT see PUB-1001's driver
    ctrl.selectActivePublisher(pub2.publisherId);
    expect(ctrl.driversForActivePublisher.any((d) => d.driverId == drv2Id), isTrue);
    expect(ctrl.driversForActivePublisher.any((d) => d.driverId == drv1Id), isFalse);
    expect(ctrl.reassignDriverToRide(ride2.id, drv2Id), isTrue);
  });

  test('LocationService autofills Indian pickup/drop points and sorts by GPS proximity', () {
    final loc = LocationService();
    expect(LocationService.curatedIndianPlaces.length, greaterThanOrEqualTo(80));

    // Prefix search for Hyderabad hubs
    final hyd = loc.filterLocalInstant('hitec');
    expect(hyd.isNotEmpty, isTrue);
    expect(hyd.first.city, 'Hyderabad');

    // Proximity sorting around Bengaluru GPS (12.97, 77.59) puts Bengaluru hubs first!
    final nearBlr = loc.filterLocalInstant('', biasLat: 12.9716, biasLng: 77.5946);
    expect(nearBlr.first.city, 'Bengaluru');
    final distLabel = loc.formatDistanceFrom(nearBlr.first, fromLat: 12.9716, fromLng: 77.5946);
    expect(distLabel, isNotNull);
  });

  test('Publisher-added driver requires Admin approval and is assignable ONLY by the adding Publisher', () async {
    final ctrl = RideFlowController(autoLoadSession: false);
    ctrl.isAuthenticated = true;
    ctrl.currentUser = const UserProfile(
      id: 'u_pubadd_1',
      firstName: 'Owner',
      lastName: 'A',
      email: 'ownera@rideflow.in',
      phone: '+919876500021',
      city: 'Mumbai',
      role: UserRole.publisher,
    );
    ctrl.activeRole = UserRole.publisher;
    final pub1 = ctrl.createPublisherAccount(companyName: 'Fleet A', ownerName: 'Owner A', city: 'Mumbai', phone: '+91 91111');
    final pub2 = ctrl.createPublisherAccount(companyName: 'Fleet B', ownerName: 'Owner B', city: 'Pune', phone: '+91 92222');

    // Setup approved vehicle + initial approved driver for pub1 & pub2 so each has a ride
    ctrl.selectActivePublisher(pub1.publisherId);
    ctrl.addVehicleWithCompliance(make: 'Maruti Suzuki', model: 'Ertiga', color: 'White', plate: 'MH 02 AB 1111', rcNumber: 'RC1', insuranceExpiry: '2028', pucExpiry: '2028');
    ctrl.adminApproveVehicle(ctrl.vehiclesForActivePublisher.first.id);
    await ctrl.addDriverByPublisher(
      fullName: 'Seedless Base Driver 1',
      phone: '+91 98111 00001',
      homeTerminal: 'Mumbai',
      licenseNumber: 'MH02 20260010001',
      aadhaarNumber: '1111 2222 3333',
      expiryDate: DateTime.now().add(const Duration(days: 730)),
      dlFrontImage: 'f.jpg',
      dlBackImage: 'b.jpg',
      aadhaarFrontImage: 'af.jpg',
      aadhaarBackImage: 'ab.jpg',
    );
    final baseDrv1 = ctrl.activeDriverId;
    ctrl.adminApproveDriver(baseDrv1);
    ctrl.toggleDriverShift(baseDrv1, true);
    final ride1 = await ctrl.publishRide();

    ctrl.selectActivePublisher(pub2.publisherId);
    ctrl.addVehicleWithCompliance(make: 'Hyundai', model: 'Creta', color: 'Black', plate: 'MH 12 CD 2222', rcNumber: 'RC2', insuranceExpiry: '2028', pucExpiry: '2028');
    ctrl.adminApproveVehicle(ctrl.vehiclesForActivePublisher.first.id);
    await ctrl.addDriverByPublisher(
      fullName: 'Seedless Base Driver 2',
      phone: '+91 98111 00002',
      homeTerminal: 'Pune',
      licenseNumber: 'MH12 20260010002',
      aadhaarNumber: '4444 5555 6666',
      expiryDate: DateTime.now().add(const Duration(days: 730)),
      dlFrontImage: 'f.jpg',
      dlBackImage: 'b.jpg',
      aadhaarFrontImage: 'af.jpg',
      aadhaarBackImage: 'ab.jpg',
    );
    final baseDrv2 = ctrl.activeDriverId;
    ctrl.adminApproveDriver(baseDrv2);
    ctrl.toggleDriverShift(baseDrv2, true);
    final ride2 = await ctrl.publishRide();

    ctrl.selectActivePublisher(pub1.publisherId);

    // Missing any of the 4 KYC photos (DL Front/Back, Aadhaar Front/Back) must fail!
    final missingDocErr = await ctrl.addDriverByPublisher(
      fullName: 'Arjun Deshpande',
      phone: '+91 98111 22334',
      homeTerminal: 'Mumbai',
      licenseNumber: 'MH02 20260055111',
      aadhaarNumber: '4821 9034 7712',
      expiryDate: DateTime.now().add(const Duration(days: 730)),
      dlFrontImage: 'dl_front.jpg',
      dlBackImage: '',
      aadhaarFrontImage: 'aadhaar_front.jpg',
      aadhaarBackImage: 'aadhaar_back.jpg',
    );
    expect(missingDocErr, isNotNull);

    // Publisher PUB-1001 adds a driver directly with all 4 mandatory KYC photos
    final err = await ctrl.addDriverByPublisher(
      fullName: 'Arjun Deshpande',
      phone: '+91 98111 22334',
      homeTerminal: 'Mumbai',
      licenseNumber: 'MH02 20260055111',
      aadhaarNumber: '4821 9034 7712',
      expiryDate: DateTime.now().add(const Duration(days: 730)),
      dlFrontImage: 'dl_front.jpg',
      dlBackImage: 'dl_back.jpg',
      aadhaarFrontImage: 'aadhaar_front.jpg',
      aadhaarBackImage: 'aadhaar_back.jpg',
    );
    expect(err, isNull);
    final addedId = ctrl.activeDriverId;

    // Must start in pending_verification with all 4 KYC docs attached — CANNOT go online or be assigned before Admin approval!
    final pendingRec = ctrl.drivers.firstWhere((d) => d.driverId == addedId);
    expect(pendingRec.hasCompleteKycDocuments, isTrue);
    expect(pendingRec.approvalStatus, DriverApprovalStatus.pendingVerification);
    expect(pendingRec.assignedPublisherId, pub1.publisherId);
    ctrl.toggleDriverShift(addedId, true);
    expect(ctrl.drivers.firstWhere((d) => d.driverId == addedId).isShiftActive, isFalse);
    expect(ctrl.reassignDriverToRide(ride1.id, addedId), isFalse);

    // Admin approves the driver -> now PUB-1001 can assign, but PUB-1002 CANNOT see or assign!
    ctrl.adminApproveDriver(addedId);
    ctrl.toggleDriverShift(addedId, true);
    expect(ctrl.drivers.firstWhere((d) => d.driverId == addedId).isShiftActive, isTrue);
    expect(ctrl.reassignDriverToRide(ride1.id, addedId), isTrue);

    ctrl.selectActivePublisher(pub2.publisherId);
    expect(ctrl.driversForActivePublisher.any((d) => d.driverId == addedId), isFalse);
    expect(ctrl.reassignDriverToRide(ride2.id, addedId), isFalse);
  });
}
