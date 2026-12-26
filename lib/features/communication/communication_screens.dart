import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../search/search_screens_part1.dart';

/// Screen 50: Chat List / Inbox
class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  final _searchCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final q = _searchCtrl.text.trim().toLowerCase();
    final threads = ctrl.chatThreads
        .where((t) => q.isEmpty || t.participantName.toLowerCase().contains(q) || t.lastMessage.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: const RideFlowAppBar(title: 'Chat'),
      bottomNavigationBar: RideFlowBottomBar(
        selectedTab: RideFlowTab.chat,
        showPublishFab: ctrl.activeRole == UserRole.publisher,
        onSelectTab: (tab) => handleBottomTabNav(context, tab, activeRole: ctrl.activeRole),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: RideFlowTextField(
              controller: _searchCtrl,
              placeholder: 'Search conversations...',
              leadingIcon: Icons.search,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: threads.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No conversations yet. Chats with your driver or passengers will appear here once a ride is booked.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: RideFlowColors.textSecondary),
                      ),
                    ),
                  )
                : ListView.separated(
              itemCount: threads.length,
              separatorBuilder: (_, __) => const Divider(indent: 16, endIndent: 16, height: 1),
              itemBuilder: (_, idx) {
                final t = threads[idx];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: UserAvatarBadge(initials: t.participantInitials, size: 48, isOnline: t.isOnline),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(t.participantName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      const SizedBox(width: 8),
                      Text(t.lastTimestamp, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                          ),
                        ),
                        if (t.unreadCount > 0) ...[
                          const SizedBox(width: 8),
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: RideFlowColors.royalBlue,
                            child: Text('${t.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  onTap: () => context.push('/chat/${t.id}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 51: Chat Conversation
class ChatConversationScreen extends ConsumerStatefulWidget {
  final String threadId;
  const ChatConversationScreen({super.key, required this.threadId});

  @override
  ConsumerState<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends ConsumerState<ChatConversationScreen> {
  final _msgCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final thread = ctrl.chatThreads.where((t) => t.id == widget.threadId).firstOrNull;
    final messages = ctrl.messagesForThread(widget.threadId);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: AppBar(
        backgroundColor: RideFlowColors.surface,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18), onPressed: () => safePopOrGo(context, fallback: '/chat')),
        titleSpacing: 0,
        title: Row(
          children: [
            UserAvatarBadge(initials: thread?.participantInitials ?? 'RF', size: 38, isOnline: thread?.isOnline ?? true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(thread?.participantName ?? 'RideFlow Member', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  Text(thread?.rideSummary ?? 'Active Trip', style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.phone_outlined, color: RideFlowColors.royalBlue), onPressed: () {}),
        ],
        bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1)),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: messages.length + 1,
              itemBuilder: (_, idx) {
                if (idx == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: Center(child: Text('Today', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted))),
                  );
                }
                final msg = messages[idx - 1];
                return Align(
                  alignment: msg.isFromCurrentUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: msg.isFromCurrentUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        Container(
                          constraints: const BoxConstraints(maxWidth: 270),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: msg.isFromCurrentUser ? RideFlowColors.royalBlue : RideFlowColors.surface,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(msg.isFromCurrentUser ? 16 : 4),
                              bottomRight: Radius.circular(msg.isFromCurrentUser ? 4 : 16),
                            ),
                            border: msg.isFromCurrentUser ? null : Border.all(color: RideFlowColors.border),
                          ),
                          child: Text(
                            msg.content,
                            style: TextStyle(color: msg.isFromCurrentUser ? Colors.white : RideFlowColors.textPrimary, fontSize: 14),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(msg.timestamp, style: const TextStyle(fontSize: 10, color: RideFlowColors.textMuted)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            color: RideFlowColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  IconButton(icon: const Icon(Icons.attach_file, color: RideFlowColors.textSecondary), onPressed: () {}),
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: InputDecoration(
                        hintText: 'Type message...',
                        filled: true,
                        fillColor: RideFlowColors.background,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: RideFlowColors.border)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: RideFlowColors.border)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      ctrl.sendMessage(widget.threadId, _msgCtrl.text);
                      _msgCtrl.clear();
                    },
                    child: const CircleAvatar(
                      radius: 22,
                      backgroundColor: RideFlowColors.royalBlue,
                      child: Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 52: Push Notifications Center
class PushNotificationsScreen extends ConsumerWidget {
  const PushNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(
        title: 'Notifications',
        onBack: () => context.pop(),
        trailing: TextButton(
          onPressed: ctrl.markAllNotificationsRead,
          child: const Text('Read all', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600)),
        ),
      ),
      body: ctrl.notifications.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No notifications yet.', style: TextStyle(color: RideFlowColors.textSecondary)),
              ),
            )
          : ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: ctrl.notifications.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, idx) {
          final n = ctrl.notifications[idx];
          final (icon, tint) = switch (n.category) {
            NotificationCategory.rideUpdate => (Icons.directions_car, RideFlowColors.royalBlue),
            NotificationCategory.bookingAlert => (Icons.event_available, RideFlowColors.emerald),
            NotificationCategory.systemNotice => (Icons.notifications_active, RideFlowColors.deepNavy),
          };
          return RideFlowCard(
            onTap: () => ctrl.markNotificationRead(n.id),
            color: n.isRead ? RideFlowColors.surface : RideFlowColors.softBlueTint.withValues(alpha: 0.65),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: tint, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(n.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          ),
                          const SizedBox(width: 8),
                          Text(n.timestamp, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(n.body, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary, height: 1.4)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Screen 53: Ride Alerts Setup (in ₹)
class RideAlertsSetupScreen extends ConsumerStatefulWidget {
  const RideAlertsSetupScreen({super.key});

  @override
  ConsumerState<RideAlertsSetupScreen> createState() => _RideAlertsSetupScreenState();
}

class _RideAlertsSetupScreenState extends ConsumerState<RideAlertsSetupScreen> {
  final _originCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  final _maxPriceCtrl = TextEditingController();
  bool _priceAlerts = true;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Ride Alerts', onBack: () => context.pop()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RideFlowCard(
            child: SwitchListTile(
              value: _priceAlerts,
              onChanged: (v) => setState(() => _priceAlerts = v),
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.notifications_active, color: RideFlowColors.royalBlue),
              title: const Text('Price Drop Alerts', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Get instant ₹ alerts when fares drop on your routes', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 14),
          RideFlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Create Route Watch Alert', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _originCtrl, label: 'From City', placeholder: 'Mumbai'),
                const SizedBox(height: 10),
                RideFlowTextField(controller: _destCtrl, label: 'To City', placeholder: 'Pune'),
                const SizedBox(height: 10),
                RideFlowTextField(controller: _maxPriceCtrl, label: 'Max Price (₹)', placeholder: '650', keyboardType: TextInputType.number),
                const SizedBox(height: 14),
                RideFlowPrimaryButton(
                  text: 'Save Ride Alert',
                  style: RideFlowButtonStyle.royalBlue,
                  onPressed: () {
                    ctrl.createRideAlert(_originCtrl.text, _destCtrl.text, double.tryParse(_maxPriceCtrl.text) ?? 650);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Active Route Alerts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ...ctrl.rideAlerts.map(
            (a) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: RideFlowCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${a.originCity} → ${a.destinationCity}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${a.dateLabel} • Up to ${InrFormatter.formatWhole(a.maxPrice)}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                        ],
                      ),
                    ),
                    Switch(value: a.isActive, onChanged: (v) => ctrl.toggleRideAlert(a.id, v)),
                    IconButton(icon: const Icon(Icons.delete_outline, color: RideFlowColors.textMuted), onPressed: () => ctrl.deleteRideAlert(a.id)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
