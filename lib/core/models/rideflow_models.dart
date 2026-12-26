import 'package:flutter/foundation.dart';

/// Four platform roles from the Carpool 4-Role Architecture specification.
enum UserRole {
  passenger('Passenger', 'Search, book seats & track rides'),
  driver('Driver', 'Accept trips, verify OTP & navigate'),
  publisher('Publisher', 'Manage fleet, vehicles, rides & payouts'),
  admin('Admin', 'KYC approvals, live SOS & platform economics');

  final String label;
  final String subtitle;
  const UserRole(this.label, this.subtitle);
}

/// Section 4: Driver Approval State Machine
enum DriverApprovalStatus {
  pendingVerification('pending_verification', 'Pending Verification'),
  approved('approved', 'Approved'),
  rejected('rejected', 'Rejected'),
  suspended('suspended', 'Suspended');

  final String code;
  final String label;
  const DriverApprovalStatus(this.code, this.label);
}

/// Section 4: Vehicle Approval State Machine
enum VehicleApprovalStatus {
  pendingApproval('pending_approval', 'Pending Approval'),
  approved('approved', 'Approved'),
  rejected('rejected', 'Rejected'),
  inactive('inactive', 'Inactive');

  final String code;
  final String label;
  const VehicleApprovalStatus(this.code, this.label);
}

/// Section 4: Trip Lifecycle State Machine
enum RideStatus {
  draft('draft', 'Draft'),
  awaitingDriver('awaiting_driver', 'Awaiting Driver'),
  published('published', 'Published'),
  ongoing('ongoing', 'Ongoing'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  final String code;
  final String label;
  const RideStatus(this.code, this.label);
}

/// Section 4: Booking & Refund State Machine
enum BookingStatus {
  pendingPayment('pending_payment', 'Pending Payment'),
  confirmed('confirmed', 'Confirmed'),
  checkedIn('checked_in', 'Checked In'),
  completed('completed', 'Completed'),
  cancelledRefundRequested('cancelled_refund_requested', 'Refund Requested'),
  refundProcessing('refund_processing', 'Refund Processing'),
  refunded('refunded', 'Refunded'),
  declined('declined', 'Declined');

  final String code;
  final String label;
  const BookingStatus(this.code, this.label);
}

enum VerificationStatus { verified, pending, unverified, rejected }

class VerificationState {
  final bool phoneVerified;
  final bool emailVerified;
  final VerificationStatus governmentIdStatus;
  final VerificationStatus driverLicenseStatus;
  final VerificationStatus selfieStatus;

  const VerificationState({
    this.phoneVerified = true,
    this.emailVerified = true,
    this.governmentIdStatus = VerificationStatus.verified,
    this.driverLicenseStatus = VerificationStatus.verified,
    this.selfieStatus = VerificationStatus.pending,
  });

  bool get isFullyVerified =>
      phoneVerified && emailVerified && governmentIdStatus == VerificationStatus.verified;

  VerificationState copyWith({
    bool? phoneVerified,
    bool? emailVerified,
    VerificationStatus? governmentIdStatus,
    VerificationStatus? driverLicenseStatus,
    VerificationStatus? selfieStatus,
  }) {
    return VerificationState(
      phoneVerified: phoneVerified ?? this.phoneVerified,
      emailVerified: emailVerified ?? this.emailVerified,
      governmentIdStatus: governmentIdStatus ?? this.governmentIdStatus,
      driverLicenseStatus: driverLicenseStatus ?? this.driverLicenseStatus,
      selfieStatus: selfieStatus ?? this.selfieStatus,
    );
  }
}

class TravelPreferences {
  final bool chatty;
  final bool music;
  final bool smokingAllowed;
  final bool petsAllowed;
  final bool luggageFriendly;

  const TravelPreferences({
    this.chatty = true,
    this.music = true,
    this.smokingAllowed = false,
    this.petsAllowed = true,
    this.luggageFriendly = true,
  });

  TravelPreferences copyWith({
    bool? chatty,
    bool? music,
    bool? smokingAllowed,
    bool? petsAllowed,
    bool? luggageFriendly,
  }) {
    return TravelPreferences(
      chatty: chatty ?? this.chatty,
      music: music ?? this.music,
      smokingAllowed: smokingAllowed ?? this.smokingAllowed,
      petsAllowed: petsAllowed ?? this.petsAllowed,
      luggageFriendly: luggageFriendly ?? this.luggageFriendly,
    );
  }
}

class UserProfile {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String city;
  final UserRole role;
  final bool isActive;
  final String bio;
  final String? photoUrl;
  final String memberSince;
  final double rating;
  final int reviewCount;
  final int ridesTaken;
  final int ridesPublished;
  final VerificationState verification;
  final TravelPreferences preferences;

  const UserProfile({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.city,
    this.role = UserRole.passenger,
    this.isActive = true,
    this.bio = '',
    this.photoUrl,
    this.memberSince = '2026',
    this.rating = 0.0,
    this.reviewCount = 0,
    this.ridesTaken = 0,
    this.ridesPublished = 0,
    this.verification = const VerificationState(
      phoneVerified: false,
      emailVerified: false,
      governmentIdStatus: VerificationStatus.unverified,
      driverLicenseStatus: VerificationStatus.unverified,
      selfieStatus: VerificationStatus.unverified,
    ),
    this.preferences = const TravelPreferences(),
  });

  String get fullName => '$firstName $lastName'.trim();
  String get handle {
    final raw = '${firstName.toLowerCase()}${lastName.toLowerCase()}'.replaceAll(RegExp(r'\s+'), '');
    return raw.isEmpty ? '@rideflow_member' : '@$raw';
  }
  String get initials {
    final f = firstName.isNotEmpty ? firstName[0] : 'R';
    final l = lastName.isNotEmpty ? lastName[0] : 'F';
    return '$f$l'.toUpperCase();
  }

  UserProfile copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? city,
    UserRole? role,
    bool? isActive,
    String? bio,
    String? photoUrl,
    double? rating,
    int? reviewCount,
    int? ridesTaken,
    int? ridesPublished,
    VerificationState? verification,
    TravelPreferences? preferences,
  }) {
    return UserProfile(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      bio: bio ?? this.bio,
      photoUrl: photoUrl ?? this.photoUrl,
      memberSince: memberSince,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      ridesTaken: ridesTaken ?? this.ridesTaken,
      ridesPublished: ridesPublished ?? this.ridesPublished,
      verification: verification ?? this.verification,
      preferences: preferences ?? this.preferences,
    );
  }
}

/// Unique Publisher Fleet Account — each Publisher gets a unique ID (e.g. PUB-1001).
/// Drivers must register using a valid Publisher ID and can ONLY be seen/assigned by that Publisher.
class PublisherAccount {
  final String publisherId;
  final String companyName;
  final String ownerName;
  final String city;
  final String phone;

  const PublisherAccount({
    required this.publisherId,
    required this.companyName,
    required this.ownerName,
    required this.city,
    required this.phone,
  });
}

/// Section 5: `drivers/{driverId}` Firestore model
class DriverRecord {
  final String driverId;
  final String fullName;
  final String phone;
  final String homeTerminal;
  final String licenseNumber;
  final DateTime licenseExpiryDate;
  final String licenseDocumentUrl;
  final String aadhaarNumber;
  final String dlFrontImage;
  final String dlBackImage;
  final String aadhaarFrontImage;
  final String aadhaarBackImage;
  final DriverApprovalStatus approvalStatus;
  final String? rejectionReason;
  final String assignedPublisherId;
  final String onboardingSource;
  final bool isShiftActive;
  final double currentLat;
  final double currentLng;
  final double rating;
  final int completedTrips;
  final double totalEarningsInr;
  final int acceptanceRatePercent;

  const DriverRecord({
    required this.driverId,
    required this.fullName,
    required this.phone,
    required this.homeTerminal,
    required this.licenseNumber,
    required this.licenseExpiryDate,
    this.licenseDocumentUrl = 'licenses/dl_verified.jpg',
    this.aadhaarNumber = 'XXXX XXXX 4821',
    this.dlFrontImage = 'licenses/dl_front.jpg',
    this.dlBackImage = 'licenses/dl_back.jpg',
    this.aadhaarFrontImage = 'licenses/aadhaar_front.jpg',
    this.aadhaarBackImage = 'licenses/aadhaar_back.jpg',
    this.approvalStatus = DriverApprovalStatus.approved,
    this.rejectionReason,
    this.assignedPublisherId = '',
    this.onboardingSource = 'Added by Publisher',
    this.isShiftActive = false,
    this.currentLat = 19.0653,
    this.currentLng = 72.8687,
    this.rating = 4.9,
    this.completedTrips = 84,
    this.totalEarningsInr = 24800.0,
    this.acceptanceRatePercent = 96,
  });

  int get daysToExpiry => licenseExpiryDate.difference(DateTime.now()).inDays;
  bool get isExpiringSoon => daysToExpiry <= 30 && daysToExpiry > 0;
  bool get isExpired => daysToExpiry <= 0;
  bool get hasCompleteKycDocuments =>
      dlFrontImage.trim().isNotEmpty &&
      dlBackImage.trim().isNotEmpty &&
      aadhaarFrontImage.trim().isNotEmpty &&
      aadhaarBackImage.trim().isNotEmpty;

  String get initials {
    final parts = fullName.split(' ').where((e) => e.isNotEmpty).toList();
    return parts.map((e) => e[0]).take(2).join().toUpperCase();
  }

  DriverRecord copyWith({
    String? fullName,
    String? phone,
    String? homeTerminal,
    String? licenseNumber,
    DateTime? licenseExpiryDate,
    String? licenseDocumentUrl,
    String? aadhaarNumber,
    String? dlFrontImage,
    String? dlBackImage,
    String? aadhaarFrontImage,
    String? aadhaarBackImage,
    DriverApprovalStatus? approvalStatus,
    String? rejectionReason,
    bool clearRejection = false,
    bool? isShiftActive,
    double? currentLat,
    double? currentLng,
    int? completedTrips,
    double? totalEarningsInr,
    int? acceptanceRatePercent,
  }) {
    return DriverRecord(
      driverId: driverId,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      homeTerminal: homeTerminal ?? this.homeTerminal,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      licenseExpiryDate: licenseExpiryDate ?? this.licenseExpiryDate,
      licenseDocumentUrl: licenseDocumentUrl ?? this.licenseDocumentUrl,
      aadhaarNumber: aadhaarNumber ?? this.aadhaarNumber,
      dlFrontImage: dlFrontImage ?? this.dlFrontImage,
      dlBackImage: dlBackImage ?? this.dlBackImage,
      aadhaarFrontImage: aadhaarFrontImage ?? this.aadhaarFrontImage,
      aadhaarBackImage: aadhaarBackImage ?? this.aadhaarBackImage,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      rejectionReason: clearRejection ? null : (rejectionReason ?? this.rejectionReason),
      assignedPublisherId: assignedPublisherId,
      onboardingSource: onboardingSource,
      isShiftActive: isShiftActive ?? this.isShiftActive,
      currentLat: currentLat ?? this.currentLat,
      currentLng: currentLng ?? this.currentLng,
      rating: rating,
      completedTrips: completedTrips ?? this.completedTrips,
      totalEarningsInr: totalEarningsInr ?? this.totalEarningsInr,
      acceptanceRatePercent: acceptanceRatePercent ?? this.acceptanceRatePercent,
    );
  }
}

class LocationPoint {
  final String name;
  final String address;
  final String city;
  final double latitude;
  final double longitude;

  const LocationPoint({
    required this.name,
    required this.address,
    required this.city,
    required this.latitude,
    required this.longitude,
  });

  LocationPoint copyWith({
    String? name,
    String? address,
    String? city,
    double? latitude,
    double? longitude,
  }) {
    return LocationPoint(
      name: name ?? this.name,
      address: address ?? this.address,
      city: city ?? this.city,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}

class PopularRoute {
  final String id;
  final LocationPoint origin;
  final LocationPoint destination;
  final double startingPrice;
  final int activeRidesCount;
  final String estimatedDuration;

  const PopularRoute({
    required this.id,
    required this.origin,
    required this.destination,
    required this.startingPrice,
    required this.activeRidesCount,
    required this.estimatedDuration,
  });
}

enum CarType {
  sedan('Sedan'),
  suv('SUV'),
  hatchback('Hatchback'),
  van('MPV / Van');

  final String label;
  const CarType(this.label);
}

enum LuggageSize {
  small('Small'),
  medium('Medium'),
  large('Large');

  final String label;
  const LuggageSize(this.label);
}

/// Section 5: `vehicles/{vehicleId}` with RC, Insurance, PUC compliance metadata
class Vehicle {
  final String id;
  final String ownerId;
  final String make;
  final String model;
  final int year;
  final String color;
  final String licensePlate;
  final CarType carType;
  final int totalPassengerSeats;
  final LuggageSize luggageCapacity;
  final VehicleApprovalStatus approvalStatus;
  final String? rejectionReason;
  final String rcNumber;
  final String insuranceExpiry;
  final String pucExpiry;
  final bool isDefault;
  final List<String> amenities;
  final List<String> disabledSeatIds;

  const Vehicle({
    required this.id,
    required this.ownerId,
    required this.make,
    required this.model,
    required this.year,
    required this.color,
    required this.licensePlate,
    this.carType = CarType.sedan,
    this.totalPassengerSeats = 4,
    this.luggageCapacity = LuggageSize.large,
    this.approvalStatus = VehicleApprovalStatus.approved,
    this.rejectionReason,
    this.rcNumber = 'RC-MH02-2024-8821',
    this.insuranceExpiry = '2027-08-31',
    this.pucExpiry = '2027-02-28',
    this.isDefault = false,
    this.amenities = const ['AC', 'USB-C', 'Trunk Space'],
    this.disabledSeatIds = const [],
  });

  bool get isVerified => approvalStatus == VehicleApprovalStatus.approved;
  String get displayName => '$make $model';

  Vehicle copyWith({
    String? make,
    String? model,
    int? year,
    String? color,
    String? licensePlate,
    CarType? carType,
    int? totalPassengerSeats,
    bool? isDefault,
    VehicleApprovalStatus? approvalStatus,
    String? rejectionReason,
    bool clearRejection = false,
    String? rcNumber,
    String? insuranceExpiry,
    String? pucExpiry,
    List<String>? amenities,
    List<String>? disabledSeatIds,
  }) =>
      Vehicle(
        id: id,
        ownerId: ownerId,
        make: make ?? this.make,
        model: model ?? this.model,
        year: year ?? this.year,
        color: color ?? this.color,
        licensePlate: licensePlate ?? this.licensePlate,
        carType: carType ?? this.carType,
        totalPassengerSeats: totalPassengerSeats ?? this.totalPassengerSeats,
        luggageCapacity: luggageCapacity,
        approvalStatus: approvalStatus ?? this.approvalStatus,
        rejectionReason: clearRejection ? null : (rejectionReason ?? this.rejectionReason),
        rcNumber: rcNumber ?? this.rcNumber,
        insuranceExpiry: insuranceExpiry ?? this.insuranceExpiry,
        pucExpiry: pucExpiry ?? this.pucExpiry,
        isDefault: isDefault ?? this.isDefault,
        amenities: amenities ?? this.amenities,
        disabledSeatIds: disabledSeatIds ?? this.disabledSeatIds,
      );
}

enum SeatStatus { driver, available, selected, booked }

class SeatSlot {
  final String seatId;
  final String label;
  final int row;
  final int column;
  final SeatStatus status;

  const SeatSlot({
    required this.seatId,
    required this.label,
    required this.row,
    required this.column,
    required this.status,
  });
}

/// India Right-Hand-Drive seat layout (SRC-032 / QA-DEC-20261225-SEAT-RIGHT-001):
/// Driver (`D1`) sits on the RIGHT (`row: 0, column: 2`), Front Left Passenger (`P1`) sits on the LEFT (`row: 0, column: 0`).
List<SeatSlot> defaultSeatLayout({int totalPassengerSeats = 4, int bookedCount = 1}) {
  final slots = <SeatSlot>[
    const SeatSlot(seatId: 'D1', label: 'Driver', row: 0, column: 2, status: SeatStatus.driver),
  ];
  final count = totalPassengerSeats < 0 ? 0 : totalPassengerSeats;
  const presetCoords = [
    ('P1', 'Front Left', 0, 0),
    ('P2', 'Row 2 Left', 1, 0),
    ('P3', 'Row 2 Center', 1, 1),
    ('P4', 'Row 2 Right', 1, 2),
    ('P5', 'Row 3 Left', 2, 0),
    ('P6', 'Row 3 Center', 2, 1),
    ('P7', 'Row 3 Right', 2, 2),
  ];

  for (var i = 0; i < count; i++) {
    final (seatId, label, row, col) = i < presetCoords.length
        ? presetCoords[i]
        : ('P${i + 1}', 'Seat ${i + 1}', 2 + ((i - 4) ~/ 3), (i - 4) % 3);
    slots.add(SeatSlot(
      seatId: seatId,
      label: label,
      row: row,
      column: col,
      status: i < bookedCount ? SeatStatus.booked : SeatStatus.available,
    ));
  }
  return slots;
}

enum BookingMode {
  instant('Instant Confirmation', 'Passengers book immediately without waiting'),
  manual('Review Requests Manually', 'Approve or decline each booking request');

  final String label;
  final String subtitle;
  const BookingMode(this.label, this.subtitle);
}

enum DriverTripPhase {
  assigned('Assigned'),
  arrivedAtPickup('Arrived at Pickup'),
  tripStarted('Trip In Progress'),
  tripCompleted('Trip Completed');

  final String label;
  const DriverTripPhase(this.label);
}

class Ride {
  final String id;
  final String publisherId;
  final String assignedDriverId;
  final String? driverRejectionReason;
  final DriverTripPhase driverPhase;
  final UserProfile driver;
  final Vehicle vehicle;
  final LocationPoint origin;
  final LocationPoint destination;
  final List<LocationPoint> intermediateStops;
  final String departureDate;
  final String departureTime;
  final String arrivalTime;
  final String durationText;
  final int distanceKm;
  final double pricePerSeat;
  final int totalSeats;
  final int availableSeats;
  final List<SeatSlot> seats;
  final BookingMode bookingMode;
  final LuggageSize luggageSize;
  final TravelPreferences preferences;
  final String tripNote;
  final RideStatus status;
  final List<String> coTravelers;
  final bool isRecurring;
  final bool returnTripAvailable;

  Ride({
    required this.id,
    this.publisherId = '',
    String? assignedDriverId,
    this.driverRejectionReason,
    this.driverPhase = DriverTripPhase.assigned,
    required this.driver,
    required this.vehicle,
    required this.origin,
    required this.destination,
    this.intermediateStops = const [],
    required this.departureDate,
    required this.departureTime,
    required this.arrivalTime,
    required this.durationText,
    required this.distanceKm,
    required this.pricePerSeat,
    required this.totalSeats,
    required this.availableSeats,
    List<SeatSlot>? seats,
    this.bookingMode = BookingMode.instant,
    this.luggageSize = LuggageSize.medium,
    this.preferences = const TravelPreferences(),
    this.tripNote = '',
    this.status = RideStatus.published,
    this.coTravelers = const [],
    this.isRecurring = false,
    this.returnTripAvailable = false,
  })  : assignedDriverId = assignedDriverId ?? driver.id,
        seats = seats ?? defaultSeatLayout(totalPassengerSeats: totalSeats, bookedCount: totalSeats - availableSeats);

  Ride copyWith({
    String? assignedDriverId,
    UserProfile? driver,
    Vehicle? vehicle,
    String? driverRejectionReason,
    bool clearRejection = false,
    DriverTripPhase? driverPhase,
    String? departureDate,
    String? departureTime,
    double? pricePerSeat,
    int? totalSeats,
    int? availableSeats,
    List<SeatSlot>? seats,
    BookingMode? bookingMode,
    String? tripNote,
    RideStatus? status,
  }) {
    return Ride(
      id: id,
      publisherId: publisherId,
      assignedDriverId: assignedDriverId ?? this.assignedDriverId,
      driverRejectionReason: clearRejection ? null : (driverRejectionReason ?? this.driverRejectionReason),
      driverPhase: driverPhase ?? this.driverPhase,
      driver: driver ?? this.driver,
      vehicle: vehicle ?? this.vehicle,
      origin: origin,
      destination: destination,
      intermediateStops: intermediateStops,
      departureDate: departureDate ?? this.departureDate,
      departureTime: departureTime ?? this.departureTime,
      arrivalTime: arrivalTime,
      durationText: durationText,
      distanceKm: distanceKm,
      pricePerSeat: pricePerSeat ?? this.pricePerSeat,
      totalSeats: totalSeats ?? this.totalSeats,
      availableSeats: availableSeats ?? this.availableSeats,
      seats: seats ?? this.seats,
      bookingMode: bookingMode ?? this.bookingMode,
      luggageSize: luggageSize,
      preferences: preferences,
      tripNote: tripNote ?? this.tripNote,
      status: status ?? this.status,
      coTravelers: coTravelers,
      isRecurring: isRecurring,
      returnTripAvailable: returnTripAvailable,
    );
  }
}

enum TimePreference {
  morning('Morning'),
  afternoon('Afternoon'),
  evening('Evening');

  final String label;
  const TimePreference(this.label);
}

enum SortOption {
  cheapest('Cheapest', 'Lowest price per seat first'),
  earliest('Earliest', 'Departing soonest first'),
  highestRating('Best rating', 'Top-rated drivers first'),
  shortestRoute('Direct route', 'Fastest travel duration first');

  final String label;
  final String description;
  const SortOption(this.label, this.description);
}

class SearchFilter {
  final double minPrice;
  final double maxPrice;
  final bool verifiedDriversOnly;
  final LuggageSize? luggageSize;
  final Set<CarType> carTypes;

  const SearchFilter({
    this.minPrice = 0,
    this.maxPrice = 100000,
    this.verifiedDriversOnly = false,
    this.luggageSize,
    this.carTypes = const {},
  });

  SearchFilter copyWith({
    double? minPrice,
    double? maxPrice,
    bool? verifiedDriversOnly,
    LuggageSize? luggageSize,
    bool clearLuggage = false,
    Set<CarType>? carTypes,
  }) {
    return SearchFilter(
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      verifiedDriversOnly: verifiedDriversOnly ?? this.verifiedDriversOnly,
      luggageSize: clearLuggage ? null : (luggageSize ?? this.luggageSize),
      carTypes: carTypes ?? this.carTypes,
    );
  }
}

class SearchQuery {
  final LocationPoint? origin;
  final LocationPoint? destination;
  final String date;
  final TimePreference? timePreference;
  final int passengerCount;
  final bool infantSeat;
  final bool extraLuggage;
  final SortOption sortOption;
  final SearchFilter filter;

  const SearchQuery({
    this.origin,
    this.destination,
    this.date = '',
    this.timePreference,
    this.passengerCount = 1,
    this.infantSeat = false,
    this.extraLuggage = true,
    this.sortOption = SortOption.cheapest,
    this.filter = const SearchFilter(),
  });

  SearchQuery copyWith({
    LocationPoint? origin,
    bool clearOrigin = false,
    LocationPoint? destination,
    bool clearDestination = false,
    String? date,
    TimePreference? timePreference,
    bool clearTimePreference = false,
    int? passengerCount,
    bool? infantSeat,
    bool? extraLuggage,
    SortOption? sortOption,
    SearchFilter? filter,
  }) {
    return SearchQuery(
      origin: clearOrigin ? null : (origin ?? this.origin),
      destination: clearDestination ? null : (destination ?? this.destination),
      date: date ?? this.date,
      timePreference: clearTimePreference ? null : (timePreference ?? this.timePreference),
      passengerCount: passengerCount ?? this.passengerCount,
      infantSeat: infantSeat ?? this.infantSeat,
      extraLuggage: extraLuggage ?? this.extraLuggage,
      sortOption: sortOption ?? this.sortOption,
      filter: filter ?? this.filter,
    );
  }
}

class PublishRideDraft {
  final LocationPoint origin;
  final String intermediateStop;
  final LocationPoint destination;
  final String date;
  final String departureTime;
  final bool isRecurring;
  final bool returnTripAvailable;
  final int seatsAvailable;
  final double pricePerSeat;
  final String selectedVehicleId;
  final String selectedDriverId;
  final TravelPreferences preferences;
  final BookingMode bookingMode;
  final String tripNote;
  final List<String> disabledSeatIds;

  const PublishRideDraft({
    this.origin = const LocationPoint(
      name: 'Bandra Kurla Complex',
      address: 'BKC Main Rd, Bandra East, Mumbai, MH',
      city: 'Mumbai',
      latitude: 19.0653,
      longitude: 72.8687,
    ),
    this.intermediateStop = 'Lonavala Expressway Exit',
    this.destination = const LocationPoint(
      name: 'Shivajinagar Hub',
      address: 'JM Road, Shivajinagar, Pune, MH',
      city: 'Pune',
      latitude: 18.5308,
      longitude: 73.8475,
    ),
    this.date = '',
    this.departureTime = '08:30 AM',
    this.isRecurring = false,
    this.returnTripAvailable = false,
    this.seatsAvailable = 3,
    this.pricePerSeat = 500,
    this.selectedVehicleId = '',
    this.selectedDriverId = '',
    this.preferences = const TravelPreferences(),
    this.bookingMode = BookingMode.instant,
    this.tripNote = '',
    this.disabledSeatIds = const [],
  });

  PublishRideDraft copyWith({
    LocationPoint? origin,
    String? intermediateStop,
    LocationPoint? destination,
    String? date,
    String? departureTime,
    bool? isRecurring,
    bool? returnTripAvailable,
    int? seatsAvailable,
    double? pricePerSeat,
    String? selectedVehicleId,
    String? selectedDriverId,
    TravelPreferences? preferences,
    BookingMode? bookingMode,
    String? tripNote,
    List<String>? disabledSeatIds,
  }) {
    return PublishRideDraft(
      origin: origin ?? this.origin,
      intermediateStop: intermediateStop ?? this.intermediateStop,
      destination: destination ?? this.destination,
      date: date ?? this.date,
      departureTime: departureTime ?? this.departureTime,
      isRecurring: isRecurring ?? this.isRecurring,
      returnTripAvailable: returnTripAvailable ?? this.returnTripAvailable,
      seatsAvailable: seatsAvailable ?? this.seatsAvailable,
      pricePerSeat: pricePerSeat ?? this.pricePerSeat,
      selectedVehicleId: selectedVehicleId ?? this.selectedVehicleId,
      selectedDriverId: selectedDriverId ?? this.selectedDriverId,
      preferences: preferences ?? this.preferences,
      bookingMode: bookingMode ?? this.bookingMode,
      tripNote: tripNote ?? this.tripNote,
      disabledSeatIds: disabledSeatIds ?? this.disabledSeatIds,
    );
  }
}

class Booking {
  final String id;
  final String rideId;
  final Ride ride;
  final String passengerId;
  final String passengerName;
  final String passengerPhone;
  final double passengerRating;
  final List<String> seatIds;
  final String pickupNote;
  final String messageToDriver;
  final double seatPriceTotal;
  final double platformFee;
  final double discount;
  final double taxAmount;
  final double totalAmount;
  final BookingStatus status;
  final String boardingOtp;
  final String passCode;
  final String createdAt;
  final String? cancellationReason;
  final int? cancelledHoursBeforeDeparture;

  const Booking({
    required this.id,
    required this.rideId,
    required this.ride,
    required this.passengerId,
    required this.passengerName,
    required this.passengerPhone,
    this.passengerRating = 4.9,
    required this.seatIds,
    this.pickupNote = '',
    this.messageToDriver = '',
    required this.seatPriceTotal,
    required this.platformFee,
    this.discount = 0,
    this.taxAmount = 0,
    required this.totalAmount,
    this.status = BookingStatus.pendingPayment,
    this.boardingOtp = '4829',
    required this.passCode,
    this.createdAt = 'Dec 18, 2026 • 10:15 AM',
    this.cancellationReason,
    this.cancelledHoursBeforeDeparture,
  });

  Booking copyWith({
    Ride? ride,
    BookingStatus? status,
    String? boardingOtp,
    String? cancellationReason,
    int? cancelledHoursBeforeDeparture,
  }) =>
      Booking(
        id: id,
        rideId: rideId,
        ride: ride ?? this.ride,
        passengerId: passengerId,
        passengerName: passengerName,
        passengerPhone: passengerPhone,
        passengerRating: passengerRating,
        seatIds: seatIds,
        pickupNote: pickupNote,
        messageToDriver: messageToDriver,
        seatPriceTotal: seatPriceTotal,
        platformFee: platformFee,
        discount: discount,
        taxAmount: taxAmount,
        totalAmount: totalAmount,
        status: status ?? this.status,
        boardingOtp: boardingOtp ?? this.boardingOtp,
        passCode: passCode,
        createdAt: createdAt,
        cancellationReason: cancellationReason ?? this.cancellationReason,
        cancelledHoursBeforeDeparture: cancelledHoursBeforeDeparture ?? this.cancelledHoursBeforeDeparture,
      );
}

enum PaymentMethodType {
  upi('UPI / Razorpay', 'Instant zero-fee UPI checkout'),
  creditCard('Credit / Debit Cards', 'Visa •••• 4242'),
  googlePay('Google Pay', 'Express pay with GPay UPI'),
  wallet('RideFlow Wallet', 'Balance: ₹2,500.00'),
  cash('Cash', 'Pay driver directly at boarding');

  final String label;
  final String subtitle;
  const PaymentMethodType(this.label, this.subtitle);
}

enum TransactionStatus {
  completed('Completed'),
  pending('Pending'),
  refunded('Refunded'),
  failed('Failed');

  final String label;
  const TransactionStatus(this.label);
}

enum TransactionType { payment, refund, payout }

class PaymentTransaction {
  final String id;
  final String bookingId;
  final String title;
  final String subtitle;
  final String date;
  final double amount;
  final PaymentMethodType paymentMethod;
  final TransactionStatus status;
  final TransactionType type;

  const PaymentTransaction({
    required this.id,
    required this.bookingId,
    required this.title,
    required this.subtitle,
    required this.date,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.type,
  });
}

class RefundStep {
  final String title;
  final String subtitle;
  final String timestamp;
  final bool isCompleted;

  const RefundStep({
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.isCompleted,
  });
}

class RefundDetail {
  final String transactionId;
  final String bookingId;
  final double originalFare;
  final double cancellationFee;
  final double refundAmount;
  final String policyTierLabel;
  final String paymentMethodLabel;
  final List<RefundStep> timeline;

  const RefundDetail({
    required this.transactionId,
    required this.bookingId,
    required this.originalFare,
    required this.cancellationFee,
    required this.refundAmount,
    this.policyTierLabel = '>24h prior (100% minus processor fee)',
    required this.paymentMethodLabel,
    required this.timeline,
  });
}

enum CancellationReason {
  changeOfPlans('Change of travel plans'),
  driverDelay('Driver schedule delay'),
  foundAnotherRide('Found an alternative ride'),
  emergency('Unexpected personal emergency');

  final String label;
  const CancellationReason(this.label);
}

class PaymentResult {
  final bool isSuccess;
  final String transactionId;
  final double amount;
  final PaymentMethodType method;
  final String timestamp;
  final String? errorMessage;

  const PaymentResult({
    required this.isSuccess,
    required this.transactionId,
    required this.amount,
    required this.method,
    required this.timestamp,
    this.errorMessage,
  });
}

class ChatThread {
  final String id;
  final String participantId;
  final String participantName;
  final String participantInitials;
  final String rideSummary;
  final String lastMessage;
  final String lastTimestamp;
  final int unreadCount;
  final bool isOnline;

  const ChatThread({
    required this.id,
    required this.participantId,
    required this.participantName,
    required this.participantInitials,
    required this.rideSummary,
    required this.lastMessage,
    required this.lastTimestamp,
    this.unreadCount = 0,
    this.isOnline = true,
  });

  ChatThread copyWith({String? lastMessage, String? lastTimestamp, int? unreadCount}) => ChatThread(
        id: id,
        participantId: participantId,
        participantName: participantName,
        participantInitials: participantInitials,
        rideSummary: rideSummary,
        lastMessage: lastMessage ?? this.lastMessage,
        lastTimestamp: lastTimestamp ?? this.lastTimestamp,
        unreadCount: unreadCount ?? this.unreadCount,
        isOnline: isOnline,
      );
}

class ChatMessage {
  final String id;
  final String threadId;
  final String senderId;
  final String content;
  final String timestamp;
  final bool isFromCurrentUser;

  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.content,
    required this.timestamp,
    required this.isFromCurrentUser,
  });
}

enum NotificationCategory { rideUpdate, bookingAlert, systemNotice }

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String timestamp;
  final NotificationCategory category;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.category,
    this.isRead = false,
  });

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        title: title,
        body: body,
        timestamp: timestamp,
        category: category,
        isRead: isRead ?? this.isRead,
      );
}

class RideAlert {
  final String id;
  final String originCity;
  final String destinationCity;
  final String dateLabel;
  final double maxPrice;
  final bool isActive;

  const RideAlert({
    required this.id,
    required this.originCity,
    required this.destinationCity,
    required this.dateLabel,
    required this.maxPrice,
    this.isActive = true,
  });

  RideAlert copyWith({bool? isActive}) => RideAlert(
        id: id,
        originCity: originCity,
        destinationCity: destinationCity,
        dateLabel: dateLabel,
        maxPrice: maxPrice,
        isActive: isActive ?? this.isActive,
      );
}

class Review {
  final String id;
  final String targetUserId;
  final String reviewerName;
  final String reviewerInitials;
  final int rating;
  final String dateLabel;
  final List<String> tags;
  final String comment;
  final String? privateNote;

  const Review({
    required this.id,
    required this.targetUserId,
    required this.reviewerName,
    required this.reviewerInitials,
    required this.rating,
    required this.dateLabel,
    required this.tags,
    required this.comment,
    this.privateNote,
  });
}

class EmergencyContact {
  final String id;
  final String name;
  final String relationship;
  final String phone;

  const EmergencyContact({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phone,
  });
}

enum ReportIssueType {
  safetyConcern('Safety Concern'),
  noShow('Driver or Passenger No-Show'),
  inappropriateBehavior('Inappropriate Behavior'),
  vehicleMismatch('Vehicle Did Not Match Listing'),
  overcharging('Extra Charges / Payment Issue'),
  mechanicalBreakdown('Mechanical Breakdown / Route Disruption');

  final String label;
  const ReportIssueType(this.label);
}

enum IncidentKind { sos, dispute, breakdown }

enum IncidentStatus { open, resolved }

/// Section 5: `safety_reports/{reportId}` (SOS, Dispute, Breakdown)
class SafetyReport {
  final String id;
  final String rideId;
  final String reportedByUserId;
  final UserRole targetRole;
  final IncidentKind incidentKind;
  final ReportIssueType issueType;
  final String rideReference;
  final String description;
  final String evidenceNote;
  final IncidentStatus status;
  final double latitude;
  final double longitude;
  final String createdAt;

  const SafetyReport({
    required this.id,
    this.rideId = 'ride_105',
    this.reportedByUserId = 'user_current',
    this.targetRole = UserRole.driver,
    this.incidentKind = IncidentKind.dispute,
    required this.issueType,
    required this.rideReference,
    required this.description,
    this.evidenceNote = '',
    this.status = IncidentStatus.open,
    this.latitude = 18.7557,
    this.longitude = 73.4091,
    required this.createdAt,
  });

  SafetyReport copyWith({IncidentStatus? status}) => SafetyReport(
        id: id,
        rideId: rideId,
        reportedByUserId: reportedByUserId,
        targetRole: targetRole,
        incidentKind: incidentKind,
        issueType: issueType,
        rideReference: rideReference,
        description: description,
        evidenceNote: evidenceNote,
        status: status ?? this.status,
        latitude: latitude,
        longitude: longitude,
        createdAt: createdAt,
      );
}

/// Section 5: `admin_audit_logs/{logId}`
class AdminAuditLog {
  final String logId;
  final String adminUserId;
  final String actionTaken;
  final String targetEntityId;
  final String reasonNote;
  final String timestamp;

  const AdminAuditLog({
    required this.logId,
    required this.adminUserId,
    required this.actionTaken,
    required this.targetEntityId,
    required this.reasonNote,
    required this.timestamp,
  });
}

/// Admin Stream 4: User & Role Permissions Management (Ban/Suspend, Moderator controls)
class ManagedAccount {
  final String accountId;
  final String name;
  final String email;
  final UserRole role;
  final bool isSuspended;
  final bool isModerator;

  const ManagedAccount({
    required this.accountId,
    required this.name,
    required this.email,
    required this.role,
    this.isSuspended = false,
    this.isModerator = false,
  });

  ManagedAccount copyWith({
    UserRole? role,
    bool? isSuspended,
    bool? isModerator,
  }) =>
      ManagedAccount(
        accountId: accountId,
        name: name,
        email: email,
        role: role ?? this.role,
        isSuspended: isSuspended ?? this.isSuspended,
        isModerator: isModerator ?? this.isModerator,
      );
}

/// Section 3.4 / Admin Stream 4: Commission, Base Rate & Surge Cap Rules Engine Config
/// (Global min/max fare bounds removed so Publishers set ride-appropriate fares per route.)
class PlatformConfig {
  final double platformCommissionPercent;
  final double gstPercent;
  final double baseRatePerKmInr;
  final double surgeCapMultiplier;
  final int fullRefundLeadHours;
  final int partialRefundLeadHours;
  /// Organiser-configurable advance booking horizon in calendar months (default 3; QA-DEC-20261225-HORIZON-001).
  final int maxAdvanceBookingMonths;

  const PlatformConfig({
    this.platformCommissionPercent = 10.0,
    this.gstPercent = 5.0,
    this.baseRatePerKmInr = 4.0,
    this.surgeCapMultiplier = 1.5,
    this.fullRefundLeadHours = 24,
    this.partialRefundLeadHours = 4,
    this.maxAdvanceBookingMonths = 3,
  });

  PlatformConfig copyWith({
    double? platformCommissionPercent,
    double? gstPercent,
    double? baseRatePerKmInr,
    double? surgeCapMultiplier,
    int? maxAdvanceBookingMonths,
  }) =>
      PlatformConfig(
        platformCommissionPercent: platformCommissionPercent ?? this.platformCommissionPercent,
        gstPercent: gstPercent ?? this.gstPercent,
        baseRatePerKmInr: baseRatePerKmInr ?? this.baseRatePerKmInr,
        surgeCapMultiplier: surgeCapMultiplier ?? this.surgeCapMultiplier,
        fullRefundLeadHours: fullRefundLeadHours,
        partialRefundLeadHours: partialRefundLeadHours,
        maxAdvanceBookingMonths: (maxAdvanceBookingMonths ?? this.maxAdvanceBookingMonths).clamp(1, 36),
      );
}

class FaqArticle {
  final String id;
  final String category;
  final String question;
  final String answer;

  const FaqArticle({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });
}

class DailyEarningPoint {
  final String label;
  final double amount;

  const DailyEarningPoint(this.label, this.amount);
}

class DriverEarningsSummary {
  final double totalEarnings;
  final double commissionDeducted;
  final double pendingPayout;
  final double growthPercent;
  final int activeRidesCount;
  final int pendingRequestsCount;
  final int upcomingRidesCount;
  final double averageRating;
  final List<DailyEarningPoint> chartPoints;

  const DriverEarningsSummary({
    required this.totalEarnings,
    this.commissionDeducted = 1845.0,
    this.pendingPayout = 3250.0,
    required this.growthPercent,
    required this.activeRidesCount,
    required this.pendingRequestsCount,
    required this.upcomingRidesCount,
    required this.averageRating,
    required this.chartPoints,
  });

  DriverEarningsSummary copyWith({
    double? totalEarnings,
    double? commissionDeducted,
    double? pendingPayout,
    int? activeRidesCount,
    int? upcomingRidesCount,
  }) {
    return DriverEarningsSummary(
      totalEarnings: totalEarnings ?? this.totalEarnings,
      commissionDeducted: commissionDeducted ?? this.commissionDeducted,
      pendingPayout: pendingPayout ?? this.pendingPayout,
      growthPercent: growthPercent,
      activeRidesCount: activeRidesCount ?? this.activeRidesCount,
      pendingRequestsCount: pendingRequestsCount,
      upcomingRidesCount: upcomingRidesCount ?? this.upcomingRidesCount,
      averageRating: averageRating,
      chartPoints: chartPoints,
    );
  }
}

@immutable
class FareBreakdown {
  final double seatSubtotal;
  final double platformFee;
  final double promoDiscount;
  final double taxAmount;
  final double totalAmount;

  const FareBreakdown({
    required this.seatSubtotal,
    required this.platformFee,
    required this.promoDiscount,
    required this.taxAmount,
    required this.totalAmount,
  });
}
