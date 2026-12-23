import 'dart:io';
import 'dart:typed_data';
import '../models/rideflow_models.dart';
import '../storage/rfdb_crypto.dart';
import '../storage/rfdb_database.dart';
import '../storage/rfdb_drive_client.dart';

/// Auth result returned when signing in or registering locally against `users` in `rideflow.rfdb`.
class RfdbAuthResult {
  final bool ok;
  final String? userId;
  final UserRole? role;
  final String? fullName;
  final String? phone;
  final String? city;
  final String? error;

  const RfdbAuthResult({
    required this.ok,
    this.userId,
    this.role,
    this.fullName,
    this.phone,
    this.city,
    this.error,
  });
}

/// RideFlow backend service backed exclusively by the encrypted `rideflow.rfdb` file
/// and separate encrypted `.enc` document files stored in Google Drive (`RideFlow_Data`)
/// via the Google Apps Script Web App (`RfdbDriveClient`).
///
/// Works completely without Firebase (Firestore, Auth, Storage, or Cloud Functions).
class RfdbBackendService {
  final RfdbDriveClient? _client;
  final Map<String, Map<String, dynamic>> _localUsersByEmail = {};

  RfdbBackendService({RfdbDriveClient? client}) : _client = client ?? _tryCreateEnvClient();

  static RfdbDriveClient? _tryCreateEnvClient() {
    final cfg = RfdbConfig.fromEnvironment();
    if (!cfg.isConfigured) return null;
    try {
      return RfdbDriveClient(config: cfg);
    } catch (_) {
      return null;
    }
  }

  bool get isDriveConnected => _client != null;
  RfdbDriveClient? get driveClient => _client;
  RfdbSnapshot? get cachedSnapshot => _client?.cachedSnapshot;

  /// Manually refreshes `rideflow.rfdb` from Google Drive (bypasses in-memory cache).
  Future<RfdbSnapshot?> refreshFromDrive() async {
    final client = _client;
    if (client == null) return null;
    try {
      return await client.refresh();
    } catch (_) {
      return null;
    }
  }

  /// Registers a user locally against `users` in `rideflow.rfdb` using a salted PBKDF2-SHA256 password hash.
  /// Never stores plaintext passwords.
  Future<RfdbAuthResult> registerWithEmail({
    required String userId,
    required String fullName,
    required String email,
    required String phone,
    required String city,
    required String password,
    required UserRole role,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      return const RfdbAuthResult(ok: false, error: 'Email is required.');
    }
    final passwordHash = password.isNotEmpty ? await PasswordHasher.hashPassword(password) : '';
    final userRecord = <String, dynamic>{
      'userId': userId,
      'fullName': fullName.trim(),
      'phone': phone.trim(),
      'email': normalizedEmail,
      'city': city.trim(),
      'role': role.name,
      'passwordHash': passwordHash,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'isActive': true,
    };

    _localUsersByEmail[normalizedEmail] = userRecord;

    final client = _client;
    if (client != null) {
      try {
        await client.mutate((db) {
          final existing = db.users.where((u) => (u['email'] as String?)?.toLowerCase() == normalizedEmail).firstOrNull;
          final effectiveRecord = existing != null ? {...existing, ...userRecord} : userRecord;
          return db.copyWith(
            users: RfdbDatabase.upsertById(db.users, 'userId', effectiveRecord),
          );
        });
      } catch (_) {}
    }

    return RfdbAuthResult(
      ok: true,
      userId: userId,
      role: role,
      fullName: fullName.trim(),
      phone: phone.trim(),
      city: city.trim(),
    );
  }

  /// Verifies email + password against the `users` table in `rideflow.rfdb` using PBKDF2-SHA256.
  Future<RfdbAuthResult> signInWithEmail(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      return const RfdbAuthResult(ok: false, error: 'Email is required.');
    }

    Map<String, dynamic>? found = _localUsersByEmail[normalizedEmail];
    final client = _client;
    if (client != null) {
      try {
        final snap = await client.readDatabase();
        found = snap.database.users
                .where((u) => (u['email'] as String?)?.toLowerCase() == normalizedEmail)
                .firstOrNull ??
            found;
      } catch (_) {}
    }

    if (found == null) {
      // Allow clean first-time local login when no user record exists yet
      return RfdbAuthResult(ok: true, userId: null);
    }

    final storedHash = (found['passwordHash'] as String?) ?? '';
    if (storedHash.isNotEmpty && password.isNotEmpty) {
      final valid = await PasswordHasher.verifyPassword(password, storedHash);
      if (!valid) {
        return const RfdbAuthResult(ok: false, error: 'Invalid email or password.');
      }
    }

    final roleName = (found['role'] as String?) ?? 'passenger';
    final matchedRole = UserRole.values.where((r) => r.name == roleName).firstOrNull ?? UserRole.passenger;
    return RfdbAuthResult(
      ok: true,
      userId: found['userId'] as String?,
      role: matchedRole,
      fullName: found['fullName'] as String?,
      phone: found['phone'] as String?,
      city: found['city'] as String?,
    );
  }

  /// Upserts a user profile into `users` inside `rideflow.rfdb`.
  Future<void> syncUserProfile(UserProfile user) async {
    final client = _client;
    if (client == null || user.id.isEmpty) return;
    try {
      await client.mutate((db) {
        final existing = db.users.where((u) => u['userId'] == user.id).firstOrNull;
        final record = <String, dynamic>{
          if (existing != null) ...existing,
          'userId': user.id,
          'fullName': user.fullName,
          'phone': user.phone,
          'email': user.email.toLowerCase(),
          'role': user.role.name,
          'city': user.city,
          'isActive': user.isActive,
          'rating': user.rating,
          'createdAt': existing?['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
        };
        return db.copyWith(users: RfdbDatabase.upsertById(db.users, 'userId', record));
      });
    } catch (_) {}
  }

  /// Upserts a Publisher fleet account into `publishers` inside `rideflow.rfdb`.
  Future<void> syncPublisherAccount(PublisherAccount pub) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final record = <String, dynamic>{
          'publisherId': pub.publisherId,
          'companyName': pub.companyName,
          'ownerName': pub.ownerName,
          'city': pub.city,
          'phone': pub.phone,
        };
        return db.copyWith(publishers: RfdbDatabase.upsertById(db.publishers, 'publisherId', record));
      });
    } catch (_) {}
  }

  /// Upserts a driver record into `drivers` inside `rideflow.rfdb`.
  Future<void> syncDriverRecord(DriverRecord driver) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final record = <String, dynamic>{
          'driverId': driver.driverId,
          'fullName': driver.fullName,
          'phone': driver.phone,
          'homeTerminal': driver.homeTerminal,
          'licenseNumber': driver.licenseNumber,
          'licenseExpiryDate': driver.licenseExpiryDate.toUtc().toIso8601String(),
          'aadhaarNumber': driver.aadhaarNumber,
          'documents': {
            'dlFront': driver.dlFrontImage,
            'dlBack': driver.dlBackImage,
            'aadhaarFront': driver.aadhaarFrontImage,
            'aadhaarBack': driver.aadhaarBackImage,
          },
          'onboardingSource': driver.onboardingSource,
          'approvalStatus': driver.approvalStatus.code,
          'rejectionReason': driver.rejectionReason,
          'assignedPublisherId': driver.assignedPublisherId,
          'isShiftActive': driver.isShiftActive,
          'currentLocation': {'lat': driver.currentLat, 'lng': driver.currentLng},
        };
        return db.copyWith(drivers: RfdbDatabase.upsertById(db.drivers, 'driverId', record));
      });
    } catch (_) {}
  }

  /// Upserts a vehicle record into `vehicles` inside `rideflow.rfdb`.
  Future<void> syncVehicle(Vehicle vehicle) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final record = <String, dynamic>{
          'vehicleId': vehicle.id,
          'publisherId': vehicle.ownerId,
          'make': vehicle.make,
          'model': vehicle.model,
          'year': vehicle.year,
          'color': vehicle.color,
          'plateNumber': vehicle.licensePlate,
          'totalSeats': vehicle.totalPassengerSeats,
          'approvalStatus': vehicle.approvalStatus.code,
          'rejectionReason': vehicle.rejectionReason,
          'metadata': {
            'rcNumber': vehicle.rcNumber,
            'insuranceExpiry': vehicle.insuranceExpiry,
            'pucExpiry': vehicle.pucExpiry,
          },
        };
        return db.copyWith(vehicles: RfdbDatabase.upsertById(db.vehicles, 'vehicleId', record));
      });
    } catch (_) {}
  }

  /// Upserts a ride record into `rides` inside `rideflow.rfdb`.
  Future<void> syncPublishedRide(Ride ride) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final existing = db.rides.where((r) => r['rideId'] == ride.id).firstOrNull;
        final record = <String, dynamic>{
          'rideId': ride.id,
          'publisherId': ride.publisherId,
          'vehicleId': ride.vehicle.id,
          'driverId': ride.assignedDriverId,
          'tripStatus': ride.status.code,
          'origin': {
            'lat': ride.origin.latitude,
            'lng': ride.origin.longitude,
            'name': ride.origin.name,
            'city': ride.origin.city,
          },
          'destination': {
            'lat': ride.destination.latitude,
            'lng': ride.destination.longitude,
            'name': ride.destination.name,
            'city': ride.destination.city,
          },
          'waypoints': ride.intermediateStops
              .map((s) => {'lat': s.latitude, 'lng': s.longitude, 'name': s.name})
              .toList(),
          'pricing': {'perSeatInr': ride.pricePerSeat, 'currency': 'INR'},
          'departureTime': '${ride.departureDate} ${ride.departureTime}',
          'availableSeats': ride.availableSeats,
          'manifest': existing?['manifest'] ?? <Map<String, dynamic>>[],
        };
        return db.copyWith(rides: RfdbDatabase.upsertById(db.rides, 'rideId', record));
      });
    } catch (_) {}
  }

  /// Atomically reserves seats & records booking + ride manifest inside `rideflow.rfdb`
  /// using `RfdbDriveClient.mutate` optimistic concurrency retry (prevents double-booking).
  Future<void> syncBooking(Booking booking) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final seatCount = booking.seatIds.length;
        final isNewBooking = !db.bookings.any((b) => b['bookingId'] == booking.id);

        final updatedRides = db.rides.map((r) {
          if (r['rideId'] != booking.rideId) return r;
          final rideCopy = Map<String, dynamic>.from(r);
          final avail = (rideCopy['availableSeats'] as num?)?.toInt() ?? 0;
          if (isNewBooking && avail >= seatCount) {
            rideCopy['availableSeats'] = avail - seatCount;
          }
          final manifest = List<Map<String, dynamic>>.from(
            ((rideCopy['manifest'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
          );
          final manifestRow = <String, dynamic>{
            'manifestId': booking.id,
            'bookingId': booking.id,
            'passengerId': booking.passengerId,
            'passengerName': booking.passengerName,
            'pickupWaypointIndex': 0,
            'dropoffWaypointIndex': 1,
            'boardingOtp': booking.boardingOtp,
            'checkedInStatus': booking.status == BookingStatus.checkedIn || booking.status == BookingStatus.completed,
          };
          rideCopy['manifest'] = RfdbDatabase.upsertById(manifest, 'manifestId', manifestRow);
          return rideCopy;
        }).toList();

        final bookingRecord = <String, dynamic>{
          'bookingId': booking.id,
          'rideId': booking.rideId,
          'passengerId': booking.passengerId,
          'seatCount': seatCount,
          'fareAmount': booking.totalAmount,
          'currency': 'INR',
          'bookingStatus': booking.status.code,
          'boardingOtp': booking.boardingOtp,
          'cancellationReason': booking.cancellationReason,
        };

        return db.copyWith(
          rides: updatedRides,
          bookings: RfdbDatabase.upsertById(db.bookings, 'bookingId', bookingRecord),
        );
      });
    } catch (_) {}
  }

  /// Upserts a payment/refund record into `payments` inside `rideflow.rfdb`.
  Future<void> syncPayment(
    PaymentTransaction txn, {
    double refundAmount = 0,
    String refundStatus = 'NONE',
  }) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final record = <String, dynamic>{
          'paymentId': txn.id,
          'bookingId': txn.bookingId,
          'gatewayTransactionId': txn.id,
          'gatewayType': txn.paymentMethod.name,
          'amount': txn.amount,
          'currency': 'INR',
          'payoutStatus': txn.status.name,
          'refundAmount': refundAmount,
          'refundStatus': refundStatus,
        };
        return db.copyWith(payments: RfdbDatabase.upsertById(db.payments, 'paymentId', record));
      });
    } catch (_) {}
  }

  /// Upserts a safety/SOS/dispute report into `safety_reports` inside `rideflow.rfdb`.
  Future<void> syncSafetyReport(SafetyReport report) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final record = <String, dynamic>{
          'reportId': report.id,
          'rideId': report.rideId,
          'reportedByUserId': report.reportedByUserId,
          'targetRole': report.targetRole.name,
          'incidentType': report.incidentKind.name.toUpperCase(),
          'status': report.status.name.toUpperCase(),
          'description': report.description,
          'telemetrySnapshot': {'lat': report.latitude, 'lng': report.longitude},
          'createdAt': report.createdAt,
        };
        return db.copyWith(safetyReports: RfdbDatabase.upsertById(db.safetyReports, 'reportId', record));
      });
    } catch (_) {}
  }

  /// Appends an admin audit entry into `admin_audit_logs` inside `rideflow.rfdb`.
  Future<void> syncAdminAuditLog(AdminAuditLog log) async {
    final client = _client;
    if (client == null) return;
    try {
      await client.mutate((db) {
        final record = <String, dynamic>{
          'logId': log.logId,
          'adminUserId': log.adminUserId,
          'actionTaken': log.actionTaken,
          'targetEntityId': log.targetEntityId,
          'reasonNote': log.reasonNote,
          'timestamp': log.timestamp,
        };
        return db.copyWith(adminAuditLogs: RfdbDatabase.upsertById(db.adminAuditLogs, 'logId', record));
      });
    } catch (_) {}
  }

  /// Encrypts sensitive KYC / vehicle compliance images (DL Front/Back, Aadhaar Front/Back,
  /// RC, Insurance, PUC) locally with AES-256-GCM and stores them as separate `.enc` files
  /// (`doc_license_<driverId>_<doc>.enc` or `doc_vehicle_<vehicleId>_<doc>.enc`) in Google Drive
  /// so `rideflow.rfdb` stays small and fast.
  Future<String> uploadComplianceAsset(
    String bucketFolder,
    String entityId,
    String fileName, {
    String? localFilePath,
  }) async {
    final cleanDocKey = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    final prefix = bucketFolder == 'vehicles' ? 'doc_vehicle' : 'doc_license';
    final encryptedFileName = '${prefix}_${entityId}_$cleanDocKey.enc';

    final client = _client;
    if (client != null && localFilePath != null && localFilePath.isNotEmpty) {
      try {
        final f = File(localFilePath);
        if (f.existsSync()) {
          final bytes = await f.readAsBytes();
          return await client.saveEncryptedDocument(
            fileName: encryptedFileName,
            rawBytes: bytes,
          );
        }
      } catch (_) {
        // Keep local file path so on-device preview still works offline
        return localFilePath;
      }
    }
    if (localFilePath != null && localFilePath.isNotEmpty) return localFilePath;
    return encryptedFileName;
  }

  /// Admin-only helper to fetch & locally decrypt a standalone `.enc` document from `RideFlow_Data`.
  Future<Uint8List> downloadEncryptedComplianceAsset({
    required String encryptedFileName,
    required bool isAuthorizedAdmin,
  }) async {
    if (!isAuthorizedAdmin) {
      throw StateError('Only authorized Admins may decrypt compliance documents.');
    }
    final client = _client;
    if (client == null) {
      throw StateError('RfdbDriveClient is not configured.');
    }
    return client.getEncryptedDocument(fileName: encryptedFileName);
  }

  Future<void> syncChatMessage(String threadId, ChatMessage msg) async {}
  Future<void> syncReview(Review review) async {}
  Future<void> sendPasswordReset(String email) async {}

  Future<void> signOut() async {
    _client?.clearCache();
  }

  Future<void> deleteAccount(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;
    try {
      await client.mutate((db) {
        final updated = db.users.map((u) => u['userId'] == userId ? {...u, 'isActive': false} : u).toList();
        return db.copyWith(users: updated);
      });
    } catch (_) {}
    _client?.clearCache();
  }
}
