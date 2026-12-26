import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/rideflow_models.dart';

/// Complete persisted session + workspace snapshot stored in `SharedPreferences`
/// so switching to Gmail/WhatsApp/Camera/another app or Android process recreation
/// NEVER loses the user's login session, profile, active route, or fleet/booking state.
class PersistedAppState {
  final bool hasCompletedOnboarding;
  final bool isAuthenticated;
  final UserRole activeRole;
  final String lastRoute;
  final String phoneForOtp;
  final String emailForOtp;
  final String otpSenderEmail;
  final bool emailOtpSent;
  final bool quickLoginEnabled;
  final UserProfile? quickLoginUser;
  final UserProfile currentUser;
  final String activePublisherId;
  final List<PublisherAccount> publishers;
  final String activeDriverId;
  final List<DriverRecord> drivers;
  final List<Vehicle> vehicles;
  final List<Ride> rides;
  final List<Booking> bookings;
  final String? activeBookingId;
  final List<PaymentTransaction> transactions;
  final List<SafetyReport> safetyReports;
  final List<AdminAuditLog> adminAuditLogs;
  final List<ManagedAccount> managedAccounts;
  final List<AppNotification> notifications;
  final PlatformConfig platformConfig;
  // SRC-036: Additional user state persisted across restarts
  final PublishRideDraft? publishDraft;
  final List<ChatThread> chatThreads;
  final Map<String, List<ChatMessage>> messagesByThread;
  final List<RideAlert> rideAlerts;
  final List<Review> reviews;
  final List<EmergencyContact> emergencyContacts;
  final bool liveLocationShared;
  final bool pushNotificationsEnabled;
  final bool tripOffersEnabled;

  const PersistedAppState({
    required this.hasCompletedOnboarding,
    required this.isAuthenticated,
    required this.activeRole,
    required this.lastRoute,
    required this.phoneForOtp,
    required this.emailForOtp,
    required this.otpSenderEmail,
    required this.emailOtpSent,
    this.quickLoginEnabled = true,
    this.quickLoginUser,
    required this.currentUser,
    required this.activePublisherId,
    required this.publishers,
    required this.activeDriverId,
    required this.drivers,
    required this.vehicles,
    required this.rides,
    required this.bookings,
    required this.activeBookingId,
    required this.transactions,
    required this.safetyReports,
    required this.adminAuditLogs,
    required this.managedAccounts,
    required this.notifications,
    required this.platformConfig,
    this.publishDraft,
    this.chatThreads = const [],
    this.messagesByThread = const {},
    this.rideAlerts = const [],
    this.reviews = const [],
    this.emergencyContacts = const [],
    this.liveLocationShared = true,
    this.pushNotificationsEnabled = true,
    this.tripOffersEnabled = false,
  });
}

class SessionStateStore {
  static const String _fullStateKey = 'rf_full_state_v1';
  static const String _onboardingKey = 'rf_onboarding';
  static const String _authenticatedKey = 'rf_authenticated';
  static const String _roleKey = 'rf_role';
  static const String _lastRouteKey = 'rf_last_route';

  static Future<void> save(PersistedAppState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboardingKey, state.hasCompletedOnboarding);
      await prefs.setBool(_authenticatedKey, state.isAuthenticated);
      await prefs.setString(_roleKey, state.activeRole.name);
      await prefs.setString(_lastRouteKey, state.lastRoute);

      final jsonMap = <String, dynamic>{
        'v': 1,
        'hasCompletedOnboarding': state.hasCompletedOnboarding,
        'isAuthenticated': state.isAuthenticated,
        'activeRole': state.activeRole.name,
        'lastRoute': state.lastRoute,
        'phoneForOtp': state.phoneForOtp,
        'emailForOtp': state.emailForOtp,
        'otpSenderEmail': state.otpSenderEmail,
        'emailOtpSent': state.emailOtpSent,
        'quickLoginEnabled': state.quickLoginEnabled,
        'quickLoginUser': state.quickLoginUser != null ? _userToJson(state.quickLoginUser!) : null,
        'currentUser': _userToJson(state.currentUser),
        'activePublisherId': state.activePublisherId,
        'publishers': state.publishers.map(_publisherToJson).toList(),
        'activeDriverId': state.activeDriverId,
        'drivers': state.drivers.map(_driverToJson).toList(),
        'vehicles': state.vehicles.map(_vehicleToJson).toList(),
        'rides': state.rides.map(_rideToJson).toList(),
        'bookings': state.bookings.map(_bookingToJson).toList(),
        'activeBookingId': state.activeBookingId,
        'transactions': state.transactions.map(_txnToJson).toList(),
        'safetyReports': state.safetyReports.map(_reportToJson).toList(),
        'adminAuditLogs': state.adminAuditLogs.map(_auditToJson).toList(),
        'managedAccounts': state.managedAccounts.map(_managedToJson).toList(),
        'notifications': state.notifications.take(50).map(_notifToJson).toList(),
        'platformConfig': _configToJson(state.platformConfig),
        if (state.publishDraft != null) 'publishDraft': _draftToJson(state.publishDraft!),
        'chatThreads': state.chatThreads.map(_threadToJson).toList(),
        'messagesByThread': state.messagesByThread.map(
          (k, list) => MapEntry(k, list.map(_msgToJson).toList()),
        ),
        'rideAlerts': state.rideAlerts.map(_alertToJson).toList(),
        'reviews': state.reviews.map(_reviewToJson).toList(),
        'emergencyContacts': state.emergencyContacts.map(_contactToJson).toList(),
        'liveLocationShared': state.liveLocationShared,
        'pushNotificationsEnabled': state.pushNotificationsEnabled,
        'tripOffersEnabled': state.tripOffersEnabled,
      };

      await prefs.setString(_fullStateKey, jsonEncode(jsonMap));
    } catch (e) {
      debugPrint('[SessionStateStore] Save error: $e');
    }
  }

  static Future<PersistedAppState?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_fullStateKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final rides = _listOfMaps(map['rides']).map(_rideFromJson).toList();
        final rideById = {for (final r in rides) r.id: r};

        return PersistedAppState(
          hasCompletedOnboarding: map['hasCompletedOnboarding'] == true,
          isAuthenticated: map['isAuthenticated'] == true,
          activeRole: _enumByName(UserRole.values, map['activeRole'], UserRole.passenger),
          lastRoute: (map['lastRoute'] ?? '').toString(),
          phoneForOtp: (map['phoneForOtp'] ?? '').toString(),
          emailForOtp: (map['emailForOtp'] ?? '').toString(),
          otpSenderEmail: (map['otpSenderEmail'] ?? 'reneu.ev@gmail.com').toString(),
          emailOtpSent: map['emailOtpSent'] == true,
          quickLoginEnabled: map['quickLoginEnabled'] != false,
          quickLoginUser: map['quickLoginUser'] is Map
              ? _userFromJson(Map<String, dynamic>.from(map['quickLoginUser'] as Map))
              : null,
          currentUser: map['currentUser'] is Map
              ? _userFromJson(Map<String, dynamic>.from(map['currentUser'] as Map))
              : const UserProfile(id: '', firstName: '', lastName: '', email: '', phone: '', city: ''),
          activePublisherId: (map['activePublisherId'] ?? '').toString(),
          publishers: _listOfMaps(map['publishers']).map(_publisherFromJson).toList(),
          activeDriverId: (map['activeDriverId'] ?? '').toString(),
          drivers: _listOfMaps(map['drivers']).map(_driverFromJson).toList(),
          vehicles: _listOfMaps(map['vehicles']).map(_vehicleFromJson).toList(),
          rides: rides,
          bookings: _listOfMaps(map['bookings']).map((m) => _bookingFromJson(m, rideById)).toList(),
          activeBookingId: map['activeBookingId'] as String?,
          transactions: _listOfMaps(map['transactions']).map(_txnFromJson).toList(),
          safetyReports: _listOfMaps(map['safetyReports']).map(_reportFromJson).toList(),
          adminAuditLogs: _listOfMaps(map['adminAuditLogs']).map(_auditFromJson).toList(),
          managedAccounts: _listOfMaps(map['managedAccounts']).map(_managedFromJson).toList(),
          notifications: _listOfMaps(map['notifications']).map(_notifFromJson).toList(),
          platformConfig: map['platformConfig'] is Map
              ? _configFromJson(Map<String, dynamic>.from(map['platformConfig'] as Map))
              : const PlatformConfig(),
          publishDraft: map['publishDraft'] is Map
              ? _draftFromJson(Map<String, dynamic>.from(map['publishDraft'] as Map))
              : null,
          chatThreads: _listOfMaps(map['chatThreads']).map(_threadFromJson).toList(),
          messagesByThread: _messagesMapFromJson(map['messagesByThread']),
          rideAlerts: _listOfMaps(map['rideAlerts']).map(_alertFromJson).toList(),
          reviews: _listOfMaps(map['reviews']).map(_reviewFromJson).toList(),
          emergencyContacts: _listOfMaps(map['emergencyContacts']).map(_contactFromJson).toList(),
          liveLocationShared: map['liveLocationShared'] != false,
          pushNotificationsEnabled: map['pushNotificationsEnabled'] != false,
          tripOffersEnabled: map['tripOffersEnabled'] == true,
        );
      }

      // Legacy keys fallback (older app builds)
      final hasLegacy = prefs.containsKey(_onboardingKey) || prefs.containsKey(_authenticatedKey);
      if (!hasLegacy) return null;
      return PersistedAppState(
        hasCompletedOnboarding: prefs.getBool(_onboardingKey) ?? false,
        isAuthenticated: prefs.getBool(_authenticatedKey) ?? false,
        activeRole: _enumByName(UserRole.values, prefs.getString(_roleKey), UserRole.passenger),
        lastRoute: prefs.getString(_lastRouteKey) ?? '',
        phoneForOtp: '',
        emailForOtp: '',
        otpSenderEmail: 'reneu.ev@gmail.com',
        emailOtpSent: false,
        currentUser: const UserProfile(id: '', firstName: '', lastName: '', email: '', phone: '', city: ''),
        activePublisherId: '',
        publishers: const [],
        activeDriverId: '',
        drivers: const [],
        vehicles: const [],
        rides: const [],
        bookings: const [],
        activeBookingId: null,
        transactions: const [],
        safetyReports: const [],
        adminAuditLogs: const [],
        managedAccounts: const [],
        notifications: const [],
        platformConfig: const PlatformConfig(),
      );
    } catch (e) {
      debugPrint('[SessionStateStore] Load error: $e');
      return null;
    }
  }

  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_fullStateKey);
      await prefs.remove(_authenticatedKey);
      await prefs.remove(_lastRouteKey);
    } catch (_) {}
  }

  // --- Helpers ---

  static List<Map<String, dynamic>> _listOfMaps(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static T _enumByName<T extends Enum>(List<T> values, dynamic raw, T fallback) {
    final name = (raw ?? '').toString();
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  static Map<String, dynamic> _userToJson(UserProfile u) => {
        'id': u.id,
        'firstName': u.firstName,
        'lastName': u.lastName,
        'email': u.email,
        'phone': u.phone,
        'city': u.city,
        'role': u.role.name,
        'isActive': u.isActive,
        'bio': u.bio,
        'photoUrl': u.photoUrl,
        'memberSince': u.memberSince,
        'rating': u.rating,
        'reviewCount': u.reviewCount,
        'ridesTaken': u.ridesTaken,
        'ridesPublished': u.ridesPublished,
        'verification': {
          'phoneVerified': u.verification.phoneVerified,
          'emailVerified': u.verification.emailVerified,
          'governmentIdStatus': u.verification.governmentIdStatus.name,
          'driverLicenseStatus': u.verification.driverLicenseStatus.name,
          'selfieStatus': u.verification.selfieStatus.name,
        },
        'preferences': _prefsToJson(u.preferences),
      };

  static UserProfile _userFromJson(Map<String, dynamic> m) {
    final v = m['verification'] is Map ? Map<String, dynamic>.from(m['verification'] as Map) : const <String, dynamic>{};
    return UserProfile(
      id: (m['id'] ?? '').toString(),
      firstName: (m['firstName'] ?? '').toString(),
      lastName: (m['lastName'] ?? '').toString(),
      email: (m['email'] ?? '').toString(),
      phone: (m['phone'] ?? '').toString(),
      city: (m['city'] ?? '').toString(),
      role: _enumByName(UserRole.values, m['role'], UserRole.passenger),
      isActive: m['isActive'] != false,
      bio: (m['bio'] ?? '').toString(),
      photoUrl: m['photoUrl'] as String?,
      memberSince: (m['memberSince'] ?? '2026').toString(),
      rating: (m['rating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (m['reviewCount'] as num?)?.toInt() ?? 0,
      ridesTaken: (m['ridesTaken'] as num?)?.toInt() ?? 0,
      ridesPublished: (m['ridesPublished'] as num?)?.toInt() ?? 0,
      verification: VerificationState(
        phoneVerified: v['phoneVerified'] == true,
        emailVerified: v['emailVerified'] == true,
        governmentIdStatus: _enumByName(VerificationStatus.values, v['governmentIdStatus'], VerificationStatus.unverified),
        driverLicenseStatus: _enumByName(VerificationStatus.values, v['driverLicenseStatus'], VerificationStatus.unverified),
        selfieStatus: _enumByName(VerificationStatus.values, v['selfieStatus'], VerificationStatus.unverified),
      ),
      preferences: m['preferences'] is Map
          ? _prefsFromJson(Map<String, dynamic>.from(m['preferences'] as Map))
          : const TravelPreferences(),
    );
  }

  static Map<String, dynamic> _prefsToJson(TravelPreferences p) => {
        'chatty': p.chatty,
        'music': p.music,
        'smokingAllowed': p.smokingAllowed,
        'petsAllowed': p.petsAllowed,
        'luggageFriendly': p.luggageFriendly,
      };

  static TravelPreferences _prefsFromJson(Map<String, dynamic> m) => TravelPreferences(
        chatty: m['chatty'] != false,
        music: m['music'] != false,
        smokingAllowed: m['smokingAllowed'] == true,
        petsAllowed: m['petsAllowed'] != false,
        luggageFriendly: m['luggageFriendly'] != false,
      );

  static Map<String, dynamic> _publisherToJson(PublisherAccount p) => {
        'publisherId': p.publisherId,
        'companyName': p.companyName,
        'ownerName': p.ownerName,
        'city': p.city,
        'phone': p.phone,
      };

  static PublisherAccount _publisherFromJson(Map<String, dynamic> m) => PublisherAccount(
        publisherId: (m['publisherId'] ?? '').toString(),
        companyName: (m['companyName'] ?? '').toString(),
        ownerName: (m['ownerName'] ?? '').toString(),
        city: (m['city'] ?? '').toString(),
        phone: (m['phone'] ?? '').toString(),
      );

  static Map<String, dynamic> _driverToJson(DriverRecord d) => {
        'driverId': d.driverId,
        'fullName': d.fullName,
        'phone': d.phone,
        'homeTerminal': d.homeTerminal,
        'licenseNumber': d.licenseNumber,
        'licenseExpiryDate': d.licenseExpiryDate.toIso8601String(),
        'licenseDocumentUrl': d.licenseDocumentUrl,
        'aadhaarNumber': d.aadhaarNumber,
        'dlFrontImage': d.dlFrontImage,
        'dlBackImage': d.dlBackImage,
        'aadhaarFrontImage': d.aadhaarFrontImage,
        'aadhaarBackImage': d.aadhaarBackImage,
        'approvalStatus': d.approvalStatus.name,
        'rejectionReason': d.rejectionReason,
        'assignedPublisherId': d.assignedPublisherId,
        'onboardingSource': d.onboardingSource,
        'isShiftActive': d.isShiftActive,
        'currentLat': d.currentLat,
        'currentLng': d.currentLng,
        'rating': d.rating,
        'completedTrips': d.completedTrips,
        'totalEarningsInr': d.totalEarningsInr,
        'acceptanceRatePercent': d.acceptanceRatePercent,
      };

  static DriverRecord _driverFromJson(Map<String, dynamic> m) => DriverRecord(
        driverId: (m['driverId'] ?? '').toString(),
        fullName: (m['fullName'] ?? '').toString(),
        phone: (m['phone'] ?? '').toString(),
        homeTerminal: (m['homeTerminal'] ?? '').toString(),
        licenseNumber: (m['licenseNumber'] ?? '').toString(),
        licenseExpiryDate: DateTime.tryParse((m['licenseExpiryDate'] ?? '').toString()) ?? DateTime.now().add(const Duration(days: 365)),
        licenseDocumentUrl: (m['licenseDocumentUrl'] ?? '').toString(),
        aadhaarNumber: (m['aadhaarNumber'] ?? '').toString(),
        dlFrontImage: (m['dlFrontImage'] ?? '').toString(),
        dlBackImage: (m['dlBackImage'] ?? '').toString(),
        aadhaarFrontImage: (m['aadhaarFrontImage'] ?? '').toString(),
        aadhaarBackImage: (m['aadhaarBackImage'] ?? '').toString(),
        approvalStatus: _enumByName(DriverApprovalStatus.values, m['approvalStatus'], DriverApprovalStatus.pendingVerification),
        rejectionReason: m['rejectionReason'] as String?,
        assignedPublisherId: (m['assignedPublisherId'] ?? '').toString(),
        onboardingSource: (m['onboardingSource'] ?? 'Added by Publisher').toString(),
        isShiftActive: m['isShiftActive'] == true,
        currentLat: (m['currentLat'] as num?)?.toDouble() ?? 19.0653,
        currentLng: (m['currentLng'] as num?)?.toDouble() ?? 72.8687,
        rating: (m['rating'] as num?)?.toDouble() ?? 0.0,
        completedTrips: (m['completedTrips'] as num?)?.toInt() ?? 0,
        totalEarningsInr: (m['totalEarningsInr'] as num?)?.toDouble() ?? 0.0,
        acceptanceRatePercent: (m['acceptanceRatePercent'] as num?)?.toInt() ?? 96,
      );

  static Map<String, dynamic> _vehicleToJson(Vehicle v) => {
        'id': v.id,
        'ownerId': v.ownerId,
        'make': v.make,
        'model': v.model,
        'year': v.year,
        'color': v.color,
        'licensePlate': v.licensePlate,
        'carType': v.carType.name,
        'totalPassengerSeats': v.totalPassengerSeats,
        'luggageCapacity': v.luggageCapacity.name,
        'approvalStatus': v.approvalStatus.name,
        'rejectionReason': v.rejectionReason,
        'rcNumber': v.rcNumber,
        'insuranceExpiry': v.insuranceExpiry,
        'pucExpiry': v.pucExpiry,
        'isDefault': v.isDefault,
        'amenities': v.amenities,
        'disabledSeatIds': v.disabledSeatIds,
      };

  static Vehicle _vehicleFromJson(Map<String, dynamic> m) => Vehicle(
        id: (m['id'] ?? '').toString(),
        ownerId: (m['ownerId'] ?? '').toString(),
        make: (m['make'] ?? '').toString(),
        model: (m['model'] ?? '').toString(),
        year: (m['year'] as num?)?.toInt() ?? 2025,
        color: (m['color'] ?? '').toString(),
        licensePlate: (m['licensePlate'] ?? '').toString(),
        carType: _enumByName(CarType.values, m['carType'], CarType.sedan),
        totalPassengerSeats: (m['totalPassengerSeats'] as num?)?.toInt() ?? 4,
        luggageCapacity: _enumByName(LuggageSize.values, m['luggageCapacity'], LuggageSize.large),
        approvalStatus: _enumByName(VehicleApprovalStatus.values, m['approvalStatus'], VehicleApprovalStatus.pendingApproval),
        rejectionReason: m['rejectionReason'] as String?,
        rcNumber: (m['rcNumber'] ?? '').toString(),
        insuranceExpiry: (m['insuranceExpiry'] ?? '').toString(),
        pucExpiry: (m['pucExpiry'] ?? '').toString(),
        isDefault: m['isDefault'] == true,
        amenities: ((m['amenities'] as List?) ?? const ['AC', 'USB-C']).map((e) => e.toString()).toList(),
        disabledSeatIds: ((m['disabledSeatIds'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );

  static Map<String, dynamic> _locToJson(LocationPoint l) => {
        'name': l.name,
        'address': l.address,
        'city': l.city,
        'latitude': l.latitude,
        'longitude': l.longitude,
      };

  static LocationPoint _locFromJson(Map<String, dynamic> m) => LocationPoint(
        name: (m['name'] ?? '').toString(),
        address: (m['address'] ?? '').toString(),
        city: (m['city'] ?? '').toString(),
        latitude: (m['latitude'] as num?)?.toDouble() ?? 19.0653,
        longitude: (m['longitude'] as num?)?.toDouble() ?? 72.8687,
      );

  static Map<String, dynamic> _seatToJson(SeatSlot s) => {
        'seatId': s.seatId,
        'label': s.label,
        'row': s.row,
        'column': s.column,
        'status': s.status.name,
      };

  static SeatSlot _seatFromJson(Map<String, dynamic> m) => SeatSlot(
        seatId: (m['seatId'] ?? '').toString(),
        label: (m['label'] ?? '').toString(),
        row: (m['row'] as num?)?.toInt() ?? 0,
        column: (m['column'] as num?)?.toInt() ?? 0,
        status: _enumByName(SeatStatus.values, m['status'], SeatStatus.available),
      );

  static Map<String, dynamic> _rideToJson(Ride r) => {
        'id': r.id,
        'publisherId': r.publisherId,
        'assignedDriverId': r.assignedDriverId,
        'driverRejectionReason': r.driverRejectionReason,
        'driverPhase': r.driverPhase.name,
        'driver': _userToJson(r.driver),
        'vehicle': _vehicleToJson(r.vehicle),
        'origin': _locToJson(r.origin),
        'destination': _locToJson(r.destination),
        'intermediateStops': r.intermediateStops.map(_locToJson).toList(),
        'departureDate': r.departureDate,
        'departureTime': r.departureTime,
        'arrivalTime': r.arrivalTime,
        'durationText': r.durationText,
        'distanceKm': r.distanceKm,
        'pricePerSeat': r.pricePerSeat,
        'totalSeats': r.totalSeats,
        'availableSeats': r.availableSeats,
        'seats': r.seats.map(_seatToJson).toList(),
        'bookingMode': r.bookingMode.name,
        'luggageSize': r.luggageSize.name,
        'preferences': _prefsToJson(r.preferences),
        'tripNote': r.tripNote,
        'status': r.status.name,
        'coTravelers': r.coTravelers,
        'isRecurring': r.isRecurring,
        'returnTripAvailable': r.returnTripAvailable,
      };

  static Ride _rideFromJson(Map<String, dynamic> m) => Ride(
        id: (m['id'] ?? '').toString(),
        publisherId: (m['publisherId'] ?? '').toString(),
        assignedDriverId: (m['assignedDriverId'] ?? '').toString(),
        driverRejectionReason: m['driverRejectionReason'] as String?,
        driverPhase: _enumByName(DriverTripPhase.values, m['driverPhase'], DriverTripPhase.assigned),
        driver: m['driver'] is Map
            ? _userFromJson(Map<String, dynamic>.from(m['driver'] as Map))
            : const UserProfile(id: '', firstName: 'Driver', lastName: 'To Be Assigned', email: '', phone: '', city: ''),
        vehicle: m['vehicle'] is Map
            ? _vehicleFromJson(Map<String, dynamic>.from(m['vehicle'] as Map))
            : const Vehicle(id: '', ownerId: '', make: '', model: '', year: 2025, color: '', licensePlate: ''),
        origin: m['origin'] is Map
            ? _locFromJson(Map<String, dynamic>.from(m['origin'] as Map))
            : const LocationPoint(name: 'Mumbai', address: 'Mumbai', city: 'Mumbai', latitude: 19.0653, longitude: 72.8687),
        destination: m['destination'] is Map
            ? _locFromJson(Map<String, dynamic>.from(m['destination'] as Map))
            : const LocationPoint(name: 'Pune', address: 'Pune', city: 'Pune', latitude: 18.5204, longitude: 73.8567),
        intermediateStops: _listOfMaps(m['intermediateStops']).map(_locFromJson).toList(),
        departureDate: (m['departureDate'] ?? '').toString(),
        departureTime: (m['departureTime'] ?? '').toString(),
        arrivalTime: (m['arrivalTime'] ?? '').toString(),
        durationText: (m['durationText'] ?? '').toString(),
        distanceKm: (m['distanceKm'] as num?)?.toInt() ?? 0,
        pricePerSeat: (m['pricePerSeat'] as num?)?.toDouble() ?? 0.0,
        totalSeats: (m['totalSeats'] as num?)?.toInt() ?? 4,
        availableSeats: (m['availableSeats'] as num?)?.toInt() ?? 4,
        seats: _listOfMaps(m['seats']).isNotEmpty ? _listOfMaps(m['seats']).map(_seatFromJson).toList() : null,
        bookingMode: _enumByName(BookingMode.values, m['bookingMode'], BookingMode.instant),
        luggageSize: _enumByName(LuggageSize.values, m['luggageSize'], LuggageSize.medium),
        preferences: m['preferences'] is Map
            ? _prefsFromJson(Map<String, dynamic>.from(m['preferences'] as Map))
            : const TravelPreferences(),
        tripNote: (m['tripNote'] ?? '').toString(),
        // SRC-039: Fail closed — unknown persisted ride status must NEVER default to published/bookable!
        status: _enumByName(RideStatus.values, m['status'], RideStatus.draft),
        coTravelers: ((m['coTravelers'] as List?) ?? const []).map((e) => e.toString()).toList(),
        isRecurring: m['isRecurring'] == true,
        returnTripAvailable: m['returnTripAvailable'] == true,
      );

  static Map<String, dynamic> _bookingToJson(Booking b) => {
        'id': b.id,
        'rideId': b.rideId,
        'ride': _rideToJson(b.ride),
        'passengerId': b.passengerId,
        'passengerName': b.passengerName,
        'passengerPhone': b.passengerPhone,
        'passengerRating': b.passengerRating,
        'seatIds': b.seatIds,
        'pickupNote': b.pickupNote,
        'messageToDriver': b.messageToDriver,
        'seatPriceTotal': b.seatPriceTotal,
        'platformFee': b.platformFee,
        'discount': b.discount,
        'taxAmount': b.taxAmount,
        'totalAmount': b.totalAmount,
        'status': b.status.name,
        'boardingOtp': b.boardingOtp,
        'passCode': b.passCode,
        'createdAt': b.createdAt,
        'cancellationReason': b.cancellationReason,
        'cancelledHoursBeforeDeparture': b.cancelledHoursBeforeDeparture,
      };

  static Booking _bookingFromJson(Map<String, dynamic> m, Map<String, Ride> rideById) {
    final rideId = (m['rideId'] ?? '').toString();
    final ride = rideById[rideId] ??
        (m['ride'] is Map
            ? _rideFromJson(Map<String, dynamic>.from(m['ride'] as Map))
            : Ride(
                id: rideId,
                driver: const UserProfile(id: '', firstName: 'Driver', lastName: '', email: '', phone: '', city: ''),
                vehicle: const Vehicle(id: '', ownerId: '', make: '', model: '', year: 2025, color: '', licensePlate: ''),
                origin: const LocationPoint(name: 'Origin', address: '', city: '', latitude: 19.0, longitude: 72.8),
                destination: const LocationPoint(name: 'Dest', address: '', city: '', latitude: 18.5, longitude: 73.8),
                departureDate: '',
                departureTime: '',
                arrivalTime: '',
                durationText: '',
                distanceKm: 0,
                pricePerSeat: 0,
                totalSeats: 4,
                availableSeats: 4,
              ));
    return Booking(
      id: (m['id'] ?? '').toString(),
      rideId: rideId,
      ride: ride,
      passengerId: (m['passengerId'] ?? '').toString(),
      passengerName: (m['passengerName'] ?? '').toString(),
      passengerPhone: (m['passengerPhone'] ?? '').toString(),
      passengerRating: (m['passengerRating'] as num?)?.toDouble() ?? 4.9,
      seatIds: ((m['seatIds'] as List?) ?? const []).map((e) => e.toString()).toList(),
      pickupNote: (m['pickupNote'] ?? '').toString(),
      messageToDriver: (m['messageToDriver'] ?? '').toString(),
      seatPriceTotal: (m['seatPriceTotal'] as num?)?.toDouble() ?? 0.0,
      platformFee: (m['platformFee'] as num?)?.toDouble() ?? 0.0,
      discount: (m['discount'] as num?)?.toDouble() ?? 0.0,
      taxAmount: (m['taxAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (m['totalAmount'] as num?)?.toDouble() ?? 0.0,
      status: _enumByName(BookingStatus.values, m['status'], BookingStatus.pendingPayment),
      boardingOtp: (m['boardingOtp'] ?? '0000').toString(),
      passCode: (m['passCode'] ?? '').toString(),
      createdAt: (m['createdAt'] ?? '').toString(),
      cancellationReason: m['cancellationReason'] as String?,
      cancelledHoursBeforeDeparture: (m['cancelledHoursBeforeDeparture'] as num?)?.toInt(),
    );
  }

  static Map<String, dynamic> _txnToJson(PaymentTransaction t) => {
        'id': t.id,
        'bookingId': t.bookingId,
        'title': t.title,
        'subtitle': t.subtitle,
        'date': t.date,
        'amount': t.amount,
        'paymentMethod': t.paymentMethod.name,
        'status': t.status.name,
        'type': t.type.name,
      };

  static PaymentTransaction _txnFromJson(Map<String, dynamic> m) => PaymentTransaction(
        id: (m['id'] ?? '').toString(),
        bookingId: (m['bookingId'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        subtitle: (m['subtitle'] ?? '').toString(),
        date: (m['date'] ?? '').toString(),
        amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
        paymentMethod: _enumByName(PaymentMethodType.values, m['paymentMethod'], PaymentMethodType.upi),
        status: _enumByName(TransactionStatus.values, m['status'], TransactionStatus.completed),
        type: _enumByName(TransactionType.values, m['type'], TransactionType.payment),
      );

  static Map<String, dynamic> _reportToJson(SafetyReport r) => {
        'id': r.id,
        'rideId': r.rideId,
        'reportedByUserId': r.reportedByUserId,
        'targetRole': r.targetRole.name,
        'incidentKind': r.incidentKind.name,
        'issueType': r.issueType.name,
        'rideReference': r.rideReference,
        'description': r.description,
        'evidenceNote': r.evidenceNote,
        'status': r.status.name,
        'latitude': r.latitude,
        'longitude': r.longitude,
        'createdAt': r.createdAt,
      };

  static SafetyReport _reportFromJson(Map<String, dynamic> m) => SafetyReport(
        id: (m['id'] ?? '').toString(),
        rideId: (m['rideId'] ?? '').toString(),
        reportedByUserId: (m['reportedByUserId'] ?? '').toString(),
        targetRole: _enumByName(UserRole.values, m['targetRole'], UserRole.driver),
        incidentKind: _enumByName(IncidentKind.values, m['incidentKind'], IncidentKind.dispute),
        issueType: _enumByName(ReportIssueType.values, m['issueType'], ReportIssueType.safetyConcern),
        rideReference: (m['rideReference'] ?? '').toString(),
        description: (m['description'] ?? '').toString(),
        evidenceNote: (m['evidenceNote'] ?? '').toString(),
        status: _enumByName(IncidentStatus.values, m['status'], IncidentStatus.open),
        latitude: (m['latitude'] as num?)?.toDouble() ?? 19.0,
        longitude: (m['longitude'] as num?)?.toDouble() ?? 72.8,
        createdAt: (m['createdAt'] ?? '').toString(),
      );

  static Map<String, dynamic> _auditToJson(AdminAuditLog a) => {
        'logId': a.logId,
        'adminUserId': a.adminUserId,
        'actionTaken': a.actionTaken,
        'targetEntityId': a.targetEntityId,
        'reasonNote': a.reasonNote,
        'timestamp': a.timestamp,
      };

  static AdminAuditLog _auditFromJson(Map<String, dynamic> m) => AdminAuditLog(
        logId: (m['logId'] ?? '').toString(),
        adminUserId: (m['adminUserId'] ?? '').toString(),
        actionTaken: (m['actionTaken'] ?? '').toString(),
        targetEntityId: (m['targetEntityId'] ?? '').toString(),
        reasonNote: (m['reasonNote'] ?? '').toString(),
        timestamp: (m['timestamp'] ?? '').toString(),
      );

  static Map<String, dynamic> _managedToJson(ManagedAccount a) => {
        'accountId': a.accountId,
        'name': a.name,
        'email': a.email,
        'role': a.role.name,
        'isSuspended': a.isSuspended,
        'isModerator': a.isModerator,
      };

  static ManagedAccount _managedFromJson(Map<String, dynamic> m) => ManagedAccount(
        accountId: (m['accountId'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        email: (m['email'] ?? '').toString(),
        role: _enumByName(UserRole.values, m['role'], UserRole.passenger),
        isSuspended: m['isSuspended'] == true,
        isModerator: m['isModerator'] == true,
      );

  static Map<String, dynamic> _notifToJson(AppNotification n) => {
        'id': n.id,
        'title': n.title,
        'body': n.body,
        'timestamp': n.timestamp,
        'category': n.category.name,
        'isRead': n.isRead,
      };

  static AppNotification _notifFromJson(Map<String, dynamic> m) => AppNotification(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        body: (m['body'] ?? '').toString(),
        timestamp: (m['timestamp'] ?? '').toString(),
        category: _enumByName(NotificationCategory.values, m['category'], NotificationCategory.systemNotice),
        isRead: m['isRead'] == true,
      );

  static Map<String, dynamic> _configToJson(PlatformConfig c) => {
        'platformCommissionPercent': c.platformCommissionPercent,
        'gstPercent': c.gstPercent,
        'baseRatePerKmInr': c.baseRatePerKmInr,
        'surgeCapMultiplier': c.surgeCapMultiplier,
        'fullRefundLeadHours': c.fullRefundLeadHours,
        'partialRefundLeadHours': c.partialRefundLeadHours,
        'maxAdvanceBookingMonths': c.maxAdvanceBookingMonths,
      };

  static PlatformConfig _configFromJson(Map<String, dynamic> m) => PlatformConfig(
        platformCommissionPercent: (m['platformCommissionPercent'] as num?)?.toDouble() ?? 10.0,
        gstPercent: (m['gstPercent'] as num?)?.toDouble() ?? 5.0,
        baseRatePerKmInr: (m['baseRatePerKmInr'] as num?)?.toDouble() ?? 4.0,
        surgeCapMultiplier: (m['surgeCapMultiplier'] as num?)?.toDouble() ?? 1.5,
        fullRefundLeadHours: (m['fullRefundLeadHours'] as num?)?.toInt() ?? 24,
        partialRefundLeadHours: (m['partialRefundLeadHours'] as num?)?.toInt() ?? 4,
        maxAdvanceBookingMonths: ((m['maxAdvanceBookingMonths'] as num?)?.toInt() ?? 3).clamp(1, 24),
      );

  static Map<String, dynamic> _draftToJson(PublishRideDraft d) => {
        'origin': _locToJson(d.origin),
        'destination': _locToJson(d.destination),
        'intermediateStop': d.intermediateStop,
        'date': d.date,
        'departureTime': d.departureTime,
        'isRecurring': d.isRecurring,
        'returnTripAvailable': d.returnTripAvailable,
        'seatsAvailable': d.seatsAvailable,
        'pricePerSeat': d.pricePerSeat,
        'selectedVehicleId': d.selectedVehicleId,
        'selectedDriverId': d.selectedDriverId,
        'preferences': _prefsToJson(d.preferences),
        'bookingMode': d.bookingMode.name,
        'tripNote': d.tripNote,
        'disabledSeatIds': d.disabledSeatIds,
      };

  static PublishRideDraft _draftFromJson(Map<String, dynamic> m) => PublishRideDraft(
        origin: m['origin'] is Map
            ? _locFromJson(Map<String, dynamic>.from(m['origin'] as Map))
            : const LocationPoint(
                name: 'Bandra Kurla Complex (BKC)',
                address: 'Bandra East, Mumbai, Maharashtra',
                city: 'Mumbai',
                latitude: 19.0653,
                longitude: 72.8687,
              ),
        destination: m['destination'] is Map
            ? _locFromJson(Map<String, dynamic>.from(m['destination'] as Map))
            : const LocationPoint(
                name: 'Hinjewadi Phase 2 IT Park',
                address: 'Rajiv Gandhi Infotech Park, Pune, Maharashtra',
                city: 'Pune',
                latitude: 18.5913,
                longitude: 73.7389,
              ),
        intermediateStop: (m['intermediateStop'] ?? '').toString(),
        date: (m['date'] ?? '').toString(),
        departureTime: (m['departureTime'] ?? '07:30 AM').toString(),
        isRecurring: m['isRecurring'] == true,
        returnTripAvailable: m['returnTripAvailable'] == true,
        seatsAvailable: (m['seatsAvailable'] as num?)?.toInt() ?? 3,
        pricePerSeat: (m['pricePerSeat'] as num?)?.toDouble() ?? 550.0,
        selectedVehicleId: (m['selectedVehicleId'] ?? '').toString(),
        selectedDriverId: (m['selectedDriverId'] ?? '').toString(),
        preferences: m['preferences'] is Map
            ? _prefsFromJson(Map<String, dynamic>.from(m['preferences'] as Map))
            : const TravelPreferences(),
        bookingMode: _enumByName(BookingMode.values, m['bookingMode'], BookingMode.instant),
        tripNote: (m['tripNote'] ?? '').toString(),
        disabledSeatIds: ((m['disabledSeatIds'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );

  static Map<String, dynamic> _threadToJson(ChatThread t) => {
        'id': t.id,
        'participantId': t.participantId,
        'participantName': t.participantName,
        'participantInitials': t.participantInitials,
        'rideSummary': t.rideSummary,
        'lastMessage': t.lastMessage,
        'lastTimestamp': t.lastTimestamp,
        'unreadCount': t.unreadCount,
      };

  static ChatThread _threadFromJson(Map<String, dynamic> m) => ChatThread(
        id: (m['id'] ?? '').toString(),
        participantId: (m['participantId'] ?? '').toString(),
        participantName: (m['participantName'] ?? '').toString(),
        participantInitials: (m['participantInitials'] ?? 'RF').toString(),
        rideSummary: (m['rideSummary'] ?? '').toString(),
        lastMessage: (m['lastMessage'] ?? '').toString(),
        lastTimestamp: (m['lastTimestamp'] ?? '').toString(),
        unreadCount: (m['unreadCount'] as num?)?.toInt() ?? 0,
      );

  static Map<String, dynamic> _msgToJson(ChatMessage m) => {
        'id': m.id,
        'threadId': m.threadId,
        'senderId': m.senderId,
        'content': m.content,
        'timestamp': m.timestamp,
        'isFromCurrentUser': m.isFromCurrentUser,
      };

  static ChatMessage _msgFromJson(Map<String, dynamic> m) => ChatMessage(
        id: (m['id'] ?? '').toString(),
        threadId: (m['threadId'] ?? '').toString(),
        senderId: (m['senderId'] ?? '').toString(),
        content: (m['content'] ?? '').toString(),
        timestamp: (m['timestamp'] ?? '').toString(),
        isFromCurrentUser: m['isFromCurrentUser'] == true,
      );

  static Map<String, List<ChatMessage>> _messagesMapFromJson(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, List<ChatMessage>>{};
    raw.forEach((key, value) {
      out[key.toString()] = _listOfMaps(value).map(_msgFromJson).toList();
    });
    return out;
  }

  static Map<String, dynamic> _alertToJson(RideAlert a) => {
        'id': a.id,
        'originCity': a.originCity,
        'destinationCity': a.destinationCity,
        'dateLabel': a.dateLabel,
        'maxPrice': a.maxPrice,
        'isActive': a.isActive,
      };

  static RideAlert _alertFromJson(Map<String, dynamic> m) => RideAlert(
        id: (m['id'] ?? '').toString(),
        originCity: (m['originCity'] ?? '').toString(),
        destinationCity: (m['destinationCity'] ?? '').toString(),
        dateLabel: (m['dateLabel'] ?? 'Flexible Dates').toString(),
        maxPrice: (m['maxPrice'] as num?)?.toDouble() ?? 500.0,
        isActive: m['isActive'] != false,
      );

  static Map<String, dynamic> _reviewToJson(Review r) => {
        'id': r.id,
        'targetUserId': r.targetUserId,
        'reviewerName': r.reviewerName,
        'reviewerInitials': r.reviewerInitials,
        'rating': r.rating,
        'dateLabel': r.dateLabel,
        'tags': r.tags,
        'comment': r.comment,
        'privateNote': r.privateNote,
      };

  static Review _reviewFromJson(Map<String, dynamic> m) => Review(
        id: (m['id'] ?? '').toString(),
        targetUserId: (m['targetUserId'] ?? '').toString(),
        reviewerName: (m['reviewerName'] ?? '').toString(),
        reviewerInitials: (m['reviewerInitials'] ?? 'RF').toString(),
        rating: (m['rating'] as num?)?.toInt() ?? 5,
        dateLabel: (m['dateLabel'] ?? '').toString(),
        tags: ((m['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        comment: (m['comment'] ?? '').toString(),
        privateNote: m['privateNote'] as String?,
      );

  static Map<String, dynamic> _contactToJson(EmergencyContact c) => {
        'id': c.id,
        'name': c.name,
        'relationship': c.relationship,
        'phone': c.phone,
      };

  static EmergencyContact _contactFromJson(Map<String, dynamic> m) => EmergencyContact(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        relationship: (m['relationship'] ?? 'Trusted Contact').toString(),
        phone: (m['phone'] ?? '').toString(),
      );
}
