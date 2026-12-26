import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/services/location_service.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';

void handleBottomTabNav(BuildContext context, RideFlowTab tab, {UserRole? activeRole}) {
  switch (tab) {
    case RideFlowTab.home:
      context.go(activeRole == UserRole.publisher ? '/driver-dashboard' : '/home');
    case RideFlowTab.search:
      context.push('/search-results');
    case RideFlowTab.publish:
      if (activeRole != UserRole.publisher) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Passengers cannot publish rides. Switch to the Publisher role to publish a ride.'),
            backgroundColor: RideFlowColors.dangerRed,
          ),
        );
        return;
      }
      context.push('/publish/step1');
    case RideFlowTab.chat:
      context.go('/chat');
    case RideFlowTab.profile:
      context.go('/profile');
  }
}

/// Screen 11: Passenger Home
class PassengerHomeScreen extends ConsumerStatefulWidget {
  const PassengerHomeScreen({super.key});

  @override
  ConsumerState<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends ConsumerState<PassengerHomeScreen> {
  @override
  void initState() {
    super.initState();
    // Prompt for Android runtime location permission on first home entry so nearby Indian locations auto-bias.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctrl = ref.read(rideFlowProvider);
      if (ctrl.locationPermission == LocationPermissionState.unknown) {
        ctrl.requestLocationPermissionAndFetch();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      bottomNavigationBar: RideFlowBottomBar(
        selectedTab: RideFlowTab.home,
        showPublishFab: false,
        onSelectTab: (tab) => handleBottomTabNav(context, tab, activeRole: ctrl.activeRole),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 8, 42),
                decoration: const BoxDecoration(
                  color: RideFlowColors.midnightNavy,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Row(
                        children: [
                          RideFlowLogoMark(size: 24),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text('RideFlow', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    RoleSwitcherPill(
                      activeRole: ctrl.activeRole,
                      onSelectRole: (role) async {
                        await ctrl.switchRole(role);
                        if (context.mounted) context.go(ctrl.routeForRole(role));
                      },
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
                      onPressed: () => context.push('/notifications'),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: -24,
                child: Material(
                  color: RideFlowColors.surface,
                  elevation: 6,
                  shadowColor: Colors.black.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: RideFlowColors.border),
                  ),
                  child: InkWell(
                    onTap: () => context.push('/search-locations'),
                    borderRadius: BorderRadius.circular(14),
                    child: const SizedBox(
                      height: 54,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Icon(Icons.search, color: RideFlowColors.royalBlue),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text('Search places...', style: TextStyle(color: RideFlowColors.textMuted, fontSize: 15)),
                            ),
                            Icon(Icons.tune, color: RideFlowColors.textSecondary, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          if (ctrl.userCurrentLocation != null || ctrl.locationPermission != LocationPermissionState.granted)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: RideFlowCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                color: ctrl.userCurrentLocation != null ? RideFlowColors.emeraldTint : RideFlowColors.amberTint,
                borderColor: ctrl.userCurrentLocation != null
                    ? RideFlowColors.emerald.withValues(alpha: 0.4)
                    : RideFlowColors.amber.withValues(alpha: 0.5),
                onTap: () {
                  if (ctrl.locationPermission == LocationPermissionState.deniedForever) {
                    ctrl.openAppLocationSettings();
                  } else {
                    ctrl.requestLocationPermissionAndFetch(applyAsOrigin: true);
                  }
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 24),
                  child: Row(
                    children: [
                      Icon(
                        ctrl.isLocatingUser
                            ? Icons.gps_not_fixed
                            : ctrl.userCurrentLocation != null
                                ? Icons.my_location_rounded
                                : Icons.location_off_outlined,
                        size: 18,
                        color: ctrl.userCurrentLocation != null ? RideFlowColors.emerald : RideFlowColors.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ctrl.isLocatingUser
                              ? 'Detecting your current Indian GPS location...'
                              : ctrl.userCurrentLocation != null
                                  ? 'Near ${ctrl.userCurrentLocation!.name}, ${ctrl.userCurrentLocation!.city} • Autofill sorted by distance'
                                  : 'Tap to allow Location Permission for nearby Indian pickup autofill',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ctrl.userCurrentLocation != null ? RideFlowColors.deepNavy : RideFlowColors.textPrimary,
                          ),
                        ),
                      ),
                      if (ctrl.userCurrentLocation == null)
                        const Icon(Icons.chevron_right, size: 18, color: RideFlowColors.textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: RideFlowCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    color: RideFlowColors.softBlueTint,
                    borderColor: RideFlowColors.softBlueBorder,
                    onTap: () => context.push('/passenger-trips'),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 36),
                      child: const Row(
                        children: [
                          Icon(Icons.confirmation_number_outlined, color: RideFlowColors.royalBlue, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('My Trips & OTP', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text('Upcoming • Past • Cancelled', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: RideFlowColors.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                RideFlowCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  color: RideFlowColors.dangerRedTint,
                  borderColor: RideFlowColors.dangerRed.withValues(alpha: 0.35),
                  onTap: () {
                    ctrl.triggerSos();
                    context.push('/emergency');
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 36),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sos_rounded, color: RideFlowColors.dangerRed, size: 22),
                        SizedBox(width: 4),
                        Text('SOS', style: TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.dangerRed, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (ctrl.popularRoutes.isNotEmpty) ...[
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Popular Routes', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => context.push('/search-results'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('See all', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 132,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: ctrl.popularRoutes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final route = ctrl.popularRoutes[idx];
                    return SizedBox(
                      width: 215,
                      child: RideFlowCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () {
                          ctrl.selectPopularRoute(route);
                          context.push('/search-results');
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${route.origin.city} → ${route.destination.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${route.activeRidesCount} rides • ${route.estimatedDuration}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                            ),
                            Row(
                              children: [
                                const Expanded(
                                  child: Row(
                                    children: [
                                      CircleAvatar(radius: 4, backgroundColor: RideFlowColors.emerald),
                                      SizedBox(width: 6),
                                      Flexible(
                                        child: Text('Daily rides', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: RideFlowColors.emerald, fontWeight: FontWeight.w600)),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  InrFormatter.formatWhole(route.startingPrice),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('Live Rides', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 10),
          if (ctrl.rides.where((r) => r.status == RideStatus.published || r.status == RideStatus.ongoing).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: RideFlowCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.directions_car_outlined, color: RideFlowColors.royalBlue),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text('No Live Rides Yet', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Once a Publisher creates a fleet, gets a vehicle & driver approved by Admin, and the Driver accepts the ride, live rides will appear here for booking.',
                      style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
            )
          else
            ...ctrl.rides
                .where((r) => r.status == RideStatus.published || r.status == RideStatus.ongoing)
                .map(
                  (ride) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: RideSummaryCard(ride: ride, onTap: () => context.push('/ride/${ride.id}')),
                  ),
                ),
        ],
      ),
    );
  }
}

class RideSummaryCard extends StatelessWidget {
  final Ride ride;
  final VoidCallback onTap;

  const RideSummaryCard({super.key, required this.ride, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return RideFlowCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          UserAvatarBadge(initials: ride.driver.initials, size: 46, isVerified: ride.driver.verification.isFullyVerified),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        ride.driver.fullName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.star_rounded, color: RideFlowColors.amber, size: 15),
                    Text(ride.driver.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${ride.origin.city} → ${ride.destination.city}',
                  style: const TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                ),
                Text(
                  '${ride.departureTime} • ${ride.durationText} • ${ride.availableSeats} seats left',
                  style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                InrFormatter.format(ride.pricePerSeat),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: RideFlowColors.textPrimary),
              ),
              const SizedBox(height: 4),
              StatusPill(
                text: ride.bookingMode == BookingMode.instant ? 'Instant' : 'Request',
                backgroundColor: ride.bookingMode == BookingMode.instant ? RideFlowColors.softBlueTint : RideFlowColors.surfaceVariant,
                textColor: ride.bookingMode == BookingMode.instant ? RideFlowColors.royalBlue : RideFlowColors.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Screen 12: Search Locations (BlaBlaCar / Uber / Ola-style Live Indian Autofill + GPS Current Location)
class SearchLocationsScreen extends ConsumerStatefulWidget {
  const SearchLocationsScreen({super.key});

  @override
  ConsumerState<SearchLocationsScreen> createState() => _SearchLocationsScreenState();
}

class _SearchLocationsScreenState extends ConsumerState<SearchLocationsScreen> {
  late final TextEditingController _originCtrl;
  late final TextEditingController _destCtrl;
  final FocusNode _originFocus = FocusNode();
  final FocusNode _destFocus = FocusNode();
  Timer? _debounce;
  bool _editingOrigin = true;
  String _activeQuery = '';

  @override
  void initState() {
    super.initState();
    final ctrl = ref.read(rideFlowProvider);
    final q = ctrl.searchQuery;
    _originCtrl = TextEditingController(text: q.origin != null ? '${q.origin!.name}, ${q.origin!.city}' : '');
    _destCtrl = TextEditingController(text: q.destination != null ? '${q.destination!.name}, ${q.destination!.city}' : '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ctrl.locationPermission == LocationPermissionState.unknown) {
        ctrl.requestLocationPermissionAndFetch();
      } else {
        ctrl.searchPlaces('');
      }
      _originFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _originCtrl.dispose();
    _destCtrl.dispose();
    _originFocus.dispose();
    _destFocus.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value, bool isOrigin) {
    setState(() {
      _editingOrigin = isOrigin;
      _activeQuery = value;
    });
    final ctrl = ref.read(rideFlowProvider);
    // Immediate local India filter + debounced live online India autocomplete
    _debounce?.cancel();
    if (value.trim().length < 2) {
      ctrl.searchPlaces(value);
      return;
    }
    // Instant local update right away
    ctrl.placeSuggestions = ctrl.locationService.filterLocalInstant(
      value,
      biasLat: ctrl.userCurrentLocation?.latitude,
      biasLng: ctrl.userCurrentLocation?.longitude,
    );
    _debounce = Timer(const Duration(milliseconds: 240), () {
      if (mounted) ctrl.searchPlaces(value);
    });
  }

  IconData _iconForPlace(LocationPoint p) {
    final lower = '${p.name} ${p.address}'.toLowerCase();
    if (lower.contains('airport') || lower.contains('csmia') || lower.contains('kempegowda')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('railway') || lower.contains('station') || lower.contains('junction')) {
      return Icons.train_rounded;
    }
    if (lower.contains('metro')) return Icons.subway_rounded;
    if (lower.contains('bus') || lower.contains('isbt') || lower.contains('terminal')) {
      return Icons.directions_bus_rounded;
    }
    return Icons.location_on_outlined;
  }

  Widget _highlightedTitle(String title, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: RideFlowColors.textPrimary));
    }
    final idx = title.toLowerCase().indexOf(q);
    if (idx < 0) {
      return Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: RideFlowColors.textPrimary));
    }
    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: const TextStyle(fontSize: 14, color: RideFlowColors.textPrimary, fontWeight: FontWeight.w500),
        children: [
          TextSpan(text: title.substring(0, idx)),
          TextSpan(
            text: title.substring(idx, idx + q.length),
            style: const TextStyle(fontWeight: FontWeight.w900, color: RideFlowColors.royalBlue),
          ),
          TextSpan(text: title.substring(idx + q.length)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final userLoc = ctrl.userCurrentLocation;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(
        title: 'Pickup & Drop-off',
        subtitle: _editingOrigin ? 'Searching Indian Pickup Points' : 'Searching Indian Drop Points',
        onBack: () => context.pop(),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: RideFlowCard(
                    padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                    borderColor: RideFlowColors.softBlueBorder,
                    child: Row(
                      children: [
                        // Uber / Ola style connected origin -> destination track
                        Column(
                          children: [
                            const Icon(Icons.radio_button_checked, color: RideFlowColors.emerald, size: 16),
                            Container(width: 2, height: 34, color: RideFlowColors.border),
                            const Icon(Icons.location_on, color: RideFlowColors.dangerRed, size: 18),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _originCtrl,
                                      focusNode: _originFocus,
                                      onTap: () {
                                        setState(() {
                                          _editingOrigin = true;
                                          _activeQuery = _originCtrl.text;
                                        });
                                        ctrl.searchPlaces(_originCtrl.text);
                                      },
                                      onChanged: (v) => _onQueryChanged(v, true),
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                      decoration: InputDecoration(
                                        hintText: 'Leaving from (e.g., BKC, Koramangala, HITEC...)',
                                        hintStyle: const TextStyle(fontSize: 13, color: RideFlowColors.textMuted, fontWeight: FontWeight.w400),
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                        suffixIcon: _originCtrl.text.isNotEmpty
                                            ? IconButton(
                                                tooltip: 'Clear pickup point',
                                                icon: const Icon(Icons.close, size: 16, color: RideFlowColors.textMuted),
                                                onPressed: () {
                                                  _originCtrl.clear();
                                                  _onQueryChanged('', true);
                                                },
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 1),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _destCtrl,
                                      focusNode: _destFocus,
                                      onTap: () {
                                        setState(() {
                                          _editingOrigin = false;
                                          _activeQuery = _destCtrl.text;
                                        });
                                        ctrl.searchPlaces(_destCtrl.text);
                                      },
                                      onChanged: (v) => _onQueryChanged(v, false),
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                      decoration: InputDecoration(
                                        hintText: 'Going to (e.g., Pune, Mysuru, Jaipur, Airport...)',
                                        hintStyle: const TextStyle(fontSize: 13, color: RideFlowColors.textMuted, fontWeight: FontWeight.w400),
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                        suffixIcon: _destCtrl.text.isNotEmpty
                                            ? IconButton(
                                                tooltip: 'Clear drop-off point',
                                                icon: const Icon(Icons.close, size: 16, color: RideFlowColors.textMuted),
                                                onPressed: () {
                                                  _destCtrl.clear();
                                                  _onQueryChanged('', false);
                                                },
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Swap Pickup & Drop-off',
                          icon: const Icon(Icons.swap_vert_rounded, color: RideFlowColors.royalBlue),
                          onPressed: () {
                            final oldO = _originCtrl.text;
                            _originCtrl.text = _destCtrl.text;
                            _destCtrl.text = oldO;
                            ctrl.swapOriginAndDestination();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                if (ctrl.isSearchingPlaces)
                  const LinearProgressIndicator(minHeight: 2, color: RideFlowColors.royalBlue, backgroundColor: RideFlowColors.softBlueTint),

                // BlaBlaCar / Uber / Ola "Use Current Location" + Location Permission Prompt
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: RideFlowColors.softBlueTint,
                    child: ctrl.isLocatingUser
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location_rounded, color: RideFlowColors.royalBlue, size: 18),
                  ),
                  title: Text(
                    ctrl.isLocatingUser ? 'Detecting GPS location...' : 'Use Current Location',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: RideFlowColors.royalBlueDark),
                  ),
                  subtitle: Text(
                    userLoc != null
                        ? '${userLoc.name}, ${userLoc.city}'
                        : (ctrl.locationStatusMessage ?? 'Grant location permission for accurate Indian autofill'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                  ),
                  trailing: ctrl.locationPermission == LocationPermissionState.deniedForever
                      ? TextButton(
                          onPressed: ctrl.openAppLocationSettings,
                          child: const Text('Settings', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        )
                      : const Icon(Icons.gps_fixed, color: RideFlowColors.royalBlue, size: 18),
                  onTap: () async {
                    final loc = await ctrl.requestLocationPermissionAndFetch(applyAsOrigin: _editingOrigin);
                    if (!mounted || loc == null) return;
                    if (_editingOrigin) {
                      _originCtrl.text = '${loc.name}, ${loc.city}';
                      ctrl.selectOrigin(loc);
                      setState(() => _editingOrigin = false);
                      _destFocus.requestFocus();
                    } else {
                      _destCtrl.text = '${loc.name}, ${loc.city}';
                      ctrl.selectDestination(loc);
                    }
                  },
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _activeQuery.trim().isEmpty
                              ? (userLoc != null ? 'Nearby Indian Hubs & Popular Stops' : 'Popular Indian Pickup & Drop Points')
                              : 'Autofill Matches in India (${ctrl.placeSuggestions.length})',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: RideFlowColors.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.35,
                        child: TextButton.icon(
                          onPressed: () => context.push(_editingOrigin ? '/pickup-selection' : '/destination-selection'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          icon: const Icon(Icons.map_outlined, size: 15, color: RideFlowColors.royalBlue),
                          label: const Text('Pick on Map', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlue)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (ctrl.placeSuggestions.isEmpty && _activeQuery.trim().isNotEmpty && !ctrl.isSearchingPlaces)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: RideFlowCard(
                      color: RideFlowColors.amberTint,
                      borderColor: RideFlowColors.amber,
                      child: Text(
                        ctrl.locationService.lastSearchError ??
                            'No matching Indian locations found for "$_activeQuery". Try a nearby city or pin directly on the map.',
                        style: const TextStyle(fontSize: 12, color: RideFlowColors.textPrimary),
                      ),
                    ),
                  ),
                for (int idx = 0; idx < ctrl.placeSuggestions.length; idx++) ...[
                  if (idx > 0) const Divider(indent: 66, endIndent: 16, height: 1),
                  Builder(
                    builder: (_) {
                      final place = ctrl.placeSuggestions[idx];
                      final dist = ctrl.locationService.formatDistanceFrom(
                        place,
                        fromLat: userLoc?.latitude,
                        fromLng: userLoc?.longitude,
                      );
                      return ListTile(
                        leading: CircleAvatar(
                          radius: 19,
                          backgroundColor: RideFlowColors.surfaceVariant,
                          child: Icon(_iconForPlace(place), color: RideFlowColors.deepNavy, size: 18),
                        ),
                        title: _highlightedTitle('${place.name}, ${place.city}', _activeQuery),
                        subtitle: Text(
                          place.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                        ),
                        trailing: dist != null
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: RideFlowColors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(50),
                                ),
                                child: Text(dist, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.textSecondary)),
                              )
                            : const Icon(Icons.north_west_rounded, size: 16, color: RideFlowColors.textMuted),
                        onTap: () {
                          if (_editingOrigin) {
                            _originCtrl.text = '${place.name}, ${place.city}';
                            ctrl.selectOrigin(place);
                            setState(() {
                              _editingOrigin = false;
                              _activeQuery = '';
                            });
                            ctrl.searchPlaces('');
                            _destFocus.requestFocus();
                          } else {
                            _destCtrl.text = '${place.name}, ${place.city}';
                            ctrl.selectDestination(place);
                            FocusScope.of(context).unfocus();
                          }
                        },
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.35,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: RideFlowOutlinedButton(
                        text: 'Pin on Map',
                        icon: Icons.map_outlined,
                        onPressed: () => context.push('/pickup-selection'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: RideFlowPrimaryButton(
                        text: 'Next: Date & Seats',
                        style: RideFlowButtonStyle.royalBlue,
                        onPressed: () => context.push('/date-time'),
                      ),
                    ),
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

/// Screen 13: Pickup Selection (Live flutter_map + Blue Halo + Tap-to-Pick)
class PickupSelectionScreen extends ConsumerWidget {
  const PickupSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final pickup = ctrl.searchQuery.origin ?? LocationService.curatedIndianPlaces.first;

    return Scaffold(
      body: Stack(
        children: [
          InteractiveRideMap(
            originLat: pickup.latitude,
            originLng: pickup.longitude,
            showPickupHalo: true,
            showRouteLine: false,
            onMapTap: (lat, lng) => ctrl.selectOriginLatLng(lat, lng),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: Colors.white,
                elevation: 5,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      GestureDetector(onTap: () => safePopOrGo(context), child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => context.push('/search-locations'),
                          child: Text(pickup.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => ctrl.requestLocationPermissionAndFetch(applyAsOrigin: true),
                        child: ctrl.isLocatingUser
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.my_location, color: RideFlowColors.royalBlue, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, -4))],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Pickup Selection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const CircleAvatar(radius: 6, backgroundColor: RideFlowColors.royalBlue),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pickup.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(pickup.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    RideFlowPrimaryButton(
                      text: 'Next',
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () {
                        ctrl.selectOrigin(pickup);
                        context.push('/destination-selection');
                      },
                    ),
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

/// Screen 14: Destination Selection (Live flutter_map + Route Polyline + Tap-to-Pick)
class DestinationSelectionScreen extends ConsumerWidget {
  const DestinationSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final pickup = ctrl.searchQuery.origin ?? LocationService.curatedIndianPlaces.first;
    final dest = ctrl.searchQuery.destination ?? LocationService.curatedIndianPlaces[2];

    return Scaffold(
      body: Stack(
        children: [
          InteractiveRideMap(
            originLat: pickup.latitude,
            originLng: pickup.longitude,
            destLat: dest.latitude,
            destLng: dest.longitude,
            showPickupHalo: false,
            showRouteLine: true,
            onMapTap: (lat, lng) => ctrl.selectDestinationLatLng(lat, lng),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: Colors.white,
                elevation: 5,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      GestureDetector(onTap: () => safePopOrGo(context), child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(dest.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                      const Icon(Icons.flag, color: RideFlowColors.dangerRed, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, -4))],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Destination Selection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const CircleAvatar(radius: 6, backgroundColor: RideFlowColors.dangerRed),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(dest.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(dest.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    RideFlowPrimaryButton(
                      text: 'Next',
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () {
                        ctrl.selectDestination(dest);
                        context.push('/date-time');
                      },
                    ),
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

/// Screen 15: Date & Time Selection
class DateTimeSelectionScreen extends ConsumerStatefulWidget {
  const DateTimeSelectionScreen({super.key});

  @override
  ConsumerState<DateTimeSelectionScreen> createState() => _DateTimeSelectionScreenState();
}

class _DateTimeSelectionScreenState extends ConsumerState<DateTimeSelectionScreen> {
  int _selectedDay = 20;
  TimePreference _pref = TimePreference.morning;

  @override
  Widget build(BuildContext context) {
    const days = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Date & Time', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(Icons.chevron_left, color: RideFlowColors.textSecondary),
                      Text('December 2026', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      Icon(Icons.chevron_right, color: RideFlowColors.textSecondary),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: days
                        .map((d) => Expanded(
                              child: Center(child: Text(d, style: const TextStyle(fontSize: 12, color: RideFlowColors.textMuted))),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 6, crossAxisSpacing: 6),
                    itemCount: 31,
                    itemBuilder: (_, idx) {
                      final day = idx + 1;
                      final active = day == _selectedDay;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedDay = day),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active ? RideFlowColors.royalBlue : Colors.transparent,
                          ),
                          child: Text(
                            '$day',
                            style: TextStyle(
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? Colors.white : RideFlowColors.textPrimary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text('Preferences', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(
                    children: TimePreference.values.map((tp) {
                      final active = tp == _pref;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GestureDetector(
                            onTap: () => setState(() => _pref = tp),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active ? RideFlowColors.softBlueTint : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: active ? RideFlowColors.royalBlue : RideFlowColors.border, width: active ? 1.5 : 1),
                              ),
                              child: Text(
                                tp.label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: active ? RideFlowColors.royalBlue : RideFlowColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: RideFlowPrimaryButton(
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).updateDateAndTime('Dec $_selectedDay, 2026', _pref);
                  context.push('/passenger-count');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 16: Passenger Count Selection (Seats stepper + Infant & Luggage toggles matching Atlas Screen 16)
class PassengerCountScreen extends ConsumerStatefulWidget {
  const PassengerCountScreen({super.key});

  @override
  ConsumerState<PassengerCountScreen> createState() => _PassengerCountScreenState();
}

class _PassengerCountScreenState extends ConsumerState<PassengerCountScreen> {
  int _count = 2;
  bool _infant = false;
  bool _luggage = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Passenger Count Selection', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _StepperCircle(
                        icon: Icons.remove,
                        semanticsLabel: 'Decrease seats',
                        onTap: () => setState(() => _count = (_count - 1).clamp(1, 4)),
                      ),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Column(
                            children: [
                              Text('$_count', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
                              const Text('Seats', style: TextStyle(color: RideFlowColors.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                      _StepperCircle(
                        icon: Icons.add,
                        semanticsLabel: 'Increase seats',
                        onTap: () => setState(() => _count = (_count + 1).clamp(1, 4)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  RideFlowCard(
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _infant,
                          onChanged: (v) => setState(() => _infant = v),
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.child_care_rounded, color: RideFlowColors.royalBlue),
                          title: const Text('Infant / Child Seat', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('Travelling with an infant', style: TextStyle(fontSize: 12)),
                        ),
                        const Divider(),
                        SwitchListTile(
                          value: _luggage,
                          onChanged: (v) => setState(() => _luggage = v),
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.luggage_rounded, color: RideFlowColors.royalBlue),
                          title: const Text('Luggage', style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('Need trunk space for suitcases', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: RideFlowPrimaryButton(
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).updatePassengerCount(_count, _infant, _luggage);
                  context.push('/search-results');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperCircle extends StatelessWidget {
  final IconData icon;
  final String semanticsLabel;
  final VoidCallback onTap;
  const _StepperCircle({required this.icon, required this.semanticsLabel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.softBlueTint),
          child: Icon(icon, color: RideFlowColors.royalBlue),
        ),
      ),
    );
  }
}

/// Screen 17: Search Results List
class SearchResultsListScreen extends ConsumerWidget {
  const SearchResultsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final q = ctrl.searchQuery;
    final results = ctrl.filteredRides;
    final title = (q.origin != null && q.destination != null) ? '${q.origin!.city} → ${q.destination!.city}' : 'Available Rides';

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(
        title: title,
        subtitle: '${q.date} • ${q.passengerCount} seat(s)',
        onBack: () => context.pop(),
        trailing: IconButton(
          icon: const Icon(Icons.map_outlined, color: RideFlowColors.royalBlue),
          onPressed: () => context.push('/map-search'),
        ),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.tune, size: 16, color: RideFlowColors.royalBlue),
                  label: const Text('Filters', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600)),
                  backgroundColor: RideFlowColors.softBlueTint,
                  side: const BorderSide(color: RideFlowColors.softBlueBorder),
                  onPressed: () => context.push('/search-filters'),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.swap_vert, size: 16),
                  label: Text('Sort: ${q.sortOption.label}'),
                  onPressed: () => context.push('/sort-options'),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  selected: q.filter.verifiedDriversOnly,
                  label: const Text('Verified Only'),
                  onSelected: (v) => ctrl.updateFilter(q.filter.copyWith(verifiedDriversOnly: v)),
                ),
              ],
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search_off, size: 48, color: RideFlowColors.textMuted),
                        const SizedBox(height: 10),
                        const Text('No rides matched your filters'),
                        TextButton(
                          onPressed: () => ctrl.updateFilter(const SearchFilter()),
                          child: const Text('Reset Filters', style: TextStyle(color: RideFlowColors.royalBlue)),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, idx) => RideSummaryCard(
                      ride: results[idx],
                      onTap: () => context.push('/ride/${results[idx].id}'),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
