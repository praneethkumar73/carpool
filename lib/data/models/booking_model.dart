import 'package:cloud_firestore/cloud_firestore.dart';

enum BookingStatus {
  pending,
  accepted,
  rejected,
  paymentPending,
  confirmed,
  cancelled,
  completed,
  expired,
}

enum PaymentState { unpaid, orderCreated, paid, refunded, partiallyRefunded, failed }

class BookingModel {
  const BookingModel({
    required this.id,
    required this.rideId,
    required this.passengerId,
    required this.passengerName,
    required this.driverId,
    required this.driverName,
    required this.fromCity,
    required this.toCity,
    required this.pickupPoint,
    required this.dropoffPoint,
    required this.departureTime,
    required this.seatsBooked,
    required this.pricePerSeat,
    required this.platformFee,
    required this.totalAmount,
    this.currency = 'INR',
    this.noteToDriver = '',
    this.status = BookingStatus.pending,
    this.paymentStatus = PaymentState.unpaid,
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.refundAmount = 0,
    this.refundStatus,
    this.cancellationReason,
    this.passengerReviewed = false,
    this.driverReviewed = false,
    this.expiresAt,
    this.createdAt,
  });

  final String id;
  final String rideId;
  final String passengerId;
  final String passengerName;
  final String driverId;
  final String driverName;
  final String fromCity;
  final String toCity;
  final String pickupPoint;
  final String dropoffPoint;
  final DateTime departureTime;
  final int seatsBooked;
  final int pricePerSeat;
  final int platformFee;
  final int totalAmount;
  final String currency;
  final String noteToDriver;
  final BookingStatus status;
  final PaymentState paymentStatus;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final int refundAmount;
  final String? refundStatus;
  final String? cancellationReason;
  final bool passengerReviewed;
  final bool driverReviewed;
  final DateTime? expiresAt;
  final DateTime? createdAt;

  bool get canPayNow =>
      (status == BookingStatus.paymentPending || status == BookingStatus.accepted) &&
      paymentStatus != PaymentState.paid;

  bool get canCancel =>
      status == BookingStatus.pending ||
      status == BookingStatus.accepted ||
      status == BookingStatus.paymentPending ||
      status == BookingStatus.confirmed;

  String get statusLabel {
    switch (status) {
      case BookingStatus.pending:
        return 'Pending Approval';
      case BookingStatus.accepted:
        return 'Accepted';
      case BookingStatus.rejected:
        return 'Rejected';
      case BookingStatus.paymentPending:
        return 'Payment Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.cancelled:
        return 'Cancelled';
      case BookingStatus.completed:
        return 'Completed';
      case BookingStatus.expired:
        return 'Expired';
    }
  }

  factory BookingModel.fromMap(String id, Map<String, dynamic> map) {
    return BookingModel(
      id: id,
      rideId: (map['rideId'] ?? '') as String,
      passengerId: (map['passengerId'] ?? '') as String,
      passengerName: (map['passengerName'] ?? 'Passenger') as String,
      driverId: (map['driverId'] ?? '') as String,
      driverName: (map['driverName'] ?? 'Driver') as String,
      fromCity: (map['fromCity'] ?? '') as String,
      toCity: (map['toCity'] ?? '') as String,
      pickupPoint: (map['pickupPoint'] ?? '') as String,
      dropoffPoint: (map['dropoffPoint'] ?? '') as String,
      departureTime:
          (map['departureTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      seatsBooked: (map['seatsBooked'] ?? 1) as int,
      pricePerSeat: (map['pricePerSeat'] ?? 0) as int,
      platformFee: (map['platformFee'] ?? 0) as int,
      totalAmount: (map['totalAmount'] ?? 0) as int,
      currency: (map['currency'] ?? 'INR') as String,
      noteToDriver: (map['noteToDriver'] ?? '') as String,
      status: _parseStatus(map['status']),
      paymentStatus: _parsePaymentState(map['paymentStatus']),
      razorpayOrderId: map['razorpayOrderId'] as String?,
      razorpayPaymentId: map['razorpayPaymentId'] as String?,
      refundAmount: (map['refundAmount'] ?? 0) as int,
      refundStatus: map['refundStatus'] as String?,
      cancellationReason: map['cancellationReason'] as String?,
      passengerReviewed: (map['passengerReviewed'] ?? false) as bool,
      driverReviewed: (map['driverReviewed'] ?? false) as bool,
      expiresAt: (map['expiresAt'] as Timestamp?)?.toDate(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  static BookingStatus _parseStatus(dynamic raw) {
    switch (raw) {
      case 'payment_pending':
      case 'paymentPending':
        return BookingStatus.paymentPending;
      case 'accepted':
        return BookingStatus.accepted;
      case 'rejected':
        return BookingStatus.rejected;
      case 'confirmed':
        return BookingStatus.confirmed;
      case 'cancelled':
        return BookingStatus.cancelled;
      case 'completed':
        return BookingStatus.completed;
      case 'expired':
        return BookingStatus.expired;
      default:
        return BookingStatus.pending;
    }
  }

  static PaymentState _parsePaymentState(dynamic raw) {
    switch (raw) {
      case 'order_created':
      case 'orderCreated':
        return PaymentState.orderCreated;
      case 'paid':
        return PaymentState.paid;
      case 'refunded':
        return PaymentState.refunded;
      case 'partially_refunded':
      case 'partiallyRefunded':
        return PaymentState.partiallyRefunded;
      case 'failed':
        return PaymentState.failed;
      default:
        return PaymentState.unpaid;
    }
  }
}
