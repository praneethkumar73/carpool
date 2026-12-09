import 'package:cloud_firestore/cloud_firestore.dart';

class ReviewModel {
  const ReviewModel({
    required this.id,
    required this.rideId,
    required this.bookingId,
    required this.authorId,
    required this.authorName,
    required this.targetUserId,
    required this.roleReviewed, // 'driver' | 'passenger'
    required this.rating,
    required this.comment,
    this.driverReply,
    this.createdAt,
  });

  final String id;
  final String rideId;
  final String bookingId;
  final String authorId;
  final String authorName;
  final String targetUserId;
  final String roleReviewed;
  final int rating;
  final String comment;
  final String? driverReply;
  final DateTime? createdAt;

  factory ReviewModel.fromMap(String id, Map<String, dynamic> map) {
    return ReviewModel(
      id: id,
      rideId: (map['rideId'] ?? '') as String,
      bookingId: (map['bookingId'] ?? '') as String,
      authorId: (map['authorId'] ?? '') as String,
      authorName: (map['authorName'] ?? 'Member') as String,
      targetUserId: (map['targetUserId'] ?? '') as String,
      roleReviewed: (map['roleReviewed'] ?? 'driver') as String,
      rating: (map['rating'] ?? 5) as int,
      comment: (map['comment'] ?? '') as String,
      driverReply: map['driverReply'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class RideAlertModel {
  const RideAlertModel({
    required this.id,
    required this.userId,
    required this.fromCity,
    required this.toCity,
    required this.travelDate,
    this.seatsNeeded = 1,
    this.active = true,
  });

  final String id;
  final String userId;
  final String fromCity;
  final String toCity;
  final DateTime travelDate;
  final int seatsNeeded;
  final bool active;

  factory RideAlertModel.fromMap(String id, Map<String, dynamic> map) {
    return RideAlertModel(
      id: id,
      userId: (map['userId'] ?? '') as String,
      fromCity: (map['fromCity'] ?? '') as String,
      toCity: (map['toCity'] ?? '') as String,
      travelDate: (map['travelDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      seatsNeeded: (map['seatsNeeded'] ?? 1) as int,
      active: (map['active'] ?? true) as bool,
    );
  }
}

class SupportTicketModel {
  const SupportTicketModel({
    required this.id,
    required this.userId,
    required this.category,
    required this.subject,
    required this.description,
    this.bookingId,
    this.status = 'open',
    this.adminResponse,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String category;
  final String subject;
  final String description;
  final String? bookingId;
  final String status;
  final String? adminResponse;
  final DateTime? createdAt;

  factory SupportTicketModel.fromMap(String id, Map<String, dynamic> map) {
    return SupportTicketModel(
      id: id,
      userId: (map['userId'] ?? '') as String,
      category: (map['category'] ?? 'General') as String,
      subject: (map['subject'] ?? '') as String,
      description: (map['description'] ?? '') as String,
      bookingId: map['bookingId'] as String?,
      status: (map['status'] ?? 'open') as String,
      adminResponse: map['adminResponse'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
