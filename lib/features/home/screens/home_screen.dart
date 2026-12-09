import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/repositories/ride_repository.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';
import '../../rides/widgets/ride_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.onNavigateTab});
  final void Function(int index) onNavigateTab;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  DateTime _travelDate = DateTime.now();
  DateTime? _returnDate;
  int _passengers = 1;
  List<String> _recentSearches = [];

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
  }

  @override
  void dispose() {
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _recentSearches = prefs.getStringList('recent_searches') ?? [];
    });
  }

  Future<void> _saveRecentSearch(String from, String to) async {
    if (from.trim().isEmpty && to.trim().isEmpty) return;
    final label = '${from.trim().isEmpty ? 'Anywhere' : from.trim()} → ${to.trim().isEmpty ? 'Anywhere' : to.trim()}';
    final updated = [label, ..._recentSearches.where((e) => e != label)].take(5).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('recent_searches', updated);
    if (mounted) setState(() => _recentSearches = updated);
  }

  void _executeSearch() {
    final from = _fromController.text.trim();
    final to = _toController.text.trim();
    _saveRecentSearch(from, to);
    ref.read(activeSearchFilterProvider.notifier).state = RideSearchFilter(
      fromCity: from,
      toCity: to,
      travelDate: _travelDate,
      passengers: _passengers,
    );
    widget.onNavigateTab(1); // Switch to Search tab
  }

  Future<void> _pickDate({required bool isReturn}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isReturn ? (_returnDate ?? _travelDate) : _travelDate,
      firstDate: DateTime.now().subtract(const Duration(hours: 1)),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked == null) return;
    setState(() {
      if (isReturn) {
        _returnDate = picked;
      } else {
        _travelDate = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final upcomingRidesAsync = ref.watch(upcomingRidesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.navyPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.directions_car, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Text(AppConstants.appName),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications & Ride Alerts',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => widget.onNavigateTab(4),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.tealSoft,
                backgroundImage: profile?.photoUrl != null
                    ? NetworkImage(profile!.photoUrl!)
                    : null,
                child: profile?.photoUrl == null
                    ? Text(
                        Formatters.initials(profile?.fullName ?? 'RF'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyPrimary,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(upcomingRidesStreamProvider),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Hero Search Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.navyPrimary, AppColors.navyLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Where are you heading today?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Verified co-travellers • Transparent INR cost sharing',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _fromController,
                    decoration: InputDecoration(
                      hintText: 'Leaving from (e.g. Bengaluru)',
                      prefixIcon: const Icon(Icons.trip_origin, color: AppColors.tealAccent),
                      suffixIcon: IconButton(
                        tooltip: 'Swap cities',
                        icon: const Icon(Icons.swap_vert),
                        onPressed: () {
                          final tmp = _fromController.text;
                          _fromController.text = _toController.text;
                          _toController.text = tmp;
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _toController,
                    decoration: const InputDecoration(
                      hintText: 'Going to (e.g. Mysuru)',
                      prefixIcon: Icon(Icons.location_on, color: AppColors.navyPrimary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _DateChipButton(
                          label: Formatters.dateShort(_travelDate),
                          icon: Icons.calendar_today_outlined,
                          onTap: () => _pickDate(isReturn: false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DateChipButton(
                          label: _returnDate == null
                              ? '+ Return (opt)'
                              : Formatters.dateShort(_returnDate!),
                          icon: Icons.event_repeat,
                          onTap: () => _pickDate(isReturn: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.person_outline, color: AppColors.navyPrimary),
                        const SizedBox(width: 10),
                        Text(
                          '$_passengers Passenger${_passengers > 1 ? 's' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: _passengers > 1
                              ? () => setState(() => _passengers--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        IconButton(
                          onPressed: _passengers < 6
                              ? () => setState(() => _passengers++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: FilledButton.icon(
                          onPressed: _executeSearch,
                          icon: const Icon(Icons.search),
                          label: const Text('Search Rides'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.navyPrimary,
                          ),
                          onPressed: () => widget.onNavigateTab(2),
                          icon: const Icon(Icons.add),
                          label: const Text('Publish'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Recent Searches
            if (_recentSearches.isNotEmpty) ...[
              const SizedBox(height: 22),
              const Text(
                'Recent Searches',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _recentSearches.map((item) {
                  return ActionChip(
                    avatar: const Icon(Icons.history, size: 16),
                    label: Text(item),
                    onPressed: () {
                      final parts = item.split(' → ');
                      if (parts.length == 2) {
                        _fromController.text = parts[0] == 'Anywhere' ? '' : parts[0];
                        _toController.text = parts[1] == 'Anywhere' ? '' : parts[1];
                        _executeSearch();
                      }
                    },
                  );
                }).toList(),
              ),
            ],

            // Popular Indian Routes
            const SizedBox(height: 22),
            const Text(
              'Popular Intercity Corridors',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 98,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: AppConstants.popularIndianRoutes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final route = AppConstants.popularIndianRoutes[idx];
                  return SizedBox(
                    width: 215,
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          _fromController.text = route['from']!;
                          _toController.text = route['to']!;
                          _executeSearch();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${route['from']} → ${route['to']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    route['distance']!,
                                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                  ),
                                  Text(
                                    'From ₹${route['avgPrice']}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.tealAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Live Firestore Upcoming / Recommended Rides
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Upcoming & Recommended Rides',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(activeSearchFilterProvider.notifier).state =
                        const RideSearchFilter();
                    widget.onNavigateTab(1);
                  },
                  child: const Text('See all'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            upcomingRidesAsync.when(
              loading: () => const AppLoadingView(message: 'Fetching live rides...'),
              error: (err, _) => AppErrorState(
                message: 'Could not load rides: $err',
                onRetry: () => ref.invalidate(upcomingRidesStreamProvider),
              ),
              data: (rides) {
                if (rides.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.directions_car_outlined,
                    title: 'No upcoming rides yet',
                    subtitle: 'Be the first to publish a ride on this corridor or create a ride alert.',
                    actionLabel: 'Publish a Ride',
                    onAction: () => widget.onNavigateTab(2),
                  );
                }
                return Column(
                  children: rides
                      .map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: RideCard(
                              ride: r,
                              onTap: () => context.push('/ride/${r.id}'),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DateChipButton extends StatelessWidget {
  const _DateChipButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: AppColors.navyPrimary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
