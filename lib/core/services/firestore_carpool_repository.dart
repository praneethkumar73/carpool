import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/firestore_schema_models.dart';
import '../security/document_encryption_helper.dart';

/// Exception thrown when an atomic booking transaction cannot reserve seats.
class BookingConflictException implements Exception {
  final String message;
  const BookingConflictException(this.message);

  @override
  String toString() => 'BookingConflictException: $message';
}

/// Result returned by an atomic Firestore booking transaction.
class AtomicBookingResult {
  final FirestoreBookingDoc booking;
  final FirestoreManifestEntry manifestEntry;
  final int remainingSeats;

  const AtomicBookingResult({
    required this.booking,
    required this.manifestEntry,
    required this.remainingSeats,
  });
}

/// Secure Firestore + Firebase Storage + Cloud Functions repository for RideFlow's
/// 4-role architecture (Passenger, Driver, Publisher, Admin).
class FirestoreCarpoolRepository {
  static const String primaryAdminEmail = 'reneu.ev@gmail.com';

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;
  final DocumentEncryptionHelper? _encryptionHelper;

  FirestoreCarpoolRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
    DocumentEncryptionHelper? encryptionHelper,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _functions = functions ?? FirebaseFunctions.instance,
        _encryptionHelper = encryptionHelper;

  // ---------------------------------------------------------------------------
  // RBAC Custom Claims Helpers
  // ---------------------------------------------------------------------------

  Future<bool> isCurrentUserAdmin({bool forceRefresh = false}) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    if ((user.email ?? '').toLowerCase() == primaryAdminEmail) return true;
    final tokenResult = await user.getIdTokenResult(forceRefresh);
    final claims = tokenResult.claims ?? const <String, dynamic>{};
    return claims['admin'] == true || claims['role'] == 'admin';
  }

  /// Calls the Admin Cloud Function `setUserRoleClaim` to assign Custom Claims.
  Future<void> setUserRoleClaim({
    required String targetUid,
    required String role,
    bool isAdmin = false,
  }) async {
    await _functions.httpsCallable('setUserRoleClaim').call({
      'targetUid': targetUid,
      'role': role,
      'admin': isAdmin || role == 'admin',
    });
  }

  /// Calls the Admin Cloud Function `triggerManualDriveBackup` to run an on-demand
  /// encrypted Firestore backup to `reneu.ev@gmail.com`'s Google Drive.
  Future<Map<String, dynamic>> triggerManualEncryptedDriveBackup() async {
    final resp = await _functions.httpsCallable('triggerManualDriveBackup').call();
    return Map<String, dynamic>.from(resp.data as Map);
  }

  // ---------------------------------------------------------------------------
  // 1. Users (`users/{userId}`)
  // ---------------------------------------------------------------------------

  Future<void> upsertUser(FirestoreUserDoc user) async {
    await _db
        .collection(FirestoreCollections.users)
        .doc(user.userId)
        .set(user.toFirestore(useServerTimestamp: true), SetOptions(merge: true));
  }

  Future<FirestoreUserDoc?> getUser(String userId) async {
    final snap = await _db.collection(FirestoreCollections.users).doc(userId).get();
    if (!snap.exists || snap.data() == null) return null;
    return FirestoreUserDoc.fromFirestore(snap.data()!, snap.id);
  }

  // ---------------------------------------------------------------------------
  // 2. Drivers (`drivers/{driverId}`) & Encrypted Compliance Uploads
  // ---------------------------------------------------------------------------

  Future<void> upsertDriver(FirestoreDriverDoc driver) async {
    await _db
        .collection(FirestoreCollections.drivers)
        .doc(driver.driverId)
        .set(driver.toFirestore(), SetOptions(merge: true));
  }

  Future<void> updateDriverLocationAndShift({
    required String driverId,
    required double lat,
    required double lng,
    bool? isShiftActive,
  }) async {
    await _db.collection(FirestoreCollections.drivers).doc(driverId).update({
      'currentLocation': {'lat': lat, 'lng': lng},
      if (isShiftActive != null) 'isShiftActive': isShiftActive,
    });
  }

  /// Encrypts a sensitive file locally with AES-256-GCM and uploads ONLY ciphertext
  /// to Firebase Storage (`licenses/{driverId}/...` or `vehicles/{vehicleId}/...`).
  ///
  /// Returns an [EncryptedDocumentRef] containing only the storage path, IV, GCM tag,
  /// and metadata — NEVER a public download URL.
  Future<EncryptedDocumentRef> uploadEncryptedComplianceDocument({
    required String bucketFolder, // 'licenses' | 'vehicles'
    required String entityId,
    required String documentKey, // e.g. 'dl_front', 'dl_back', 'aadhaar_front', 'rc_book', 'insurance', 'puc'
    required File localFile,
    String contentType = 'image/jpeg',
  }) async {
    final helper = _encryptionHelper;
    if (helper == null) {
      throw StateError('DocumentEncryptionHelper must be configured before uploading sensitive documents.');
    }
    if (bucketFolder != 'licenses' && bucketFolder != 'vehicles') {
      throw ArgumentError('bucketFolder must be "licenses" or "vehicles".');
    }

    final payload = await helper.encryptFile(localFile, contentType: contentType);
    final storagePath = '$bucketFolder/$entityId/${documentKey}_${DateTime.now().millisecondsSinceEpoch}.enc';
    final storageRef = _storage.ref(storagePath);

    await storageRef.putData(
      payload.cipherBytes,
      SettableMetadata(
        contentType: 'application/octet-stream',
        customMetadata: {
          'algorithm': payload.algorithm,
          'keyVersion': '${payload.keyVersion}',
          'originalContentType': payload.contentType,
          'originalFileName': payload.originalFileName,
          'encrypted': 'true',
        },
      ),
    );

    final docRef = payload.toFirestoreRef(storagePath);

    // Persist ONLY the encrypted metadata pointer in the parent Firestore document.
    final collection = bucketFolder == 'licenses' ? FirestoreCollections.drivers : FirestoreCollections.vehicles;
    await _db.collection(collection).doc(entityId).set({
      'encryptedDocuments': {documentKey: docRef.toMap()},
    }, SetOptions(merge: true));

    return docRef;
  }

  /// Admin-only viewer helper: verifies Admin claims, downloads ciphertext bytes
  /// from Firebase Storage, and decrypts in-memory using AES-256-GCM.
  Future<Uint8List> downloadAndDecryptDocumentForAdmin(
    EncryptedDocumentRef docRef, {
    int maxSizeBytes = 15 * 1024 * 1024,
  }) async {
    final helper = _encryptionHelper;
    if (helper == null) {
      throw StateError('DocumentEncryptionHelper is not configured.');
    }
    final isAdmin = await isCurrentUserAdmin();
    if (!isAdmin) {
      throw const UnauthorizedDocumentAccessException(
        'Access denied: Admin privileges required to view decrypted compliance documents.',
      );
    }

    final encryptedBytes = await _storage.ref(docRef.storagePath).getData(maxSizeBytes);
    if (encryptedBytes == null) {
      throw StateError('Encrypted document not found at ${docRef.storagePath}');
    }
    return helper.decryptFromRef(
      encryptedStorageBytes: encryptedBytes,
      ref: docRef,
      isAuthorizedAdmin: true,
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Vehicles (`vehicles/{vehicleId}`)
  // ---------------------------------------------------------------------------

  /// Publisher submits a vehicle. Enforces `approvalStatus: "pending_approval"` (cannot self-approve).
  Future<void> submitVehicleByPublisher(FirestoreVehicleDoc vehicle) async {
    final safeDoc = FirestoreVehicleDoc(
      vehicleId: vehicle.vehicleId,
      publisherId: vehicle.publisherId,
      make: vehicle.make,
      model: vehicle.model,
      plateNumber: vehicle.plateNumber,
      totalSeats: vehicle.totalSeats,
      approvalStatus: 'pending_approval',
      rejectionReason: null,
      insuranceExpiry: vehicle.insuranceExpiry,
      pucExpiry: vehicle.pucExpiry,
      rcNumber: vehicle.rcNumber,
      encryptedDocuments: vehicle.encryptedDocuments,
    );
    await _db
        .collection(FirestoreCollections.vehicles)
        .doc(safeDoc.vehicleId)
        .set(safeDoc.toFirestore(), SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------------
  // 4. Rides (`rides/{rideId}`) & Driver Status Updates
  // ---------------------------------------------------------------------------

  Future<void> publishRide(FirestoreRideDoc ride) async {
    await _db
        .collection(FirestoreCollections.rides)
        .doc(ride.rideId)
        .set(ride.toFirestore(), SetOptions(merge: true));
  }

  Future<void> updateRideStatusByDriver({
    required String rideId,
    required String tripStatus, // 'published' | 'arrived' | 'ongoing' | 'completed'
    double? lat,
    double? lng,
  }) async {
    await _db.collection(FirestoreCollections.rides).doc(rideId).update({
      'tripStatus': tripStatus,
      if (lat != null && lng != null)
        'liveLocation': {
          'lat': lat,
          'lng': lng,
          'updatedAt': FieldValue.serverTimestamp(),
        },
    });
  }

  // ---------------------------------------------------------------------------
  // 5. ATOMIC Booking Transaction (`rides/{rideId}` + `bookings/{bookingId}` + `rides/{rideId}/manifest/{manifestId}`)
  // ---------------------------------------------------------------------------

  /// Atomically verifies available seats on `rides/{rideId}`, decrements `availableSeats`,
  /// generates a cryptographically secure 4-digit Boarding OTP, creates `bookings/{bookingId}`,
  /// and inserts the passenger into `rides/{rideId}/manifest/{manifestId}` to prevent double-booking.
  Future<AtomicBookingResult> bookSeatsAtomically({
    required String rideId,
    required String passengerId,
    required int seatCount,
    required double fareAmount,
    int pickupWaypointIndex = 0,
    int dropoffWaypointIndex = 1,
    String? customBookingId,
  }) async {
    if (seatCount <= 0) {
      throw ArgumentError('seatCount must be >= 1');
    }

    final rideRef = _db.collection(FirestoreCollections.rides).doc(rideId);
    final bookingRef = customBookingId != null
        ? _db.collection(FirestoreCollections.bookings).doc(customBookingId)
        : _db.collection(FirestoreCollections.bookings).doc();
    final manifestRef = rideRef.collection(FirestoreCollections.manifestSubcollection).doc(bookingRef.id);

    final boardingOtp = (1000 + Random.secure().nextInt(9000)).toString();

    return _db.runTransaction<AtomicBookingResult>((tx) async {
      final rideSnap = await tx.get(rideRef);
      if (!rideSnap.exists || rideSnap.data() == null) {
        throw const BookingConflictException('Ride does not exist.');
      }

      final rideData = rideSnap.data()!;
      final tripStatus = (rideData['tripStatus'] ?? '') as String;
      if (tripStatus != 'published' && tripStatus != 'ongoing') {
        throw BookingConflictException('Ride is not open for booking (status: $tripStatus).');
      }

      final currentSeats = (rideData['availableSeats'] as num?)?.toInt() ?? 0;
      if (currentSeats < seatCount) {
        throw BookingConflictException(
          'Only $currentSeats seat(s) left, cannot reserve $seatCount seat(s).',
        );
      }

      final remainingSeats = currentSeats - seatCount;

      final bookingDoc = FirestoreBookingDoc(
        bookingId: bookingRef.id,
        rideId: rideId,
        passengerId: passengerId,
        seatCount: seatCount,
        fareAmount: fareAmount,
        bookingStatus: 'pending_payment',
        boardingOtp: boardingOtp,
      );

      final manifestEntry = FirestoreManifestEntry(
        manifestId: manifestRef.id,
        bookingId: bookingRef.id,
        passengerId: passengerId,
        pickupWaypointIndex: pickupWaypointIndex,
        dropoffWaypointIndex: dropoffWaypointIndex,
        boardingOtp: boardingOtp,
        checkedInStatus: false,
      );

      // Atomic writes: decrement seat count + create booking + add manifest row
      tx.update(rideRef, {'availableSeats': remainingSeats});
      tx.set(bookingRef, {
        ...bookingDoc.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(manifestRef, {
        ...manifestEntry.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return AtomicBookingResult(
        booking: bookingDoc,
        manifestEntry: manifestEntry,
        remainingSeats: remainingSeats,
      );
    });
  }

  /// Driver verifies Boarding OTP and atomically marks both booking & manifest row checked-in.
  Future<bool> verifyBoardingOtpAtomically({
    required String rideId,
    required String bookingId,
    required String enteredOtp,
  }) async {
    final bookingRef = _db.collection(FirestoreCollections.bookings).doc(bookingId);
    final manifestRef = _db
        .collection(FirestoreCollections.rides)
        .doc(rideId)
        .collection(FirestoreCollections.manifestSubcollection)
        .doc(bookingId);

    return _db.runTransaction<bool>((tx) async {
      final manifestSnap = await tx.get(manifestRef);
      if (!manifestSnap.exists || manifestSnap.data() == null) return false;
      final expectedOtp = (manifestSnap.data()!['boardingOtp'] ?? '') as String;
      if (expectedOtp != enteredOtp.trim()) return false;

      tx.update(manifestRef, {'checkedInStatus': true});
      tx.update(bookingRef, {'bookingStatus': 'checked_in'});
      return true;
    });
  }

  // ---------------------------------------------------------------------------
  // 6. Payments (`payments/{paymentId}`)
  // ---------------------------------------------------------------------------

  Future<void> recordPayment(FirestorePaymentDoc payment) async {
    await _db
        .collection(FirestoreCollections.payments)
        .doc(payment.paymentId)
        .set(payment.toFirestore(), SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------------
  // 7. Safety Reports (`safety_reports/{reportId}`)
  // ---------------------------------------------------------------------------

  Future<void> createSafetyReport(FirestoreSafetyReportDoc report) async {
    await _db.collection(FirestoreCollections.safetyReports).doc(report.reportId).set({
      ...report.toFirestore(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------------
  // 8. Admin Approvals & Immutable Audit Logs (`admin_audit_logs/{logId}`)
  // ---------------------------------------------------------------------------

  Future<void> adminReviewDriver({
    required String driverId,
    required String newStatus, // 'approved' | 'rejected' | 'suspended'
    required String adminUserId,
    required String reasonNote,
  }) async {
    final batch = _db.batch();
    final driverRef = _db.collection(FirestoreCollections.drivers).doc(driverId);
    final logRef = _db.collection(FirestoreCollections.adminAuditLogs).doc();

    batch.update(driverRef, {
      'approvalStatus': newStatus,
      'rejectionReason': newStatus == 'approved' ? null : reasonNote,
      if (newStatus != 'approved') 'isShiftActive': false,
    });
    batch.set(
      logRef,
      FirestoreAdminAuditLogDoc(
        logId: logRef.id,
        adminUserId: adminUserId,
        actionTaken: 'DRIVER_${newStatus.toUpperCase()}',
        targetEntityId: driverId,
        reasonNote: reasonNote,
        timestamp: DateTime.now().toUtc(),
      ).toFirestore(useServerTimestamp: true),
    );
    await batch.commit();
  }

  Future<void> adminReviewVehicle({
    required String vehicleId,
    required String newStatus, // 'approved' | 'rejected' | 'inactive'
    required String adminUserId,
    required String reasonNote,
  }) async {
    final batch = _db.batch();
    final vehicleRef = _db.collection(FirestoreCollections.vehicles).doc(vehicleId);
    final logRef = _db.collection(FirestoreCollections.adminAuditLogs).doc();

    batch.update(vehicleRef, {
      'approvalStatus': newStatus,
      'rejectionReason': newStatus == 'approved' ? null : reasonNote,
    });
    batch.set(
      logRef,
      FirestoreAdminAuditLogDoc(
        logId: logRef.id,
        adminUserId: adminUserId,
        actionTaken: 'VEHICLE_${newStatus.toUpperCase()}',
        targetEntityId: vehicleId,
        reasonNote: reasonNote,
        timestamp: DateTime.now().toUtc(),
      ).toFirestore(useServerTimestamp: true),
    );
    await batch.commit();
  }
}
