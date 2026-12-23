import 'package:cloud_firestore/cloud_firestore.dart';

/// Top-level Firestore collection names used across the RideFlow 4-role platform.
abstract final class FirestoreCollections {
  static const String users = 'users';
  static const String drivers = 'drivers';
  static const String vehicles = 'vehicles';
  static const String rides = 'rides';
  static const String manifestSubcollection = 'manifest';
  static const String bookings = 'bookings';
  static const String payments = 'payments';
  static const String safetyReports = 'safety_reports';
  static const String adminAuditLogs = 'admin_audit_logs';
}

/// Encrypted Firebase Storage reference persisted in Firestore.
/// Deliberately omits public download URLs so sensitive documents can only be
/// fetched and decrypted by authorized Admins via Firebase Storage SDK + AES-256-GCM.
class EncryptedDocumentRef {
  final String storagePath;
  final String ivBase64;
  final String macBase64;
  final String algorithm;
  final int keyVersion;
  final String contentType;
  final String originalFileName;
  final int encryptedSizeBytes;
  final DateTime uploadedAt;

  const EncryptedDocumentRef({
    required this.storagePath,
    required this.ivBase64,
    required this.macBase64,
    this.algorithm = 'AES-256-GCM',
    this.keyVersion = 1,
    this.contentType = 'image/jpeg',
    required this.originalFileName,
    required this.encryptedSizeBytes,
    required this.uploadedAt,
  });

  Map<String, dynamic> toMap() => {
        'storagePath': storagePath,
        'ivBase64': ivBase64,
        'macBase64': macBase64,
        'algorithm': algorithm,
        'keyVersion': keyVersion,
        'contentType': contentType,
        'originalFileName': originalFileName,
        'encryptedSizeBytes': encryptedSizeBytes,
        'uploadedAt': uploadedAt.toUtc().toIso8601String(),
      };

  factory EncryptedDocumentRef.fromMap(Map<String, dynamic> map) {
    return EncryptedDocumentRef(
      storagePath: (map['storagePath'] ?? '') as String,
      ivBase64: (map['ivBase64'] ?? '') as String,
      macBase64: (map['macBase64'] ?? '') as String,
      algorithm: (map['algorithm'] ?? 'AES-256-GCM') as String,
      keyVersion: (map['keyVersion'] as num?)?.toInt() ?? 1,
      contentType: (map['contentType'] ?? 'application/octet-stream') as String,
      originalFileName: (map['originalFileName'] ?? '') as String,
      encryptedSizeBytes: (map['encryptedSizeBytes'] as num?)?.toInt() ?? 0,
      uploadedAt: _parseDateTime(map['uploadedAt']) ?? DateTime.now().toUtc(),
    );
  }
}

/// `users/{userId}`
class FirestoreUserDoc {
  final String userId;
  final String fullName;
  final String phone;
  final String email;
  /// `"passenger" | "driver" | "publisher" | "admin"`
  final String role;
  final DateTime createdAt;
  final bool isActive;
  final String? fcmToken;

  const FirestoreUserDoc({
    required this.userId,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.role,
    required this.createdAt,
    this.isActive = true,
    this.fcmToken,
  });

  Map<String, dynamic> toFirestore({bool useServerTimestamp = false}) => {
        'fullName': fullName,
        'phone': phone,
        'email': email,
        'role': role,
        'createdAt': useServerTimestamp ? FieldValue.serverTimestamp() : Timestamp.fromDate(createdAt.toUtc()),
        'isActive': isActive,
        if (fcmToken != null) 'fcmToken': fcmToken,
      };

  factory FirestoreUserDoc.fromFirestore(Map<String, dynamic> data, String id) {
    return FirestoreUserDoc(
      userId: id,
      fullName: (data['fullName'] ?? '') as String,
      phone: (data['phone'] ?? '') as String,
      email: (data['email'] ?? '') as String,
      role: (data['role'] ?? 'passenger') as String,
      createdAt: _parseDateTime(data['createdAt']) ?? DateTime.now().toUtc(),
      isActive: (data['isActive'] ?? true) as bool,
      fcmToken: data['fcmToken'] as String?,
    );
  }
}

/// `drivers/{driverId}`
class FirestoreDriverDoc {
  final String driverId;
  final String licenseNumber;
  final DateTime licenseExpiryDate;
  /// `"pending_verification" | "approved" | "rejected" | "suspended"`
  final String approvalStatus;
  final String assignedPublisherId;
  final bool isShiftActive;
  final double lat;
  final double lng;
  final String? rejectionReason;
  final Map<String, EncryptedDocumentRef> encryptedDocuments;

  const FirestoreDriverDoc({
    required this.driverId,
    required this.licenseNumber,
    required this.licenseExpiryDate,
    this.approvalStatus = 'pending_verification',
    required this.assignedPublisherId,
    this.isShiftActive = false,
    this.lat = 0.0,
    this.lng = 0.0,
    this.rejectionReason,
    this.encryptedDocuments = const {},
  });

  Map<String, dynamic> toFirestore() => {
        'licenseNumber': licenseNumber,
        'licenseExpiryDate': Timestamp.fromDate(licenseExpiryDate.toUtc()),
        'approvalStatus': approvalStatus,
        'assignedPublisherId': assignedPublisherId,
        'isShiftActive': isShiftActive,
        'currentLocation': {'lat': lat, 'lng': lng},
        if (rejectionReason != null) 'rejectionReason': rejectionReason,
        'encryptedDocuments': encryptedDocuments.map((k, v) => MapEntry(k, v.toMap())),
      };

  factory FirestoreDriverDoc.fromFirestore(Map<String, dynamic> data, String id) {
    final loc = (data['currentLocation'] as Map<String, dynamic>?) ?? const {};
    final docsRaw = (data['encryptedDocuments'] as Map<String, dynamic>?) ?? const {};
    return FirestoreDriverDoc(
      driverId: id,
      licenseNumber: (data['licenseNumber'] ?? '') as String,
      licenseExpiryDate: _parseDateTime(data['licenseExpiryDate']) ?? DateTime.now().toUtc(),
      approvalStatus: (data['approvalStatus'] ?? 'pending_verification') as String,
      assignedPublisherId: (data['assignedPublisherId'] ?? '') as String,
      isShiftActive: (data['isShiftActive'] ?? false) as bool,
      lat: (loc['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (loc['lng'] as num?)?.toDouble() ?? 0.0,
      rejectionReason: data['rejectionReason'] as String?,
      encryptedDocuments: docsRaw.map(
        (k, v) => MapEntry(k, EncryptedDocumentRef.fromMap(Map<String, dynamic>.from(v as Map))),
      ),
    );
  }
}

/// `vehicles/{vehicleId}`
class FirestoreVehicleDoc {
  final String vehicleId;
  final String publisherId;
  final String make;
  final String model;
  final String plateNumber;
  final int totalSeats;
  /// `"pending_approval" | "approved" | "rejected" | "inactive"`
  final String approvalStatus;
  final String? rejectionReason;
  final String insuranceExpiry;
  final String pucExpiry;
  final String? rcNumber;
  final Map<String, EncryptedDocumentRef> encryptedDocuments;

  const FirestoreVehicleDoc({
    required this.vehicleId,
    required this.publisherId,
    required this.make,
    required this.model,
    required this.plateNumber,
    required this.totalSeats,
    this.approvalStatus = 'pending_approval',
    this.rejectionReason,
    required this.insuranceExpiry,
    required this.pucExpiry,
    this.rcNumber,
    this.encryptedDocuments = const {},
  });

  Map<String, dynamic> toFirestore() => {
        'publisherId': publisherId,
        'make': make,
        'model': model,
        'plateNumber': plateNumber,
        'totalSeats': totalSeats,
        'approvalStatus': approvalStatus,
        'rejectionReason': rejectionReason,
        'metadata': {
          'insuranceExpiry': insuranceExpiry,
          'pucExpiry': pucExpiry,
          if (rcNumber != null) 'rcNumber': rcNumber,
        },
        'encryptedDocuments': encryptedDocuments.map((k, v) => MapEntry(k, v.toMap())),
      };

  factory FirestoreVehicleDoc.fromFirestore(Map<String, dynamic> data, String id) {
    final meta = (data['metadata'] as Map<String, dynamic>?) ?? const {};
    final docsRaw = (data['encryptedDocuments'] as Map<String, dynamic>?) ?? const {};
    return FirestoreVehicleDoc(
      vehicleId: id,
      publisherId: (data['publisherId'] ?? '') as String,
      make: (data['make'] ?? '') as String,
      model: (data['model'] ?? '') as String,
      plateNumber: (data['plateNumber'] ?? '') as String,
      totalSeats: (data['totalSeats'] as num?)?.toInt() ?? 4,
      approvalStatus: (data['approvalStatus'] ?? 'pending_approval') as String,
      rejectionReason: data['rejectionReason'] as String?,
      insuranceExpiry: (meta['insuranceExpiry'] ?? '') as String,
      pucExpiry: (meta['pucExpiry'] ?? '') as String,
      rcNumber: meta['rcNumber'] as String?,
      encryptedDocuments: docsRaw.map(
        (k, v) => MapEntry(k, EncryptedDocumentRef.fromMap(Map<String, dynamic>.from(v as Map))),
      ),
    );
  }
}

/// `rides/{rideId}`
class FirestoreRideDoc {
  final String rideId;
  final String publisherId;
  final String vehicleId;
  final String driverId;
  /// `"draft" | "awaiting_driver" | "published" | "arrived" | "ongoing" | "completed" | "cancelled"`
  final String tripStatus;
  final Map<String, dynamic> origin;
  final Map<String, dynamic> destination;
  final List<Map<String, dynamic>> waypoints;
  final Map<String, dynamic> pricing;
  final DateTime departureTime;
  final int availableSeats;
  final Map<String, dynamic>? liveLocation;

  const FirestoreRideDoc({
    required this.rideId,
    required this.publisherId,
    required this.vehicleId,
    required this.driverId,
    this.tripStatus = 'awaiting_driver',
    required this.origin,
    required this.destination,
    this.waypoints = const [],
    required this.pricing,
    required this.departureTime,
    required this.availableSeats,
    this.liveLocation,
  });

  Map<String, dynamic> toFirestore() => {
        'publisherId': publisherId,
        'vehicleId': vehicleId,
        'driverId': driverId,
        'tripStatus': tripStatus,
        'origin': origin,
        'destination': destination,
        'waypoints': waypoints,
        'pricing': pricing,
        'departureTime': Timestamp.fromDate(departureTime.toUtc()),
        'availableSeats': availableSeats,
        if (liveLocation != null) 'liveLocation': liveLocation,
      };

  factory FirestoreRideDoc.fromFirestore(Map<String, dynamic> data, String id) {
    final wpRaw = (data['waypoints'] as List?) ?? const [];
    return FirestoreRideDoc(
      rideId: id,
      publisherId: (data['publisherId'] ?? '') as String,
      vehicleId: (data['vehicleId'] ?? '') as String,
      driverId: (data['driverId'] ?? '') as String,
      tripStatus: (data['tripStatus'] ?? 'draft') as String,
      origin: Map<String, dynamic>.from((data['origin'] as Map?) ?? const {}),
      destination: Map<String, dynamic>.from((data['destination'] as Map?) ?? const {}),
      waypoints: wpRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      pricing: Map<String, dynamic>.from((data['pricing'] as Map?) ?? const {}),
      departureTime: _parseDateTime(data['departureTime']) ?? DateTime.now().toUtc(),
      availableSeats: (data['availableSeats'] as num?)?.toInt() ?? 0,
      liveLocation: data['liveLocation'] != null ? Map<String, dynamic>.from(data['liveLocation'] as Map) : null,
    );
  }
}

/// Subcollection `rides/{rideId}/manifest/{manifestId}`
class FirestoreManifestEntry {
  final String manifestId;
  final String bookingId;
  final String passengerId;
  final int pickupWaypointIndex;
  final int dropoffWaypointIndex;
  final String boardingOtp;
  final bool checkedInStatus;

  const FirestoreManifestEntry({
    required this.manifestId,
    required this.bookingId,
    required this.passengerId,
    this.pickupWaypointIndex = 0,
    this.dropoffWaypointIndex = 1,
    required this.boardingOtp,
    this.checkedInStatus = false,
  });

  Map<String, dynamic> toFirestore() => {
        'bookingId': bookingId,
        'passengerId': passengerId,
        'pickupWaypointIndex': pickupWaypointIndex,
        'dropoffWaypointIndex': dropoffWaypointIndex,
        'boardingOtp': boardingOtp,
        'checkedInStatus': checkedInStatus,
      };

  factory FirestoreManifestEntry.fromFirestore(Map<String, dynamic> data, String id) {
    return FirestoreManifestEntry(
      manifestId: id,
      bookingId: (data['bookingId'] ?? '') as String,
      passengerId: (data['passengerId'] ?? '') as String,
      pickupWaypointIndex: (data['pickupWaypointIndex'] as num?)?.toInt() ?? 0,
      dropoffWaypointIndex: (data['dropoffWaypointIndex'] as num?)?.toInt() ?? 1,
      boardingOtp: (data['boardingOtp'] ?? '') as String,
      checkedInStatus: (data['checkedInStatus'] ?? false) as bool,
    );
  }
}

/// `bookings/{bookingId}`
class FirestoreBookingDoc {
  final String bookingId;
  final String rideId;
  final String passengerId;
  final int seatCount;
  final double fareAmount;
  /// `"pending_payment" | "confirmed" | "checked_in" | "completed" | "cancelled_refund_requested" | "refund_processing" | "refunded"`
  final String bookingStatus;
  final String boardingOtp;
  final String? paymentId;
  final String? cancellationReason;

  const FirestoreBookingDoc({
    required this.bookingId,
    required this.rideId,
    required this.passengerId,
    required this.seatCount,
    required this.fareAmount,
    this.bookingStatus = 'pending_payment',
    required this.boardingOtp,
    this.paymentId,
    this.cancellationReason,
  });

  Map<String, dynamic> toFirestore() => {
        'rideId': rideId,
        'passengerId': passengerId,
        'seatCount': seatCount,
        'fareAmount': fareAmount,
        'bookingStatus': bookingStatus,
        'boardingOtp': boardingOtp,
        'paymentId': paymentId,
        'cancellationReason': cancellationReason,
      };

  factory FirestoreBookingDoc.fromFirestore(Map<String, dynamic> data, String id) {
    return FirestoreBookingDoc(
      bookingId: id,
      rideId: (data['rideId'] ?? '') as String,
      passengerId: (data['passengerId'] ?? '') as String,
      seatCount: (data['seatCount'] as num?)?.toInt() ?? 1,
      fareAmount: (data['fareAmount'] as num?)?.toDouble() ?? 0.0,
      bookingStatus: (data['bookingStatus'] ?? 'pending_payment') as String,
      boardingOtp: (data['boardingOtp'] ?? '') as String,
      paymentId: data['paymentId'] as String?,
      cancellationReason: data['cancellationReason'] as String?,
    );
  }
}

/// `payments/{paymentId}`
class FirestorePaymentDoc {
  final String paymentId;
  final String bookingId;
  final String gatewayTransactionId;
  final String gatewayType;
  final double amount;
  final String currency;
  final String payoutStatus;
  final double refundAmount;
  final String refundStatus;

  const FirestorePaymentDoc({
    required this.paymentId,
    required this.bookingId,
    required this.gatewayTransactionId,
    required this.gatewayType,
    required this.amount,
    this.currency = 'INR',
    this.payoutStatus = 'pending',
    this.refundAmount = 0.0,
    this.refundStatus = 'NONE',
  });

  Map<String, dynamic> toFirestore() => {
        'bookingId': bookingId,
        'gatewayTransactionId': gatewayTransactionId,
        'gatewayType': gatewayType,
        'amount': amount,
        'currency': currency,
        'payoutStatus': payoutStatus,
        'refundAmount': refundAmount,
        'refundStatus': refundStatus,
      };

  factory FirestorePaymentDoc.fromFirestore(Map<String, dynamic> data, String id) {
    return FirestorePaymentDoc(
      paymentId: id,
      bookingId: (data['bookingId'] ?? '') as String,
      gatewayTransactionId: (data['gatewayTransactionId'] ?? '') as String,
      gatewayType: (data['gatewayType'] ?? 'upi') as String,
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      currency: (data['currency'] ?? 'INR') as String,
      payoutStatus: (data['payoutStatus'] ?? 'pending') as String,
      refundAmount: (data['refundAmount'] as num?)?.toDouble() ?? 0.0,
      refundStatus: (data['refundStatus'] ?? 'NONE') as String,
    );
  }
}

/// `safety_reports/{reportId}`
class FirestoreSafetyReportDoc {
  final String reportId;
  final String rideId;
  final String reportedByUserId;
  final String targetRole;
  /// `"SOS" | "DISPUTE"`
  final String incidentType;
  /// `"OPEN" | "RESOLVED"`
  final String status;
  final Map<String, dynamic> telemetrySnapshot;

  const FirestoreSafetyReportDoc({
    required this.reportId,
    required this.rideId,
    required this.reportedByUserId,
    required this.targetRole,
    required this.incidentType,
    this.status = 'OPEN',
    required this.telemetrySnapshot,
  });

  Map<String, dynamic> toFirestore() => {
        'rideId': rideId,
        'reportedByUserId': reportedByUserId,
        'targetRole': targetRole,
        'incidentType': incidentType,
        'status': status,
        'telemetrySnapshot': telemetrySnapshot,
      };

  factory FirestoreSafetyReportDoc.fromFirestore(Map<String, dynamic> data, String id) {
    return FirestoreSafetyReportDoc(
      reportId: id,
      rideId: (data['rideId'] ?? '') as String,
      reportedByUserId: (data['reportedByUserId'] ?? '') as String,
      targetRole: (data['targetRole'] ?? 'driver') as String,
      incidentType: (data['incidentType'] ?? 'SOS') as String,
      status: (data['status'] ?? 'OPEN') as String,
      telemetrySnapshot: Map<String, dynamic>.from((data['telemetrySnapshot'] as Map?) ?? const {}),
    );
  }
}

/// `admin_audit_logs/{logId}`
class FirestoreAdminAuditLogDoc {
  final String logId;
  final String adminUserId;
  final String actionTaken;
  final String targetEntityId;
  final String reasonNote;
  final DateTime timestamp;

  const FirestoreAdminAuditLogDoc({
    required this.logId,
    required this.adminUserId,
    required this.actionTaken,
    required this.targetEntityId,
    required this.reasonNote,
    required this.timestamp,
  });

  Map<String, dynamic> toFirestore({bool useServerTimestamp = false}) => {
        'adminUserId': adminUserId,
        'actionTaken': actionTaken,
        'targetEntityId': targetEntityId,
        'reasonNote': reasonNote,
        'timestamp': useServerTimestamp ? FieldValue.serverTimestamp() : Timestamp.fromDate(timestamp.toUtc()),
      };

  factory FirestoreAdminAuditLogDoc.fromFirestore(Map<String, dynamic> data, String id) {
    return FirestoreAdminAuditLogDoc(
      logId: id,
      adminUserId: (data['adminUserId'] ?? '') as String,
      actionTaken: (data['actionTaken'] ?? '') as String,
      targetEntityId: (data['targetEntityId'] ?? '') as String,
      reasonNote: (data['reasonNote'] ?? '') as String,
      timestamp: _parseDateTime(data['timestamp']) ?? DateTime.now().toUtc(),
    );
  }
}

DateTime? _parseDateTime(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate().toUtc();
  if (raw is DateTime) return raw.toUtc();
  if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw)?.toUtc();
  return null;
}
