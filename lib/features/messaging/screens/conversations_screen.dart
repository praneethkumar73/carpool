import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';

class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(firebaseAuthStateProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Messages')),
        body: AppEmptyState(
          icon: Icons.chat_bubble_outline,
          title: 'Sign in to view messages',
          subtitle: 'Coordinate pickup points and trip updates directly with your driver or passengers.',
          actionLabel: 'Sign In',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final convsAsync = ref.watch(conversationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: convsAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorState(message: e.toString()),
        data: (convs) {
          if (convs.isEmpty) {
            return const AppEmptyState(
              icon: Icons.forum_outlined,
              title: 'No conversations yet',
              subtitle: 'Open any ride details page and tap Message Driver to start chatting.',
            );
          }
          return ListView.separated(
            itemCount: convs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final conv = convs[index];
              final otherName = conv.otherParticipantName(user.uid);
              final unread = conv.unreadFor(user.uid);

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.navyPrimary,
                  child: Text(
                    Formatters.initials(otherName),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        otherName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (conv.updatedAt != null)
                      Text(
                        Formatters.time12h(conv.updatedAt!),
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conv.rideTitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.tealAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      conv.lastMessage.isEmpty ? 'Tap to start chatting' : conv.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                trailing: unread > 0
                    ? CircleAvatar(
                        radius: 11,
                        backgroundColor: AppColors.tealAccent,
                        child: Text(
                          '$unread',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      )
                    : null,
                onTap: () => context.push('/chat/${conv.id}'),
              );
            },
          );
        },
      ),
    );
  }
}
