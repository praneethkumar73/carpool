import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/firestore_paths.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(firebaseAuthStateProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications & Alerts')),
        body: const AppEmptyState(
          icon: Icons.notifications_off_outlined,
          title: 'Sign in required',
          subtitle: 'Log in to manage your booking notifications and saved route alerts.',
        ),
      );
    }

    final alertsAsync = ref.watch(rideAlertsProvider);
    final notifStream = FirebaseFirestore.instance
        .collection(FirestorePaths.userNotificationCollection(user.uid))
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications & Ride Alerts')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Active Matching Ride Alerts',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          alertsAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Error: $e'),
            data: (alerts) {
              if (alerts.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'No active ride alerts. Tap the bell icon in Search Rides to get notified when a matching driver publishes a trip.',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ),
                );
              }
              return Column(
                children: alerts
                    .map((a) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.notifications_active, color: AppColors.tealAccent),
                            title: Text('${a.fromCity.toUpperCase()} → ${a.toCity.toUpperCase()}'),
                            subtitle: Text(
                              '${Formatters.dateShort(a.travelDate)} • ${a.seatsNeeded} seat(s)',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.error),
                              onPressed: () => ref
                                  .read(chatSocialRepositoryProvider)
                                  .deleteRideAlert(a.id),
                            ),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 20),
          const Text(
            'Recent Notifications',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: notifStream,
            builder: (context, snap) {
              if (!snap.hasData) return const AppLoadingView();
              final docs = snap.data!.docs;
              if (docs.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.notifications_none,
                  title: 'All caught up',
                  subtitle: 'Booking confirmations, payment receipts, and trip updates appear here.',
                );
              }
              return Column(
                children: docs.map((d) {
                  final data = d.data();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.circle_notifications, color: AppColors.navyPrimary),
                      title: Text((data['title'] ?? 'RideFlow Update') as String),
                      subtitle: Text((data['body'] ?? '') as String),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
