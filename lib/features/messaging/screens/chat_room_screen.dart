import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/firestore_paths.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/chat_models.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({super.key, required this.conversationId});
  final String conversationId;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _msgController = TextEditingController();
  bool _sendingImage = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = ref.read(firebaseAuthStateProvider).valueOrNull?.uid;
      if (uid != null) {
        ref.read(chatSocialRepositoryProvider).markConversationRead(
              conversationId: widget.conversationId,
              uid: uid,
            );
      }
    });
  }

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  Future<void> _sendText(ConversationModel conv, String currentUid) async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    await ref.read(chatSocialRepositoryProvider).sendMessage(
          conversationId: widget.conversationId,
          senderId: currentUid,
          recipientId: conv.otherParticipantId(currentUid),
          text: text,
        );
  }

  Future<void> _sendImage(ConversationModel conv, String currentUid) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (picked == null) return;
    setState(() => _sendingImage = true);
    try {
      final url = await ref.read(storageServiceProvider).uploadChatImage(
            conversationId: widget.conversationId,
            senderId: currentUid,
            file: File(picked.path),
          );
      await ref.read(chatSocialRepositoryProvider).sendMessage(
            conversationId: widget.conversationId,
            senderId: currentUid,
            recipientId: conv.otherParticipantId(currentUid),
            text: '',
            imageUrl: url,
          );
    } finally {
      if (mounted) setState(() => _sendingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid ?? '';
    final convStream = FirebaseFirestore.instance
        .collection(FirestorePaths.conversations)
        .doc(widget.conversationId)
        .snapshots();
    final msgStream = ref
        .watch(chatSocialRepositoryProvider)
        .watchMessages(widget.conversationId);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: convStream,
      builder: (context, convSnap) {
        if (!convSnap.hasData || !convSnap.data!.exists) {
          return const Scaffold(body: AppLoadingView(message: 'Opening chat...'));
        }
        final conv = ConversationModel.fromMap(
          convSnap.data!.id,
          convSnap.data!.data()!,
        );
        final otherUid = conv.otherParticipantId(currentUid);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(conv.otherParticipantName(currentUid)),
                Text(
                  conv.rideTitle,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'block' && otherUid.isNotEmpty) {
                    await ref.read(chatSocialRepositoryProvider).blockUser(
                          currentUid: currentUid,
                          blockedUid: otherUid,
                        );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('User blocked.')),
                    );
                  } else if (action == 'report') {
                    await ref.read(chatSocialRepositoryProvider).submitReport(
                          reporterId: currentUid,
                          targetType: 'conversation',
                          targetId: conv.id,
                          reason: 'Inappropriate chat messages',
                          details: 'Reported from chat room',
                        );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Conversation reported to safety team.')),
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'block', child: Text('Block User')),
                  PopupMenuItem(value: 'report', child: Text('Report Conversation')),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: StreamBuilder<List<ChatMessageModel>>(
                  stream: msgStream,
                  builder: (context, snap) {
                    final msgs = snap.data ?? const [];
                    if (msgs.isEmpty) {
                      return const Center(
                        child: Text(
                          'Send a message to confirm pickup landmark or timing.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: msgs.length,
                      itemBuilder: (context, idx) {
                        final m = msgs[idx];
                        final isMe = m.senderId == currentUid;
                        return Align(
                          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * 0.75,
                            ),
                            decoration: BoxDecoration(
                              color: isMe ? AppColors.navyPrimary : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: isMe ? null : Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (m.imageUrl != null)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(m.imageUrl!, height: 160, fit: BoxFit.cover),
                                  ),
                                if (m.text.isNotEmpty)
                                  Text(
                                    m.text,
                                    style: TextStyle(
                                      color: isMe ? Colors.white : AppColors.textPrimary,
                                    ),
                                  ),
                                if (m.createdAt != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      Formatters.time12h(m.createdAt!),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isMe ? Colors.white70 : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: Colors.white,
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _sendingImage ? null : () => _sendImage(conv, currentUid),
                        icon: const Icon(Icons.photo_outlined, color: AppColors.navyPrimary),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _msgController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendText(conv, currentUid),
                          decoration: const InputDecoration(
                            hintText: 'Write a message...',
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: AppColors.tealAccent),
                        onPressed: () => _sendText(conv, currentUid),
                        icon: const Icon(Icons.send),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
