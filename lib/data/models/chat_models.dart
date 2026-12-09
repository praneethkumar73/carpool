import 'package:cloud_firestore/cloud_firestore.dart';

class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.rideId,
    required this.rideTitle,
    required this.memberIds,
    required this.memberNames,
    this.lastMessage = '',
    this.lastSenderId = '',
    this.unreadCounts = const {},
    this.updatedAt,
  });

  final String id;
  final String rideId;
  final String rideTitle;
  final List<String> memberIds;
  final Map<String, String> memberNames;
  final String lastMessage;
  final String lastSenderId;
  final Map<String, int> unreadCounts;
  final DateTime? updatedAt;

  String otherParticipantName(String currentUid) {
    for (final entry in memberNames.entries) {
      if (entry.key != currentUid) return entry.value;
    }
    return 'RideFlow Member';
  }

  String otherParticipantId(String currentUid) {
    return memberIds.firstWhere((id) => id != currentUid, orElse: () => '');
  }

  int unreadFor(String uid) => unreadCounts[uid] ?? 0;

  factory ConversationModel.fromMap(String id, Map<String, dynamic> map) {
    return ConversationModel(
      id: id,
      rideId: (map['rideId'] ?? '') as String,
      rideTitle: (map['rideTitle'] ?? 'Trip Chat') as String,
      memberIds: List<String>.from(map['memberIds'] ?? const []),
      memberNames: Map<String, String>.from(map['memberNames'] ?? const {}),
      lastMessage: (map['lastMessage'] ?? '') as String,
      lastSenderId: (map['lastSenderId'] ?? '') as String,
      unreadCounts: Map<String, int>.from(
        (map['unreadCounts'] as Map? ?? const {}).map(
          (k, v) => MapEntry(k.toString(), (v as num).toInt()),
        ),
      ),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.senderId,
    required this.text,
    this.imageUrl,
    this.readBy = const [],
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String text;
  final String? imageUrl;
  final List<String> readBy;
  final DateTime? createdAt;

  factory ChatMessageModel.fromMap(String id, Map<String, dynamic> map) {
    return ChatMessageModel(
      id: id,
      senderId: (map['senderId'] ?? '') as String,
      text: (map['text'] ?? '') as String,
      imageUrl: map['imageUrl'] as String?,
      readBy: List<String>.from(map['readBy'] ?? const []),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
