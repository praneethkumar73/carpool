import 'package:cloud_firestore/cloud_firestore.dart';

class VehicleModel {
  const VehicleModel({
    required this.id,
    required this.ownerId,
    required this.make,
    required this.model,
    required this.color,
    required this.year,
    required this.registrationNumber,
    required this.seatsCapacity,
    this.hasAc = true,
    this.photoUrls = const [],
    this.verified = false,
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String make;
  final String model;
  final String color;
  final int year;
  final String registrationNumber;
  final int seatsCapacity;
  final bool hasAc;
  final List<String> photoUrls;
  final bool verified;
  final DateTime? createdAt;

  String get displayName => '$make $model ($color)';

  String get maskedRegistration {
    final clean = registrationNumber.replaceAll(' ', '').toUpperCase();
    if (clean.length < 6) return clean;
    return '${clean.substring(0, 4)} •••• ${clean.substring(clean.length - 4)}';
  }

  factory VehicleModel.fromMap(String id, Map<String, dynamic> map) {
    return VehicleModel(
      id: id,
      ownerId: (map['ownerId'] ?? '') as String,
      make: (map['make'] ?? '') as String,
      model: (map['model'] ?? '') as String,
      color: (map['color'] ?? '') as String,
      year: (map['year'] ?? 2022) as int,
      registrationNumber: (map['registrationNumber'] ?? '') as String,
      seatsCapacity: (map['seatsCapacity'] ?? 4) as int,
      hasAc: (map['hasAc'] ?? true) as bool,
      photoUrls: List<String>.from(map['photoUrls'] ?? const []),
      verified: (map['verified'] ?? false) as bool,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'make': make,
      'model': model,
      'color': color,
      'year': year,
      'registrationNumber': registrationNumber.toUpperCase(),
      'seatsCapacity': seatsCapacity,
      'hasAc': hasAc,
      'photoUrls': photoUrls,
      'verified': verified,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
