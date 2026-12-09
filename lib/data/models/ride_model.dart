import 'package:cloud_firestore/cloud_firestore.dart';

enum RideStatus { upcoming, active, completed, cancelled }

class GeoPointPlace {
  const GeoPointPlace({
    required this.name,
    required this.city,
    required this.address,
    required this.lat,
    required this.lng,
    this.placeId,
  });

  final String name;
  final String city;
  final String address;
  final double lat;
  final double lng;
  final String? placeId;

  String get cityNormalized => city.trim().toLowerCase();

  factory GeoPointPlace.fromMap(Map<String, dynamic> map) {
    return GeoPointPlace(
      name: (map['name'] ?? '') as String,
      city: (map['city'] ?? map['name'] ?? '') as String,
      address: (map['address'] ?? '') as String,
      lat: (map['lat'] ?? 0.0).toDouble(),
      lng: (map['lng'] ?? 0.0).toDouble(),
      placeId: map['placeId'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'city': city,
      'cityNormalized': cityNormalized,
      'address': address,
      'lat': lat,
      'lng': lng,
      'placeId': placeId,
    };
  }
}

class RidePreferences {
  const RidePreferences({
    this.luggageSize = 'Medium (1 cabin bag)',
    this.smokingAllowed = false,
    this.petsAllowed = false,
    this.musicAllowed = true,
    this.chatLevel = 'Friendly chat',
    this.acAvailable = true,
    this.womenOnly = false,
    this.maxTwoInBack = true,
  });

  final String luggageSize;
  final bool smokingAllowed;
  final bool petsAllowed;
  final bool musicAllowed;
  final String chatLevel;
  final bool acAvailable;
  final bool womenOnly;
  final bool maxTwoInBack;

  factory RidePreferences.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const RidePreferences();
    return RidePreferences(
      luggageSize: (map['luggageSize'] ?? 'Medium (1 cabin bag)') as String,
      smokingAllowed: (map['smokingAllowed'] ?? false) as bool,
      petsAllowed: (map['petsAllowed'] ?? false) as bool,
      musicAllowed: (map['musicAllowed'] ?? true) as bool,
      chatLevel: (map['chatLevel'] ?? 'Friendly chat') as String,
      acAvailable: (map['acAvailable'] ?? true) as bool,
      womenOnly: (map['womenOnly'] ?? false) as bool,
      maxTwoInBack: (map['maxTwoInBack'] ?? true) as bool,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'luggageSize': luggageSize,
      'smokingAllowed': smokingAllowed,
      'petsAllowed': petsAllowed,
      'musicAllowed': musicAllowed,
      'chatLevel': chatLevel,
      'acAvailable': acAvailable,
      'womenOnly': womenOnly,
      'maxTwoInBack': maxTwoInBack,
    };
  }
}

class RideModel {
  const RideModel({
    required this.id,
    required this.driverId,
    required this.driverName,
    this.driverPhotoUrl,
    this.driverRating = 0.0,
    this.driverVerified = false,
    required this.origin,
    required this.destination,
    this.stops = const [],
    required this.departureTime,
    required this.estimatedArrivalTime,
    required this.estimatedDurationMinutes,
    required this.distanceKm,
    required this.pricePerSeat,
    required this.totalSeats,
    required this.availableSeats,
    required this.vehicleId,
    required this.vehicleModel,
    required this.vehicleRegistrationMasked,
    this.vehiclePhotoUrls = const [],
    this.preferences = const RidePreferences(),
    this.description = '',
    this.instantBooking = true,
    this.maxDetourMinutes = 15,
    this.encodedPolyline = '',
    this.status = RideStatus.upcoming,
    this.driverLiveLat,
    this.driverLiveLng,
    this.driverLocationUpdatedAt,
    this.createdAt,
  });

  final String id;
  final String driverId;
  final String driverName;
  final String? driverPhotoUrl;
  final double driverRating;
  final bool driverVerified;
  final GeoPointPlace origin;
  final GeoPointPlace destination;
  final List<GeoPointPlace> stops;
  final DateTime departureTime;
  final DateTime estimatedArrivalTime;
  final int estimatedDurationMinutes;
  final double distanceKm;
  final int pricePerSeat;
  final int totalSeats;
  final int availableSeats;
  final String vehicleId;
  final String vehicleModel;
  final String vehicleRegistrationMasked;
  final List<String> vehiclePhotoUrls;
  final RidePreferences preferences;
  final String description;
  final bool instantBooking;
  final int maxDetourMinutes;
  final String encodedPolyline;
  final RideStatus status;
  final double? driverLiveLat;
  final double? driverLiveLng;
  final DateTime? driverLocationUpdatedAt;
  final DateTime? createdAt;

  List<String> get searchableRouteCities {
    final cities = <String>{
      origin.cityNormalized,
      destination.cityNormalized,
      ...stops.map((s) => s.cityNormalized),
    };
    return cities.where((c) => c.isNotEmpty).toList();
  }

  factory RideModel.fromMap(String id, Map<String, dynamic> map) {
    final dep = (map['departureTime'] as Timestamp?)?.toDate() ?? DateTime.now();
    final dur = (map['estimatedDurationMinutes'] ?? 120) as int;
    final arr = (map['estimatedArrivalTime'] as Timestamp?)?.toDate() ??
        dep.add(Duration(minutes: dur));

    return RideModel(
      id: id,
      driverId: (map['driverId'] ?? '') as String,
      driverName: (map['driverName'] ?? 'Driver') as String,
      driverPhotoUrl: map['driverPhotoUrl'] as String?,
      driverRating: (map['driverRating'] ?? 0.0).toDouble(),
      driverVerified: (map['driverVerified'] ?? false) as bool,
      origin: GeoPointPlace.fromMap(
        Map<String, dynamic>.from(map['origin'] ?? const {}),
      ),
      destination: GeoPointPlace.fromMap(
        Map<String, dynamic>.from(map['destination'] ?? const {}),
      ),
      stops: (map['stops'] as List<dynamic>? ?? const [])
          .map((e) => GeoPointPlace.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      departureTime: dep,
      estimatedArrivalTime: arr,
      estimatedDurationMinutes: dur,
      distanceKm: (map['distanceKm'] ?? 0.0).toDouble(),
      pricePerSeat: (map['pricePerSeat'] ?? 0) as int,
      totalSeats: (map['totalSeats'] ?? 3) as int,
      availableSeats: (map['availableSeats'] ?? 0) as int,
      vehicleId: (map['vehicleId'] ?? '') as String,
      vehicleModel: (map['vehicleModel'] ?? '') as String,
      vehicleRegistrationMasked: (map['vehicleRegistrationMasked'] ?? '') as String,
      vehiclePhotoUrls: List<String>.from(map['vehiclePhotoUrls'] ?? const []),
      preferences: RidePreferences.fromMap(
        map['preferences'] != null
            ? Map<String, dynamic>.from(map['preferences'])
            : null,
      ),
      description: (map['description'] ?? '') as String,
      instantBooking: (map['instantBooking'] ?? true) as bool,
      maxDetourMinutes: (map['maxDetourMinutes'] ?? 15) as int,
      encodedPolyline: (map['encodedPolyline'] ?? '') as String,
      status: RideStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => RideStatus.upcoming,
      ),
      driverLiveLat: (map['driverLiveLat'] as num?)?.toDouble(),
      driverLiveLng: (map['driverLiveLng'] as num?)?.toDouble(),
      driverLocationUpdatedAt:
          (map['driverLocationUpdatedAt'] as Timestamp?)?.toDate(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'driverId': driverId,
      'driverName': driverName,
      'driverPhotoUrl': driverPhotoUrl,
      'driverRating': driverRating,
      'driverVerified': driverVerified,
      'origin': origin.toMap(),
      'destination': destination.toMap(),
      'fromCity': origin.cityNormalized,
      'toCity': destination.cityNormalized,
      'routeCities': searchableRouteCities,
      'stops': stops.map((s) => s.toMap()).toList(),
      'departureTime': Timestamp.fromDate(departureTime),
      'estimatedArrivalTime': Timestamp.fromDate(estimatedArrivalTime),
      'estimatedDurationMinutes': estimatedDurationMinutes,
      'distanceKm': distanceKm,
      'pricePerSeat': pricePerSeat,
      'totalSeats': totalSeats,
      'availableSeats': availableSeats,
      'vehicleId': vehicleId,
      'vehicleModel': vehicleModel,
      'vehicleRegistrationMasked': vehicleRegistrationMasked,
      'vehiclePhotoUrls': vehiclePhotoUrls,
      'preferences': preferences.toMap(),
      'description': description,
      'instantBooking': instantBooking,
      'maxDetourMinutes': maxDetourMinutes,
      'encodedPolyline': encodedPolyline,
      'status': status.name,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
