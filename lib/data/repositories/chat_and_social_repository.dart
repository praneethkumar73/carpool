import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_failure.dart';
import '../models/chat_models.dart';
import '../models/review_and_support_models.dart';

class ChatAndSocialRepository {
  ChatAndSocialRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  Stream<List<ConversationModel>> watchConversations(String uid) {
    return _firestore
        .collection(FirestorePaths.conversations)
        .where('memberIds', arrayContains: uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ConversationModel.fromMap(d.id, d.data()))
            .toList());
  }

  Stream<List<ChatMessageModel>> watchMessages(String conversationId) {
    return _firestore
        .collection(FirestorePaths.messageCollection(conversationId))
        .orderBy('createdAt', descending: false)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ChatMessageModel.fromMap(d.id, d.data()))
            .toList());
  }

  Future<String> getOrCreateConversation({
    required String rideId,
    required String rideTitle,
    required String currentUid,
    required String currentUserName,
    required String otherUid,
    required String otherUserName,
  }) async {
    final sortedIds = [currentUid, otherUid]..sort();
    final convId = '${rideId}_${sortedIds[0]}_${sortedIds[1]}';
    final ref = _firestore.collection(FirestorePaths.conversations).doc(convId);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'rideId': rideId,
        'rideTitle': rideTitle,
        'memberIds': sortedIds,
        'memberNames': {
          currentUid: currentUserName,
          otherUid: otherUserName,
        },
        'lastMessage': '',
        'lastSenderId': '',
        'unreadCounts': {currentUid: 0, otherUid: 0},
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return convId;
  }

  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String recipientId,
    required String text,
    String? imageUrl,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && imageUrl == null) return;

    final convRef =
        _firestore.collection(FirestorePaths.conversations).doc(conversationId);
    final msgRef = convRef.collection(FirestorePaths.messages).doc();

    final batch = _firestore.batch();
    batch.set(msgRef, {
      'senderId': senderId,
      'text': trimmed,
      'imageUrl': imageUrl,
      'readBy': [senderId],
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(convRef, {
      'lastMessage': imageUrl != null && trimmed.isEmpty ? '📷 Photo' : trimmed,
      'lastSenderId': senderId,
      'unreadCounts.$recipientId': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> markConversationRead({
    required String conversationId,
    required String uid,
  }) async {
    await _firestore
        .collection(FirestorePaths.conversations)
        .doc(conversationId)
        .update({'unreadCounts.$uid': 0});
  }

  // Reviews
  Stream<List<ReviewModel>> watchUserReviews(String targetUserId) {
    return _firestore
        .collection(FirestorePaths.reviews)
        .where('targetUserId', isEqualTo: targetUserId)
        .where('status', isEqualTo: 'published')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ReviewModel.fromMap(d.id, d.data())).toList());
  }

  Future<void> submitReview({
    required String bookingId,
    required int rating,
    required String comment,
  }) async {
    try {
      await _functions.httpsCallable('submitReview').call({
        'bookingId': bookingId,
        'rating': rating,
        'comment': comment.trim(),
      });
    } on FirebaseFunctionsException catch (e) {
      throw AppFailure(e.message ?? 'Could not submit review', code: e.code);
    }
  }

  // Ride Alerts
  Stream<List<RideAlertModel>> watchUserRideAlerts(String uid) {
    return _firestore
        .collection(FirestorePaths.rideAlerts)
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => RideAlertModel.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> createRideAlert({
    required String uid,
    required String fromCity,
    required String toCity,
    required DateTime travelDate,
    int seatsNeeded = 1,
  }) async {
    await _firestore.collection(FirestorePaths.rideAlerts).add({
      'userId': uid,
      'fromCity': fromCity.trim().toLowerCase(),
      'toCity': toCity.trim().toLowerCase(),
      'fromCityDisplay': fromCity.trim(),
      'toCityDisplay': toCity.trim(),
      'travelDate': Timestamp.fromDate(travelDate),
      'seatsNeeded': seatsNeeded,
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteRideAlert(String alertId) async {
    await _firestore.collection(FirestorePaths.rideAlerts).doc(alertId).delete();
  }

  // Safety Reporting & Support Tickets
  Future<void> submitReport({
    required String reporterId,
    required String targetType, // 'user' | 'ride' | 'conversation' | 'review'
    required String targetId,
    required String reason,
    required String details,
  }) async {
    await _firestore.collection(FirestorePaths.reports).add({
      'reporterId': reporterId,
      'targetType': targetType,
      'targetId': targetId,
      'reason': reason,
      'details': details.trim(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> blockUser({
    required String currentUid,
    required String blockedUid,
  }) async {
    await _firestore.collection(FirestorePaths.users).doc(currentUid).update({
      'blockedUserIds': FieldValue.arrayUnion([blockedUid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<SupportTicketModel>> watchSupportTickets(String uid) {
    return _firestore
        .collection(FirestorePaths.supportTickets)
        .where('userId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => SupportTicketModel.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> createSupportTicket({
    required String uid,
    required String category,
    required String subject,
    required String description,
    String? bookingId,
  }) async {
    await _firestore.collection(FirestorePaths.supportTickets).add({
      'userId': uid,
      'category': category,
      'subject': subject.trim(),
      'description': description.trim(),
      'bookingId': bookingId,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
