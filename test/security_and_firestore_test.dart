import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:carpool/core/models/firestore_schema_models.dart';
import 'package:carpool/core/security/document_encryption_helper.dart';

void main() {
  group('DocumentEncryptionHelper (AES-256-GCM)', () {
    test('encrypts sensitive document locally and only allows Admin decryption', () async {
      final keyB64 = DocumentEncryptionHelper.generateRandomKeyBase64();
      final helper = DocumentEncryptionHelper.fromBase64Key(keyB64);

      final sampleDlImageBytes = Uint8List.fromList(utf8.encode('FAKE_JPEG_DRIVING_LICENCE_FRONT_BYTES_1234567890'));
      final encrypted = await helper.encryptBytes(
        sampleDlImageBytes,
        originalFileName: 'dl_front.jpg',
        contentType: 'image/jpeg',
      );

      // Ciphertext must not contain plaintext bytes
      expect(encrypted.cipherBytes, isNot(equals(sampleDlImageBytes)));
      expect(encrypted.algorithm, 'AES-256-GCM');
      expect(encrypted.ivBase64, isNotEmpty);
      expect(encrypted.macBase64, isNotEmpty);

      // Firestore reference stores ONLY encrypted storage path, IV, MAC & metadata (never public URL)
      final ref = encrypted.toFirestoreRef('licenses/drv_001/dl_front.enc');
      final refMap = ref.toMap();
      expect(refMap.containsKey('downloadUrl'), isFalse);
      expect(refMap['storagePath'], 'licenses/drv_001/dl_front.enc');
      expect(refMap['algorithm'], 'AES-256-GCM');

      // Non-admin must be rejected from decrypting
      await expectLater(
        () => helper.decryptFromRef(
          encryptedStorageBytes: encrypted.cipherBytes,
          ref: ref,
          isAuthorizedAdmin: false,
        ),
        throwsA(isA<UnauthorizedDocumentAccessException>()),
      );

      // Authorized Admin decrypts back to exact original bytes
      final decrypted = await helper.decryptFromRef(
        encryptedStorageBytes: encrypted.cipherBytes,
        ref: ref,
        isAuthorizedAdmin: true,
      );
      expect(decrypted, equals(sampleDlImageBytes));
    });

    test('tampered ciphertext fails GCM authentication tag verification', () async {
      final helper = DocumentEncryptionHelper.fromBase64Key(DocumentEncryptionHelper.generateRandomKeyBase64());
      final plain = Uint8List.fromList(utf8.encode('RC_BOOK_DOCUMENT_BYTES'));
      final encrypted = await helper.encryptBytes(plain, originalFileName: 'rc_book.jpg');
      final tampered = Uint8List.fromList(encrypted.cipherBytes);
      tampered[0] ^= 0xFF;

      await expectLater(
        () => helper.decryptBytes(
          cipherBytes: tampered,
          ivBase64: encrypted.ivBase64,
          macBase64: encrypted.macBase64,
          originalFileName: 'rc_book.jpg',
          isAuthorizedAdmin: true,
        ),
        throwsA(anything),
      );
    });
  });

  group('Firestore Schema Models Round-Trip Serialization', () {
    test('serializes and deserializes all 8 collections + manifest subcollection cleanly', () {
      final now = DateTime.utc(2026, 12, 22, 10, 0);

      final user = FirestoreUserDoc(
        userId: 'u_1',
        fullName: 'Reneu Admin',
        phone: '+91 98765 43210',
        email: 'reneu.ev@gmail.com',
        role: 'admin',
        createdAt: now,
        fcmToken: 'tok_123',
      );
      final userRt = FirestoreUserDoc.fromFirestore(user.toFirestore(), 'u_1');
      expect(userRt.email, 'reneu.ev@gmail.com');
      expect(userRt.role, 'admin');

      final driver = FirestoreDriverDoc(
        driverId: 'drv_1',
        licenseNumber: 'TS09 20260011223',
        licenseExpiryDate: DateTime.utc(2029, 12, 31),
        approvalStatus: 'pending_verification',
        assignedPublisherId: 'pub_1',
        isShiftActive: false,
        lat: 17.44,
        lng: 78.38,
      );
      final driverRt = FirestoreDriverDoc.fromFirestore(driver.toFirestore(), 'drv_1');
      expect(driverRt.approvalStatus, 'pending_verification');
      expect(driverRt.lat, 17.44);

      final vehicle = FirestoreVehicleDoc(
        vehicleId: 'veh_1',
        publisherId: 'pub_1',
        make: 'Tata Motors',
        model: 'Nexon EV',
        plateNumber: 'TS 09 EV 4821',
        totalSeats: 4,
        approvalStatus: 'pending_approval',
        insuranceExpiry: '2028-01-01',
        pucExpiry: 'Exempt (EV)',
      );
      final vehRt = FirestoreVehicleDoc.fromFirestore(vehicle.toFirestore(), 'veh_1');
      expect(vehRt.insuranceExpiry, '2028-01-01');
      expect(vehRt.approvalStatus, 'pending_approval');

      final ride = FirestoreRideDoc(
        rideId: 'ride_1',
        publisherId: 'pub_1',
        vehicleId: 'veh_1',
        driverId: 'drv_1',
        tripStatus: 'published',
        origin: const {'city': 'Hyderabad', 'lat': 17.45, 'lng': 78.38},
        destination: const {'city': 'Vijayawada', 'lat': 16.50, 'lng': 80.65},
        waypoints: const [
          {'name': 'Suryapet', 'lat': 17.14, 'lng': 79.62}
        ],
        pricing: const {'perSeatInr': 650, 'currency': 'INR'},
        departureTime: now,
        availableSeats: 3,
      );
      final rideRt = FirestoreRideDoc.fromFirestore(ride.toFirestore(), 'ride_1');
      expect(rideRt.availableSeats, 3);
      expect(rideRt.waypoints.length, 1);

      final manifest = const FirestoreManifestEntry(
        manifestId: 'bk_1',
        bookingId: 'bk_1',
        passengerId: 'u_2',
        pickupWaypointIndex: 0,
        dropoffWaypointIndex: 1,
        boardingOtp: '4927',
        checkedInStatus: false,
      );
      final manifestRt = FirestoreManifestEntry.fromFirestore(manifest.toFirestore(), 'bk_1');
      expect(manifestRt.boardingOtp, '4927');

      final booking = const FirestoreBookingDoc(
        bookingId: 'bk_1',
        rideId: 'ride_1',
        passengerId: 'u_2',
        seatCount: 1,
        fareAmount: 650.0,
        bookingStatus: 'pending_payment',
        boardingOtp: '4927',
      );
      final bookingRt = FirestoreBookingDoc.fromFirestore(booking.toFirestore(), 'bk_1');
      expect(bookingRt.bookingStatus, 'pending_payment');

      final payment = const FirestorePaymentDoc(
        paymentId: 'pay_1',
        bookingId: 'bk_1',
        gatewayTransactionId: 'rzp_123',
        gatewayType: 'upi',
        amount: 650.0,
        currency: 'INR',
        payoutStatus: 'captured',
      );
      final paymentRt = FirestorePaymentDoc.fromFirestore(payment.toFirestore(), 'pay_1');
      expect(paymentRt.currency, 'INR');

      final report = const FirestoreSafetyReportDoc(
        reportId: 'rep_1',
        rideId: 'ride_1',
        reportedByUserId: 'u_2',
        targetRole: 'driver',
        incidentType: 'SOS',
        status: 'OPEN',
        telemetrySnapshot: {'lat': 17.44, 'lng': 78.38},
      );
      final reportRt = FirestoreSafetyReportDoc.fromFirestore(report.toFirestore(), 'rep_1');
      expect(reportRt.incidentType, 'SOS');

      final audit = FirestoreAdminAuditLogDoc(
        logId: 'log_1',
        adminUserId: 'u_1',
        actionTaken: 'DRIVER_APPROVED',
        targetEntityId: 'drv_1',
        reasonNote: 'Verified DL & Aadhaar',
        timestamp: now,
      );
      final auditRt = FirestoreAdminAuditLogDoc.fromFirestore(audit.toFirestore(), 'log_1');
      expect(auditRt.actionTaken, 'DRIVER_APPROVED');
    });
  });
}
