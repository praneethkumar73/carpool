import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/authentication/providers/auth_providers.dart';
import '../../features/bookings/screens/my_rides_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/publish/screens/publish_ride_screen.dart';
import '../../features/rides/providers/ride_providers.dart';
import '../../features/search/screens/search_rides_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _selectedIndex = 0;
  String? _registeredFcmUid;

  void _setTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(firebaseAuthStateProvider).valueOrNull;
    if (user != null && _registeredFcmUid != user.uid) {
      _registeredFcmUid = user.uid;
      ref.read(fcmServiceProvider).registerDeviceToken(user.uid);
    }

    final convs = ref.watch(conversationsProvider).valueOrNull ?? const [];
    final unreadTotal = user == null
        ? 0
        : convs.fold<int>(0, (sum, c) => sum + c.unreadFor(user.uid));

    final screens = [
      HomeScreen(onNavigateTab: _setTab),
      const SearchRidesScreen(),
      const PublishRideScreen(),
      const MyRidesScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.small(
              tooltip: 'Messages',
              onPressed: () => context.push('/messages'),
              child: Badge(
                isLabelVisible: unreadTotal > 0,
                label: Text('$unreadTotal'),
                child: const Icon(Icons.chat_bubble_outline),
              ),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _setTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Publish',
          ),
          NavigationDestination(
            icon: Icon(Icons.luggage_outlined),
            selectedIcon: Icon(Icons.luggage),
            label: 'My Rides',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
