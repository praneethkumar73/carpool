import 'package:cloud_firestore/cloud_firestore.dart';

enum AccountStatus { active, suspended, blocked }

enum VerificationState { unverified, pending, verified, rejected }

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    this.photoUrl,
    this.aboutMe = '',
    this.gender,
    this.languages = const ['English', 'Hindi'],
    this.phoneVerified = false,
    this.emailVerified = false,
    this.idVerificationStatus = VerificationState.unverified,
    this.licenseVerificationStatus = VerificationState.unverified,
    this.accountStatus = AccountStatus.active,
    this.driverRating = 0.0,
    this.driverRatingCount = 0,
    this.passengerRating = 0.0,
    this.passengerRatingCount = 0,
    this.completedTripsAsDriver = 0,
    this.completedTripsAsPassenger = 0,
    this.blockedUserIds = const [],
    this.fcmTokens = const [],
    this.notificationPrefs = const {
      'bookingUpdates': true,
      'chatMessages': true,
      'rideAlerts': true,
      'promotions': false,
    },
    this.privacyPrefs = const {
      'showPhoneToBooked': true,
      'shareLiveLocationOnTrip': true,
    },
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String? photoUrl;
  final String aboutMe;
  final String? gender;
  final List<String> languages;
  final bool phoneVerified;
  final bool emailVerified;
  final VerificationState idVerificationStatus;
  final VerificationState licenseVerificationStatus;
  final AccountStatus accountStatus;
  final double driverRating;
  final int driverRatingCount;
  final double passengerRating;
  final int passengerRatingCount;
  final int completedTripsAsDriver;
  final int completedTripsAsPassenger;
  final List<String> blockedUserIds;
  final List<String> fcmTokens;
  final Map<String, bool> notificationPrefs;
  final Map<String, bool> privacyPrefs;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isVerifiedBadgeEligible =>
      phoneVerified &&
      (idVerificationStatus == VerificationState.verified ||
          licenseVerificationStatus == VerificationState.verified);

  bool get isDriverVerified =>
      phoneVerified &&
      idVerificationStatus == VerificationState.verified &&
      licenseVerificationStatus == VerificationState.verified;

  int get totalCompletedRides =>
      completedTripsAsDriver + completedTripsAsPassenger;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    return UserProfile(
      uid: uid,
      fullName: (map['fullName'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      photoUrl: map['photoUrl'] as String?,
      aboutMe: (map['aboutMe'] ?? '') as String,
      gender: map['gender'] as String?,
      languages: List<String>.from(map['languages'] ?? const ['English', 'Hindi']),
      phoneVerified: (map['phoneVerified'] ?? false) as bool,
      emailVerified: (map['emailVerified'] ?? false) as bool,
      idVerificationStatus: _parseVerification(map['idVerificationStatus']),
      licenseVerificationStatus: _parseVerification(map['licenseVerificationStatus']),
      accountStatus: _parseAccountStatus(map['accountStatus']),
      driverRating: (map['driverRating'] ?? 0.0).toDouble(),
      driverRatingCount: (map['driverRatingCount'] ?? 0) as int,
      passengerRating: (map['passengerRating'] ?? 0.0).toDouble(),
      passengerRatingCount: (map['passengerRatingCount'] ?? 0) as int,
      completedTripsAsDriver: (map['completedTripsAsDriver'] ?? 0) as int,
      completedTripsAsPassenger: (map['completedTripsAsPassenger'] ?? 0) as int,
      blockedUserIds: List<String>.from(map['blockedUserIds'] ?? const []),
      fcmTokens: List<String>.from(map['fcmTokens'] ?? const []),
      notificationPrefs: Map<String, bool>.from(
        map['notificationPrefs'] ??
            const {
              'bookingUpdates': true,
              'chatMessages': true,
              'rideAlerts': true,
              'promotions': false,
            },
      ),
      privacyPrefs: Map<String, bool>.from(
        map['privacyPrefs'] ??
            const {
              'showPhoneToBooked': true,
              'shareLiveLocationOnTrip': true,
            },
      ),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'photoUrl': photoUrl,
      'aboutMe': aboutMe,
      'gender': gender,
      'languages': languages,
      'phoneVerified': phoneVerified,
      'emailVerified': emailVerified,
      'idVerificationStatus': idVerificationStatus.name,
      'licenseVerificationStatus': licenseVerificationStatus.name,
      'accountStatus': accountStatus.name,
      'driverRating': driverRating,
      'driverRatingCount': driverRatingCount,
      'passengerRating': passengerRating,
      'passengerRatingCount': passengerRatingCount,
      'completedTripsAsDriver': completedTripsAsDriver,
      'completedTripsAsPassenger': completedTripsAsPassenger,
      'blockedUserIds': blockedUserIds,
      'fcmTokens': fcmTokens,
      'notificationPrefs': notificationPrefs,
      'privacyPrefs': privacyPrefs,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  UserProfile copyWith({
    String? fullName,
    String? email,
    String? phone,
    String? photoUrl,
    String? aboutMe,
    String? gender,
    List<String>? languages,
    bool? phoneVerified,
    bool? emailVerified,
    VerificationState? idVerificationStatus,
    VerificationState? licenseVerificationStatus,
    AccountStatus? accountStatus,
    List<String>? blockedUserIds,
    Map<String, bool>? notificationPrefs,
    Map<String, bool>? privacyPrefs,
  }) {
    return UserProfile(
      uid: uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      photoUrl: photoUrl ?? this.photoUrl,
      aboutMe: aboutMe ?? this.aboutMe,
      gender: gender ?? this.gender,
      languages: languages ?? this.languages,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      emailVerified: emailVerified ?? this.emailVerified,
      idVerificationStatus: idVerificationStatus ?? this.idVerificationStatus,
      licenseVerificationStatus: licenseVerificationStatus ?? this.licenseVerificationStatus,
      accountStatus: accountStatus ?? this.accountStatus,
      driverRating: driverRating,
      driverRatingCount: driverRatingCount,
      passengerRating: passengerRating,
      passengerRatingCount: passengerRatingCount,
      completedTripsAsDriver: completedTripsAsDriver,
      completedTripsAsPassenger: completedTripsAsPassenger,
      blockedUserIds: blockedUserIds ?? this.blockedUserIds,
      fcmTokens: fcmTokens,
      notificationPrefs: notificationPrefs ?? this.notificationPrefs,
      privacyPrefs: privacyPrefs ?? this.privacyPrefs,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  static VerificationState _parseVerification(dynamic raw) {
    return VerificationState.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => VerificationState.unverified,
    );
  }

  static AccountStatus _parseAccountStatus(dynamic raw) {
    return AccountStatus.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AccountStatus.active,
    );
  }
}
