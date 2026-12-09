import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_failure.dart';
import '../models/ride_model.dart';
import '../models/vehicle_model.dart';

enum RideSortOption { earliestDeparture, lowestPrice, shortestDuration, highestRating }

class RideSearchFilter {
  const RideSearchFilter({
    this.fromCity = '',
    this.toCity = '',
    this.travelDate,
    this.passengers = 1,
    this.maxPrice,
    this.minDriverRating = 0.0,
    this.instantBookingOnly = false,
    this.maxDetourMinutes,
    this.earliestHour,
    this.latestHour,
    this.sortBy = RideSortOption.earliestDeparture,
  });

  final String fromCity;
  final String toCity;
  final DateTime? travelDate;
  final int passengers;
  final int? maxPrice;
  final double minDriverRating;
  final bool instantBookingOnly;
  final int? maxDetourMinutes;
  final int? earliestHour;
  final int? latestHour;
  final RideSortOption sortBy;

  RideSearchFilter copyWith({
    String? fromCity,
    String? toCity,
    DateTime? travelDate,
    int? passengers,
    int? maxPrice,
    double? minDriverRating,
    bool? instantBookingOnly,
    int? maxDetourMinutes,
    int? earliestHour,
    int? latestHour,
    RideSortOption? sortBy,
  }) {
    return RideSearchFilter(
      fromCity: fromCity ?? this.fromCity,
      toCity: toCity ?? this.toCity,
      travelDate: travelDate ?? this.travelDate,
      passengers: passengers ?? this.passengers,
      maxPrice: maxPrice ?? this.maxPrice,
      minDriverRating: minDriverRating ?? this.minDriverRating,
      instantBookingOnly: instantBookingOnly ?? this.instantBookingOnly,
      maxDetourMinutes: maxDetourMinutes ?? this.maxDetourMinutes,
      earliestHour: earliestHour ?? this.earliestHour,
      latestHour: latestHour ?? this.latestHour,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

class RideRepository {
  RideRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions? _functionsOverride;\n  FirebaseFunctions get _functions => _functionsOverride ?? FirebaseFunctions.instance;

  Stream<List<RideModel>> watchUpcomingRides({int limit = 25}) {
    return _firestore
        .collection(FirestorePaths.rides)
        .where('status', isEqualTo: RideStatus.upcoming.name)
        .where('departureTime', isGreaterThanOrEqualTo: Timestamp.now())
        .orderBy('departureTime')
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => RideModel.fromMap(d.id, d.data()))
            .where((r) => r.availableSeats > 0)
            .toList());
  }

  Stream<RideModel?> watchRide(String rideId) {
    return _firestore
        .collection(FirestorePaths.rides)
        .doc(rideId)
        .snapshots()
        .map((doc) => doc.exists && doc.data() != null
            ? RideModel.fromMap(doc.id, doc.data()!)
            : null);
  }

  Stream<List<RideModel>> watchDriverRides(String driverId) {
    return _firestore
        .collection(FirestorePaths.rides)
        .where('driverId', isEqualTo: driverId)
        .orderBy('departureTime', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => RideModel.fromMap(d.id, d.data())).toList());
  }

  Future<List<RideModel>> searchRides(RideSearchFilter filter) async {
    Query<Map<String, dynamic>> query = _firestore
        .collection(FirestorePaths.rides)
        .where('status', isEqualTo: RideStatus.upcoming.name);

    final normFrom = filter.fromCity.trim().toLowerCase();
    final normTo = filter.toCity.trim().toLowerCase();

    if (normFrom.isNotEmpty) {
      query = query.where('routeCities', arrayContains: normFrom);
    }

    if (filter.travelDate != null) {
      final startOfDay = DateTime(
        filter.travelDate!.year,
        filter.travelDate!.month,
        filter.travelDate!.day,
      );
      final endOfDay = startOfDay.add(const Duration(days: 1));
      query = query
          .where('departureTime',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('departureTime', isLessThan: Timestamp.fromDate(endOfDay));
    } else {
      query = query.where('departureTime',
          isGreaterThanOrEqualTo: Timestamp.now());
    }

    final snap = await query.limit(100).get();
    var results =
        snap.docs.map((d) => RideModel.fromMap(d.id, d.data())).toList();

    // Client-side multi-criteria refinement (supports intermediate stop matching & composite filters)
    results = results.where((ride) {
      if (ride.availableSeats < filter.passengers) return false;
      if (normTo.isNotEmpty && !ride.searchableRouteCities.contains(normTo)) {
        return false;
      }
      if (normFrom.isNotEmpty && normTo.isNotEmpty) {
        final cities = ride.searchableRouteCities;
        final fromIdx = cities.indexOf(normFrom);
        final toIdx = cities.indexOf(normTo);
        if (fromIdx != -1 && toIdx != -1 && fromIdx == toIdx) return false;
      }
      if (filter.maxPrice != null && ride.pricePerSeat > filter.maxPrice!) {
        return false;
      }
      if (ride.driverRating > 0 &&
          ride.driverRating < filter.minDriverRating) {
        return false;
      }
      if (filter.instantBookingOnly && !ride.instantBooking) return false;
      if (filter.maxDetourMinutes != null &&
          ride.maxDetourMinutes > filter.maxDetourMinutes!) {
        return false;
      }
      if (filter.earliestHour != null &&
          ride.departureTime.hour < filter.earliestHour!) {
        return false;
      }
      if (filter.latestHour != null &&
          ride.departureTime.hour > filter.latestHour!) {
        return false;
      }
      return true;
    }).toList();

    switch (filter.sortBy) {
      case RideSortOption.lowestPrice:
        results.sort((a, b) => a.pricePerSeat.compareTo(b.pricePerSeat));
      case RideSortOption.shortestDuration:
        results.sort((a, b) =>
            a.estimatedDurationMinutes.compareTo(b.estimatedDurationMinutes));
      case RideSortOption.highestRating:
        results.sort((a, b) => b.driverRating.compareTo(a.driverRating));
      case RideSortOption.earliestDeparture:
        results.sort((a, b) => a.departureTime.compareTo(b.departureTime));
    }

    return results;
  }

  Future<String> publishRide(RideModel ride) async {
    try {
      final docRef = await _firestore
          .collection(FirestorePaths.rides)
          .add(ride.toCreateMap());
      return docRef.id;
    } on FirebaseException catch (e) {
      throw AppFailure(e.message ?? 'Failed to publish ride', code: e.code);
    }
  }

  Future<void> updateRideDetails({
    required String rideId,
    required Map<String, dynamic> updates,
  }) async {
    // Protected fields (availableSeats, driverId, driverVerified) are blocked by Firestore rules
    final forbidden = {'availableSeats', 'driverId', 'driverVerified'};
    final safe = Map<String, dynamic>.from(updates)
      ..removeWhere((k, _) => forbidden.contains(k));
    safe['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore
        .collection(FirestorePaths.rides)
        .doc(rideId)
        .update(safe);
  }

  Future<void> updateRideLifecycleStatus({
    required String rideId,
    required RideStatus newStatus,
  }) async {
    await _functions.httpsCallable('updateRideStatus').call({
      'rideId': rideId,
      'status': newStatus.name,
    });
  }

  Future<void> updateDriverLiveLocation({
    required String rideId,
    required double lat,
    required double lng,
  }) async {
    await _firestore.collection(FirestorePaths.rides).doc(rideId).update({
      'driverLiveLat': lat,
      'driverLiveLng': lng,
      'driverLocationUpdatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Vehicles
  Stream<List<VehicleModel>> watchUserVehicles(String uid) {
    return _firestore
        .collection(FirestorePaths.vehicles)
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => VehicleModel.fromMap(d.id, d.data())).toList());
  }

  Future<String> addVehicle(VehicleModel vehicle) async {
    final ref = await _firestore
        .collection(FirestorePaths.vehicles)
        .add(vehicle.toMap());
    return ref.id;
  }
}
