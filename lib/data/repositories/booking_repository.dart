import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_failure.dart';
import '../models/booking_model.dart';

class BookingRepository {
  BookingRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  Stream<List<BookingModel>> watchPassengerBookings(String passengerId) {
    return _firestore
        .collection(FirestorePaths.bookings)
        .where('passengerId', isEqualTo: passengerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => BookingModel.fromMap(d.id, d.data())).toList());
  }

  Stream<List<BookingModel>> watchDriverBookings(String driverId) {
    return _firestore
        .collection(FirestorePaths.bookings)
        .where('driverId', isEqualTo: driverId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => BookingModel.fromMap(d.id, d.data())).toList());
  }

  Stream<List<BookingModel>> watchRideBookings(String rideId) {
    return _firestore
        .collection(FirestorePaths.bookings)
        .where('rideId', isEqualTo: rideId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => BookingModel.fromMap(d.id, d.data())).toList());
  }

  /// Calls trusted Cloud Function `requestBooking` which uses an atomic Firestore transaction
  /// to prevent overbooking, prevent duplicate requests, and compute server-verified INR totals.
  Future<Map<String, dynamic>> requestBooking({
    required String rideId,
    required int seats,
    required String pickupPoint,
    required String dropoffPoint,
    String noteToDriver = '',
  }) async {
    try {
      final response = await _functions.httpsCallable('requestBooking').call({
        'rideId': rideId,
        'seats': seats,
        'pickupPoint': pickupPoint,
        'dropoffPoint': dropoffPoint,
        'noteToDriver': noteToDriver,
      });
      return Map<String, dynamic>.from(response.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw AppFailure(e.message ?? 'Booking request failed', code: e.code);
    }
  }

  /// Driver accepts or rejects a manual booking request via server transaction
  Future<void> respondToBookingRequest({
    required String bookingId,
    required bool accept,
    String? rejectionReason,
  }) async {
    try {
      await _functions.httpsCallable('respondToBooking').call({
        'bookingId': bookingId,
        'action': accept ? 'accept' : 'reject',
        'reason': rejectionReason ?? '',
      });
    } on FirebaseFunctionsException catch (e) {
      throw AppFailure(e.message ?? 'Failed to update booking', code: e.code);
    }
  }

  /// Creates a Razorpay Order on the backend (secret keys never leave Cloud Functions)
  Future<Map<String, dynamic>> createRazorpayOrder(String bookingId) async {
    try {
      final response =
          await _functions.httpsCallable('createPaymentOrder').call({
        'bookingId': bookingId,
      });
      return Map<String, dynamic>.from(response.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw AppFailure(e.message ?? 'Could not initialize payment', code: e.code);
    }
  }

  /// Submits Razorpay payment signature to backend for HMAC-SHA256 verification
  Future<void> verifyRazorpaySignature({
    required String bookingId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    try {
      await _functions.httpsCallable('verifyRazorpayPayment').call({
        'bookingId': bookingId,
        'razorpayOrderId': razorpayOrderId,
        'razorpayPaymentId': razorpayPaymentId,
        'razorpaySignature': razorpaySignature,
      });
    } on FirebaseFunctionsException catch (e) {
      throw AppFailure(e.message ?? 'Payment verification failed', code: e.code);
    }
  }

  /// Cancels a booking on the server, restores seat inventory, and calculates refund policy
  Future<Map<String, dynamic>> cancelBooking({
    required String bookingId,
    required String reason,
  }) async {
    try {
      final response = await _functions.httpsCallable('cancelBooking').call({
        'bookingId': bookingId,
        'reason': reason,
      });
      return Map<String, dynamic>.from(response.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw AppFailure(e.message ?? 'Cancellation failed', code: e.code);
    }
  }
}
