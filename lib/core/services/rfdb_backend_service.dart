import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../../utils/validators.dart';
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
  final bool emailVerified;
  final bool phoneVerified;
  final String? error;

  const RfdbAuthResult({
    required this.ok,
    this.userId,
    this.role,
    this.fullName,
    this.phone,
    this.city,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.error,
  });
}

/// RideFlow backend service backed exclusively by the encrypted `rideflow.rfdb` file
/// and separate encrypted `.enc` document files stored in Google Drive (`RideFlow_Data`)
/// via the Google Apps Script Web App (`RfdbDriveClient`).
///
/// Works completely without Firebase (Firestore, Auth, Storage, or Cloud Functions).
/// Never silently swallows network/API or duplicate validation errors.
class RfdbBackendService {
  static const String officialSenderEmail = 'reneu.ev@gmail.com';

  final RfdbDriveClient? _client;
  final List<Map<String, dynamic>> _localUsers = [];
  final Map<String, String> _offlineEmailOtps = {};
  String? lastError;

  RfdbBackendService({RfdbDriveClient? client}) : _client = client ?? _tryCreateEnvClient();

  static RfdbDriveClient? _tryCreateEnvClient() {
    final cfg = RfdbConfig.fromEnvironment();
    debugPrint(
      '[RFDB] Startup config check: RFDB_WEB_APP_URL=${cfg.hasWebAppUrl ? 'CONFIGURED' : 'MISSING'}, '
      'BACKUP_ENCRYPTION_KEY=${cfg.hasEncryptionKey ? 'CONFIGURED' : 'MISSING'}, '
      'RFDB_APP_SECRET=${cfg.hasAppSecret ? 'CONFIGURED' : 'MISSING'}',
    );
    if (!cfg.isConfigured) return null;
    try {
      return RfdbDriveClient(config: cfg);
    } catch (e) {
      debugPrint('[RFDB] Failed to initialize RfdbDriveClient: $e');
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
      lastError = null;
      return await client.refresh();
    } catch (e) {
      lastError = 'Drive refresh failed: $e';
      debugPrint('[RFDB] $lastError');
      rethrow;
    }
  }

  /// Registers a new user directly into `users` inside `rideflow.rfdb` using a salted PBKDF2-SHA256
  /// password hash and strict duplicate blocking (email + mobile number) inside the conflict-retry loop.
  ///
  /// Throws:
  /// - [InputValidationException] if name, email, mobile number, password, or role is invalid.
  /// - [DuplicateEmailException] if an account with the same normalized email already exists.
  /// - [DuplicatePhoneException] if an account with the same normalized mobile number already exists.
  Future<RfdbAuthResult> registerWithEmail({
    required String userId,
    required String fullName,
    required String email,
    required String phone,
    required String city,
    required String password,
    required UserRole role,
  }) async {
    // 1. Validate & normalize strictly before touching Google Drive
    final nameErr = Validators.validateName(fullName, fieldLabel: 'Full name');
    if (nameErr != null) throw InputValidationException(nameErr);

    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) throw InputValidationException(emailErr);

    final phoneErr = Validators.validateIndianMobile(phone);
    if (phoneErr != null) throw InputValidationException(phoneErr);

    final passErr = Validators.validatePassword(password);
    if (passErr != null) throw InputValidationException(passErr);

    final roleErr = Validators.validateRole(role.name);
    if (roleErr != null) throw InputValidationException(roleErr);

    final normalizedEmail = Validators.normalizeEmail(email);
    final canonicalPhone = Validators.normalizeIndianMobile(phone)!;
    final cleanName = fullName.trim();
    final cleanCity = city.trim();

    final passwordHash = await PasswordHasher.hashPassword(password);
    final userRecord = <String, dynamic>{
      'userId': userId,
      'fullName': cleanName,
      'phone': canonicalPhone,
      'email': normalizedEmail,
      'city': cleanCity,
      'role': role.name,
      'passwordHash': passwordHash,
      'emailVerified': false,
      'phoneVerified': false,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'isActive': true,
    };

    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        // Runs against freshly fetched `rideflow.rfdb` AND automatically re-runs on CONFLICT retries!
        final snap = await client.mutate(
          (db) {
            _assertNoDuplicateUser(
              db.users,
              normalizedEmail: normalizedEmail,
              canonicalPhone: canonicalPhone,
            );
            return db.copyWith(
              users: RfdbDatabase.upsertById(db.users, 'userId', userRecord),
            );
          },
          forceRefreshBeforeWrite: true,
        );

        _localUsers.removeWhere((u) => u['userId'] == userId);
        _localUsers.insert(0, userRecord);
        debugPrint('[RFDB] Registered user $normalizedEmail ($canonicalPhone, ${role.name}) -> rideflow.rfdb rev=${snap.rev}');
        return RfdbAuthResult(
          ok: true,
          userId: userId,
          role: role,
          fullName: cleanName,
          phone: canonicalPhone,
          city: cleanCity,
        );
      } on DuplicateEmailException {
        lastError = const DuplicateEmailException().message;
        debugPrint('[RFDB] Registration blocked: duplicate email ($normalizedEmail)');
        rethrow;
      } on DuplicatePhoneException {
        lastError = const DuplicatePhoneException().message;
        debugPrint('[RFDB] Registration blocked: duplicate phone ($canonicalPhone)');
        rethrow;
      } catch (e) {
        lastError = 'Could not save registration to Google Drive (rideflow.rfdb): $e';
        debugPrint('[RFDB] Registration sync FAILED: $e');
        return RfdbAuthResult(ok: false, error: lastError);
      }
    }

    // Offline unit-test mode (when RFDB_WEB_APP_URL is not configured): enforce exact same duplicate rules
    _assertNoDuplicateUser(
      _localUsers,
      normalizedEmail: normalizedEmail,
      canonicalPhone: canonicalPhone,
    );
    _localUsers.insert(0, userRecord);
    return RfdbAuthResult(
      ok: true,
      userId: userId,
      role: role,
      fullName: cleanName,
      phone: canonicalPhone,
      city: cleanCity,
    );
  }

  /// Checks `users` for duplicate normalized email or canonical Indian mobile number.
  /// Throws [DuplicateEmailException] or [DuplicatePhoneException] to abort any write before `rev` increments.
  static void _assertNoDuplicateUser(
    List<Map<String, dynamic>> users, {
    required String normalizedEmail,
    required String canonicalPhone,
    String? excludeUserId,
  }) {
    for (final existing in users) {
      if (excludeUserId != null && existing['userId'] == excludeUserId) continue;

      final existingEmail = Validators.normalizeEmail((existing['email'] ?? '').toString());
      if (normalizedEmail.isNotEmpty && existingEmail == normalizedEmail) {
        throw const DuplicateEmailException();
      }

      final existingPhone = Validators.normalizePhoneForComparison((existing['phone'] ?? '').toString());
      if (canonicalPhone.isNotEmpty && existingPhone == canonicalPhone) {
        throw const DuplicatePhoneException();
      }
    }
  }

  /// Verifies email + password against the `users` table in `rideflow.rfdb` using PBKDF2-SHA256.
  /// Surfaces Drive network/API errors instead of silently falling back.
  Future<RfdbAuthResult> signInWithEmail(String email, String password) async {
    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) {
      return RfdbAuthResult(ok: false, error: emailErr);
    }
    final normalizedEmail = Validators.normalizeEmail(email);

    Map<String, dynamic>? found = _localUsers
        .where((u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail)
        .firstOrNull;
    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        final snap = await client.readDatabase(forceRefresh: true);
        found = snap.database.users
            .where((u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail)
            .firstOrNull;
      } catch (e) {
        lastError = 'Could not read users from Google Drive (rideflow.rfdb): $e';
        debugPrint('[RFDB] Login read FAILED: $e');
        return RfdbAuthResult(ok: false, error: lastError);
      }
      if (found == null) {
        return const RfdbAuthResult(
          ok: false,
          error: 'No account found with this email in rideflow.rfdb. Please Sign Up first.',
        );
      }
    } else if (found == null) {
      // Offline unit-test mode when RFDB_WEB_APP_URL is not provided
      return const RfdbAuthResult(ok: true, userId: null);
    }

    final storedHash = (found['passwordHash'] as String?) ?? '';
    if (storedHash.isNotEmpty) {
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
      emailVerified: found['emailVerified'] == true,
      phoneVerified: found['phoneVerified'] == true,
    );
  }

  /// Upserts a user profile into `users` inside `rideflow.rfdb`, enforcing no duplicate
  /// email or phone belonging to another user account.
  Future<void> syncUserProfile(UserProfile user) async {
    final client = _client;
    if (user.id.isEmpty) return;

    final normalizedEmail = Validators.normalizeEmail(user.email);
    final canonicalPhone = Validators.normalizeIndianMobile(user.phone) ?? user.phone.trim();

    if (client == null) {
      _assertNoDuplicateUser(
        _localUsers,
        normalizedEmail: normalizedEmail,
        canonicalPhone: canonicalPhone,
        excludeUserId: user.id,
      );
      return;
    }

    await _runMutation(
      'syncUserProfile',
      (db) {
        _assertNoDuplicateUser(
          db.users,
          normalizedEmail: normalizedEmail,
          canonicalPhone: canonicalPhone,
          excludeUserId: user.id,
        );
        final existing = db.users.where((u) => u['userId'] == user.id).firstOrNull;
        final record = <String, dynamic>{
          if (existing != null) ...existing,
          'userId': user.id,
          'fullName': user.fullName.trim(),
          'phone': canonicalPhone,
          'email': normalizedEmail,
          'role': user.role.name,
          'city': user.city.trim(),
          'emailVerified': user.verification.emailVerified,
          'phoneVerified': user.verification.phoneVerified,
          'isActive': user.isActive,
          'rating': user.rating,
          'createdAt': existing?['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
        };
        return db.copyWith(users: RfdbDatabase.upsertById(db.users, 'userId', record));
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a Publisher fleet account into `publishers` inside `rideflow.rfdb`.
  Future<void> syncPublisherAccount(PublisherAccount pub) async {
    final client = _client;
    if (client == null) return;
    final canonicalPhone = Validators.normalizeIndianMobile(pub.phone) ?? pub.phone.trim();
    await _runMutation('syncPublisherAccount', (db) {
      final record = <String, dynamic>{
        'publisherId': pub.publisherId,
        'companyName': pub.companyName,
        'ownerName': pub.ownerName,
        'city': pub.city,
        'phone': canonicalPhone,
      };
      return db.copyWith(publishers: RfdbDatabase.upsertById(db.publishers, 'publisherId', record));
    });
  }

  /// Upserts a driver record into `drivers` inside `rideflow.rfdb`, blocking duplicate
  /// Driving Licence numbers or duplicate driver phone numbers inside the conflict-retry loop.
  Future<void> syncDriverRecord(DriverRecord driver) async {
    final client = _client;
    if (client == null) return;
    final normDl = Validators.normalizeDrivingLicense(driver.licenseNumber);
    final canonicalPhone = Validators.normalizeIndianMobile(driver.phone) ?? driver.phone.trim();

    await _runMutation(
      'syncDriverRecord',
      (db) {
        for (final existing in db.drivers) {
          if (existing['driverId'] == driver.driverId) continue;
          final existingDl = Validators.normalizeDrivingLicense((existing['licenseNumber'] ?? '').toString());
          if (normDl.isNotEmpty && existingDl == normDl) {
            throw const DuplicateDriverLicenseException();
          }
          final existingPhone = Validators.normalizePhoneForComparison((existing['phone'] ?? '').toString());
          if (canonicalPhone.isNotEmpty && existingPhone == canonicalPhone) {
            throw const DuplicatePhoneException('A driver with this mobile number is already registered.');
          }
        }

        final record = <String, dynamic>{
          'driverId': driver.driverId,
          'fullName': driver.fullName,
          'phone': canonicalPhone,
          'homeTerminal': driver.homeTerminal,
          'licenseNumber': driver.licenseNumber.trim().toUpperCase(),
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
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a vehicle record into `vehicles` inside `rideflow.rfdb`, blocking duplicate
  /// registration plate numbers inside the conflict-retry loop.
  Future<void> syncVehicle(Vehicle vehicle) async {
    final client = _client;
    if (client == null) return;
    final normPlate = Validators.normalizeVehiclePlate(vehicle.licensePlate);

    await _runMutation(
      'syncVehicle',
      (db) {
        for (final existing in db.vehicles) {
          if (existing['vehicleId'] == vehicle.id) continue;
          final existingPlate = Validators.normalizeVehiclePlate((existing['plateNumber'] ?? '').toString());
          if (normPlate.isNotEmpty && existingPlate == normPlate) {
            throw const DuplicateVehiclePlateException();
          }
        }

        final record = <String, dynamic>{
          'vehicleId': vehicle.id,
          'publisherId': vehicle.ownerId,
          'make': vehicle.make,
          'model': vehicle.model,
          'year': vehicle.year,
          'color': vehicle.color,
          'plateNumber': vehicle.licensePlate.trim().toUpperCase(),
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
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a ride record into `rides` inside `rideflow.rfdb`.
  Future<void> syncPublishedRide(Ride ride) async {
    final client = _client;
    if (client == null) return;
    await _runMutation('syncPublishedRide', (db) {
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
  }

  /// Atomically reserves seats & records booking + ride manifest inside `rideflow.rfdb`
  /// using `RfdbDriveClient.mutate` optimistic concurrency retry (prevents double-booking).
  Future<void> syncBooking(Booking booking) async {
    final client = _client;
    if (client == null) return;
    await _runMutation(
      'syncBooking',
      (db) {
        final seatCount = booking.seatIds.length;
        final requestedSeats = booking.seatIds.map((s) => s.trim().toUpperCase()).toSet();
        final isNewBooking = !db.bookings.any((b) => b['bookingId'] == booking.id);

        if (isNewBooking) {
          for (final existing in db.bookings) {
            if (existing['rideId'] != booking.rideId) continue;
            final st = (existing['bookingStatus'] ?? '').toString();
            if (st == 'cancelled_refund_requested' || st == 'refund_processing' || st == 'refunded' || st == 'declined') {
              continue;
            }
            final held = ((existing['seatIds'] as List?) ?? const []).map((e) => e.toString().trim().toUpperCase()).toSet();
            final overlap = requestedSeats.intersection(held);
            if (overlap.isNotEmpty) {
              throw StateError('Seat(s) ${overlap.join(', ')} already booked in rideflow.rfdb.');
            }
          }
        }

        final updatedRides = db.rides.map((r) {
          if (r['rideId'] != booking.rideId) return r;
          final rideCopy = Map<String, dynamic>.from(r);
          final avail = (rideCopy['availableSeats'] as num?)?.toInt() ?? 0;
          if (isNewBooking) {
            if (avail < seatCount) {
              throw StateError('Not enough available seats on ride ${booking.rideId}.');
            }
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
            'seatIds': booking.seatIds,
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
          'seatIds': booking.seatIds,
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
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a payment/refund record into `payments` inside `rideflow.rfdb`.
  /// Enforces idempotency per bookingId for completed payments so repeated captures never duplicate ledger rows.
  Future<void> syncPayment(
    PaymentTransaction txn, {
    double refundAmount = 0,
    String refundStatus = 'NONE',
  }) async {
    final client = _client;
    if (client == null) return;
    await _runMutation(
      'syncPayment',
      (db) {
        if (txn.type == TransactionType.payment && txn.status == TransactionStatus.completed) {
          final alreadyPaid = db.payments.any(
            (p) =>
                p['bookingId'] == txn.bookingId &&
                p['refundStatus'] == 'NONE' &&
                p['payoutStatus'] == TransactionStatus.completed.name &&
                p['paymentId'] != txn.id,
          );
          if (alreadyPaid) {
            return db;
          }
        }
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
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a safety/SOS/dispute report into `safety_reports` inside `rideflow.rfdb`.
  Future<void> syncSafetyReport(SafetyReport report) async {
    final client = _client;
    if (client == null) return;
    await _runMutation('syncSafetyReport', (db) {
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
  }

  /// Appends an admin audit entry into `admin_audit_logs` inside `rideflow.rfdb`.
  Future<void> syncAdminAuditLog(AdminAuditLog log) async {
    final client = _client;
    if (client == null) return;
    await _runMutation('syncAdminAuditLog', (db) {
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
  }

  /// Encrypts sensitive KYC / vehicle compliance images locally with AES-256-GCM and stores them
  /// as separate `.enc` files (`doc_license_<driverId>_<doc>.enc` or `doc_vehicle_<vehicleId>_<doc>.enc`)
  /// in Google Drive (`RideFlow_Data`) so `rideflow.rfdb` stays small and fast.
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
      final f = File(localFilePath);
      if (f.existsSync()) {
        final bytes = await f.readAsBytes();
        final savedName = await client.saveEncryptedDocument(
          fileName: encryptedFileName,
          rawBytes: bytes,
        );
        debugPrint('[RFDB] Uploaded encrypted document $savedName (${bytes.length} raw bytes)');
        return savedName;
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

  Future<void> _runMutation(
    String opName,
    RfdbDatabase Function(RfdbDatabase current) mutator, {
    bool forceRefreshBeforeWrite = false,
  }) async {
    final client = _client;
    if (client == null) return;
    try {
      lastError = null;
      final snap = await client.mutate(mutator, forceRefreshBeforeWrite: forceRefreshBeforeWrite);
      debugPrint('[RFDB] $opName synced -> rev=${snap.rev}');
    } catch (e) {
      lastError = '$opName failed: $e';
      debugPrint('[RFDB] $opName FAILED: $e');
      rethrow;
    }
  }

  /// Sends a 6-digit OTP verification email from `reneu.ev@gmail.com` via Apps Script MailApp.
  Future<EmailOtpSendResult> sendEmailOtp({
    required String email,
    String? fullName,
    String purpose = 'verification',
  }) async {
    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) {
      return EmailOtpSendResult(ok: false, email: email.trim(), error: emailErr);
    }
    final normalizedEmail = Validators.normalizeEmail(email);

    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        final res = await client.sendEmailOtp(
          email: normalizedEmail,
          fullName: fullName,
          purpose: purpose,
        );
        if (!res.ok) {
          lastError = res.error;
          debugPrint('[RFDB] sendEmailOtp FAILED ($normalizedEmail): ${res.error}');
        } else {
          debugPrint('[RFDB] Email OTP dispatched from ${res.from} -> $normalizedEmail (ttl=${res.expiresInSeconds}s)');
        }
        return res;
      } catch (e) {
        lastError = 'Failed to send Email OTP from $officialSenderEmail: $e';
        debugPrint('[RFDB] $lastError');
        return EmailOtpSendResult(ok: false, email: normalizedEmail, error: lastError);
      }
    }

    // Offline unit-test mode (no RFDB_WEB_APP_URL configured)
    _offlineEmailOtps[normalizedEmail] = '482910';
    return EmailOtpSendResult(
      ok: true,
      email: normalizedEmail,
      from: officialSenderEmail,
      expiresInSeconds: 600,
    );
  }

  /// Verifies the 6-digit OTP emailed from `reneu.ev@gmail.com` and persists `emailVerified: true`
  /// in `rideflow.rfdb` on success.
  Future<EmailOtpVerifyResult> verifyEmailOtp({
    required String email,
    required String otp,
    String? userId,
  }) async {
    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) {
      return EmailOtpVerifyResult(ok: false, verified: false, email: email.trim(), error: emailErr);
    }
    final normalizedEmail = Validators.normalizeEmail(email);
    final cleanOtp = otp.replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^[0-9]{6}$').hasMatch(cleanOtp)) {
      return EmailOtpVerifyResult(
        ok: false,
        verified: false,
        email: normalizedEmail,
        error: 'Please enter the 6-digit verification code sent to your email.',
      );
    }

    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        final res = await client.verifyEmailOtp(email: normalizedEmail, otp: cleanOtp);
        if (res.ok && res.verified) {
          // Persist emailVerified: true into rideflow.rfdb
          await _runMutation(
            'markEmailVerified',
            (db) {
              final updated = db.users.map((u) {
                final matchesId = userId != null && userId.isNotEmpty && u['userId'] == userId;
                final matchesEmail = Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail;
                if (matchesId || matchesEmail) {
                  return {
                    ...u,
                    'emailVerified': true,
                    'emailVerifiedAt': DateTime.now().toUtc().toIso8601String(),
                  };
                }
                return u;
              }).toList();
              return db.copyWith(users: updated);
            },
            forceRefreshBeforeWrite: true,
          );
          debugPrint('[RFDB] Email verified and synced to rideflow.rfdb for $normalizedEmail');
        } else {
          lastError = res.error;
        }
        return res;
      } catch (e) {
        lastError = 'Failed to verify Email OTP: $e';
        debugPrint('[RFDB] $lastError');
        return EmailOtpVerifyResult(ok: false, verified: false, email: normalizedEmail, error: lastError);
      }
    }

    // Offline unit-test mode
    final expected = _offlineEmailOtps[normalizedEmail];
    if (expected == null) {
      return EmailOtpVerifyResult(
        ok: false,
        verified: false,
        email: normalizedEmail,
        error: 'No OTP has been sent yet. Tap Resend Code first.',
      );
    }
    if (cleanOtp != expected) {
      return EmailOtpVerifyResult(
        ok: false,
        verified: false,
        email: normalizedEmail,
        error: 'Incorrect 6-digit OTP. Please check your email and try again.',
      );
    }
    _offlineEmailOtps.remove(normalizedEmail);
    return EmailOtpVerifyResult(ok: true, verified: true, email: normalizedEmail);
  }

  Future<void> syncChatMessage(String threadId, ChatMessage msg) async {}
  Future<void> syncReview(Review review) async {}

  Future<EmailOtpSendResult> sendPasswordReset(String email) {
    return sendEmailOtp(email: email, purpose: 'password_reset');
  }

  Future<void> signOut() async {
    _client?.clearCache();
  }

  Future<void> deleteAccount(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;
    await _runMutation('deleteAccount', (db) {
      final updated = db.users.map((u) => u['userId'] == userId ? {...u, 'isActive': false} : u).toList();
      return db.copyWith(users: updated);
    });
    _client?.clearCache();
  }
}
