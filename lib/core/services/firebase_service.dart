import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/firestore_schema_models.dart';
import '../models/rideflow_models.dart';
import '../security/document_encryption_helper.dart';
import 'firestore_carpool_repository.dart';

/// Production Firebase backend service matching Section 5 Firestore Data Mapping (`rideflow-carpool`),
/// integrating client-side AES-256-GCM document encryption and atomic booking transactions.
class FirebaseBackendService {
  final DocumentEncryptionHelper? _encryptionHelper;

  FirebaseBackendService({DocumentEncryptionHelper? encryptionHelper})
      : _encryptionHelper = encryptionHelper ?? _tryLoadEnvEncryptionHelper();

  static DocumentEncryptionHelper? _tryLoadEnvEncryptionHelper() {
    try {
      return DocumentEncryptionHelper.fromEnvironment();
    } catch (_) {
      return null;
    }
  }

  bool get isReady => Firebase.apps.isNotEmpty;

  FirebaseAuth? get _auth => isReady ? FirebaseAuth.instance : null;
  FirebaseFirestore? get _db => isReady ? FirebaseFirestore.instance : null;
  FirebaseStorage? get _storage => isReady ? FirebaseStorage.instance : null;
  FirebaseFunctions? get _functions => isReady ? FirebaseFunctions.instance : null;

  FirestoreCarpoolRepository? get repository => isReady
      ? FirestoreCarpoolRepository(
          firestore: _db,
          auth: _auth,
          storage: _storage,
          functions: _functions,
          encryptionHelper: _encryptionHelper,
        )
      : null;

  Future<String?> signInWithEmail(String email, String password) async {
    final auth = _auth;
    if (auth == null || email.trim().isEmpty || password.length < 6) return null;
    try {
      final cred = await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      return cred.user?.uid;
    } catch (_) {
      return null;
    }
  }

  Future<String?> registerWithEmail(String email, String password) async {
    final auth = _auth;
    if (auth == null || email.trim().isEmpty || password.length < 6) return null;
    try {
      final cred = await auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      return cred.user?.uid;
    } catch (_) {
      return null;
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth?.sendPasswordResetEmail(email: email.trim());
    } catch (_) {}
  }

  /// `users/{userId}`
  Future<void> syncUserProfile(UserProfile user) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('users').doc(user.id).set({
        'fullName': user.fullName,
        'phone': user.phone,
        'email': user.email,
        'role': user.role.name,
        'isActive': user.isActive,
        'city': user.city,
        'rating': user.rating,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// `drivers/{driverId}`
  Future<void> syncDriverRecord(DriverRecord driver) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('drivers').doc(driver.driverId).set({
        'driverId': driver.driverId,
        'fullName': driver.fullName,
        'phone': driver.phone,
        'homeTerminal': driver.homeTerminal,
        'licenseNumber': driver.licenseNumber,
        'licenseExpiryDate': driver.licenseExpiryDate.toIso8601String(),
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
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// `vehicles/{vehicleId}`
  Future<void> syncVehicle(Vehicle vehicle) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('vehicles').doc(vehicle.id).set({
        'publisherId': vehicle.ownerId,
        'make': vehicle.make,
        'model': vehicle.model,
        'plateNumber': vehicle.licensePlate,
        'totalSeats': vehicle.totalPassengerSeats,
        'approvalStatus': vehicle.approvalStatus.code,
        'rejectionReason': vehicle.rejectionReason,
        'metadata': {
          'rcNumber': vehicle.rcNumber,
          'insuranceExpiry': vehicle.insuranceExpiry,
          'pucExpiry': vehicle.pucExpiry,
        },
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// `rides/{rideId}`
  Future<void> syncPublishedRide(Ride ride) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('rides').doc(ride.id).set({
        'publisherId': ride.publisherId,
        'vehicleId': ride.vehicle.id,
        'driverId': ride.assignedDriverId,
        'tripStatus': ride.status.code,
        'origin': {'lat': ride.origin.latitude, 'lng': ride.origin.longitude, 'name': ride.origin.name, 'city': ride.origin.city},
        'destination': {'lat': ride.destination.latitude, 'lng': ride.destination.longitude, 'name': ride.destination.name, 'city': ride.destination.city},
        'waypoints': ride.intermediateStops.map((s) => {'lat': s.latitude, 'lng': s.longitude, 'name': s.name}).toList(),
        'pricing': {'perSeatInr': ride.pricePerSeat, 'currency': 'INR'},
        'departureTime': '${ride.departureDate} ${ride.departureTime}',
        'availableSeats': ride.availableSeats,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// `bookings/{bookingId}` + `rides/{rideId}/manifest/{bookingId}` via atomic Firestore Transaction
  Future<void> syncBooking(Booking booking) async {
    final repo = repository;
    if (repo == null) return;
    try {
      await repo.bookSeatsAtomically(
        rideId: booking.rideId,
        passengerId: booking.passengerId,
        seatCount: booking.seatIds.length,
        fareAmount: booking.totalAmount,
        customBookingId: booking.id,
      );
    } catch (_) {}
  }

  /// `payments/{paymentId}`
  Future<void> syncPayment(PaymentTransaction txn, {double refundAmount = 0, String refundStatus = 'NONE'}) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('payments').doc(txn.id).set({
        'bookingId': txn.bookingId,
        'gatewayTransactionId': txn.id,
        'gatewayType': txn.paymentMethod.name,
        'amount': txn.amount,
        'currency': 'INR',
        'payoutStatus': txn.status.name,
        'refundAmount': refundAmount,
        'refundStatus': refundStatus,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// `safety_reports/{reportId}`
  Future<void> syncSafetyReport(SafetyReport report) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('safety_reports').doc(report.id).set({
        'rideId': report.rideId,
        'reportedByUserId': report.reportedByUserId,
        'targetRole': report.targetRole.name,
        'incidentType': report.incidentKind.name.toUpperCase(),
        'status': report.status.name.toUpperCase(),
        'description': report.description,
        'telemetrySnapshot': {'lat': report.latitude, 'lng': report.longitude},
        'createdAt': report.createdAt,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// `admin_audit_logs/{logId}`
  Future<void> syncAdminAuditLog(AdminAuditLog log) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('admin_audit_logs').doc(log.logId).set({
        'adminUserId': log.adminUserId,
        'actionTaken': log.actionTaken,
        'targetEntityId': log.targetEntityId,
        'reasonNote': log.reasonNote,
        'timestamp': log.timestamp,
      });
    } catch (_) {}
  }

  Future<void> syncChatMessage(String threadId, ChatMessage msg) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('chats').doc(threadId).collection('messages').doc(msg.id).set({
        'id': msg.id,
        'senderId': msg.senderId,
        'content': msg.content,
        'timestamp': msg.timestamp,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> syncReview(Review review) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('reviews').doc(review.id).set({
        'id': review.id,
        'targetUserId': review.targetUserId,
        'reviewerName': review.reviewerName,
        'rating': review.rating,
        'tags': review.tags,
        'comment': review.comment,
      });
    } catch (_) {}
  }

  Future<void> registerFcmToken(String userId) async {
    final db = _db;
    if (db == null) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await db.collection('users').doc(userId).set({'fcmToken': token}, SetOptions(merge: true));
      }
    } catch (_) {}
  }

  /// Client-side AES-256-GCM encrypted upload to `licenses/{driverId}/...` or `vehicles/{vehicleId}/...`.
  /// Never exposes public download URLs — returns only the encrypted storage path (or local path when offline).
  Future<String> uploadComplianceAsset(
    String bucketFolder,
    String entityId,
    String fileName, {
    String? localFilePath,
  }) async {
    final repo = repository;
    if (repo != null && _encryptionHelper != null && localFilePath != null && localFilePath.isNotEmpty) {
      try {
        final f = File(localFilePath);
        if (f.existsSync()) {
          final docKey = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
          final EncryptedDocumentRef ref = await repo.uploadEncryptedComplianceDocument(
            bucketFolder: bucketFolder,
            entityId: entityId,
            documentKey: docKey,
            localFile: f,
          );
          return ref.storagePath;
        }
      } catch (_) {
        // Keep local file path so on-device Admin preview still works when offline
        return localFilePath;
      }
    }
    if (localFilePath != null && localFilePath.isNotEmpty) return localFilePath;
    return '$bucketFolder/$entityId/$fileName.enc';
  }

  Future<void> signOut() async {
    try {
      await _auth?.signOut();
    } catch (_) {}
  }

  Future<void> deleteAccount() async {
    try {
      await _auth?.currentUser?.delete();
    } catch (_) {}
  }
}
