import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
import 'search_screens_part1.dart';

/// Screen 18: Search Filters (Flexible INR Price Filter)
class SearchFiltersScreen extends ConsumerStatefulWidget {
  const SearchFiltersScreen({super.key});

  @override
  ConsumerState<SearchFiltersScreen> createState() => _SearchFiltersScreenState();
}

class _SearchFiltersScreenState extends ConsumerState<SearchFiltersScreen> {
  static const double _sliderMax = 10000;
  late RangeValues _priceRange;
  late bool _verifiedOnly;
  LuggageSize? _luggage;
  late Set<CarType> _carTypes;

  @override
  void initState() {
    super.initState();
    final f = ref.read(rideFlowProvider).searchQuery.filter;
    _priceRange = RangeValues(f.minPrice.clamp(0, _sliderMax), f.maxPrice.clamp(0, _sliderMax));
    _verifiedOnly = f.verifiedDriversOnly;
    _luggage = f.luggageSize;
    _carTypes = {...f.carTypes};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Search Filters', isClose: true, onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Price Range', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(
                      _priceRange.end >= _sliderMax
                          ? '₹${_priceRange.start.round()} – Any'
                          : '₹${_priceRange.start.round()} – ₹${_priceRange.end.round()}',
                      style: const TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                RangeSlider(
                  values: _priceRange,
                  min: 0,
                  max: _sliderMax,
                  divisions: 50,
                  activeColor: RideFlowColors.royalBlue,
                  onChanged: (v) => setState(() => _priceRange = v),
                ),
                const SizedBox(height: 16),
                const Text('Departure Time', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: RideFlowCard(padding: const EdgeInsets.all(12), child: const Text('06:00 AM')),
                    ),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('to')),
                    Expanded(
                      child: RideFlowCard(padding: const EdgeInsets.all(12), child: const Text('10:00 PM')),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                CheckboxListTile(
                  value: _verifiedOnly,
                  onChanged: (v) => setState(() => _verifiedOnly = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  activeColor: RideFlowColors.royalBlue,
                  title: const Text('Verified Driver', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Aadhaar / ID & phone verified only', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(height: 12),
                const Text('Luggage', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: LuggageSize.values.map((size) {
                    return FilterChip(
                      selected: _luggage == size,
                      label: Text(size.label),
                      onSelected: (sel) => setState(() => _luggage = sel ? size : null),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text('Car Type', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: CarType.values.map((type) {
                    final active = _carTypes.contains(type);
                    return FilterChip(
                      selected: active,
                      label: Text(type.label),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _carTypes.add(type);
                        } else {
                          _carTypes.remove(type);
                        }
                      }),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Row(
                children: [
                  Expanded(
                    child: RideFlowOutlinedButton(
                      text: 'Cancel',
                      onPressed: () {
                        ref.read(rideFlowProvider).updateFilter(const SearchFilter());
                        context.pop();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: RideFlowPrimaryButton(
                      text: 'Save',
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () {
                        ref.read(rideFlowProvider).updateFilter(
                              SearchFilter(
                                minPrice: _priceRange.start,
                                maxPrice: _priceRange.end >= _sliderMax ? 100000 : _priceRange.end,
                                verifiedDriversOnly: _verifiedOnly,
                                luggageSize: _luggage,
                                carTypes: _carTypes,
                              ),
                            );
                        context.pop();
                      },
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

/// Screen 19: Sort Options
class SortOptionsScreen extends ConsumerWidget {
  const SortOptionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final selected = ctrl.searchQuery.sortOption;

    final icons = {
      SortOption.cheapest: Icons.currency_rupee_rounded,
      SortOption.earliest: Icons.schedule_rounded,
      SortOption.highestRating: Icons.star_rounded,
      SortOption.shortestRoute: Icons.near_me_rounded,
    };

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Sort Options', isClose: true, onBack: () => context.pop()),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: SortOption.values.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, idx) {
          final opt = SortOption.values[idx];
          return SelectableOptionCard(
            title: opt.label,
            subtitle: opt.description,
            selected: opt == selected,
            icon: icons[opt],
            onTap: () {
              ctrl.updateSort(opt);
              context.pop();
            },
          );
        },
      ),
    );
  }
}

/// Screen 20: Map-Based Search
class MapBasedSearchScreen extends ConsumerStatefulWidget {
  const MapBasedSearchScreen({super.key});

  @override
  ConsumerState<MapBasedSearchScreen> createState() => _MapBasedSearchScreenState();
}

class _MapBasedSearchScreenState extends ConsumerState<MapBasedSearchScreen> {
  int _selectedIdx = 0;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final rides = ctrl.filteredRides.isNotEmpty ? ctrl.filteredRides : ctrl.rides;
    if (rides.isEmpty) {
      final lat = ctrl.userCurrentLocation?.latitude ?? 20.5937;
      final lng = ctrl.userCurrentLocation?.longitude ?? 78.9629;
      return Scaffold(
        body: Stack(
          children: [
            InteractiveRideMap(
              originLat: lat,
              originLng: lng,
              destLat: lat,
              destLng: lng,
              showRouteLine: false,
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
                        GestureDetector(onTap: () => context.pop(), child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18)),
                        const SizedBox(width: 12),
                        const Expanded(child: Text('Map Search', style: TextStyle(fontWeight: FontWeight.w700))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: RideFlowCard(
                    child: Text(
                      'No live rides available on the map yet. Publish a ride from Publisher Hub and accept it as Driver.',
                      style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final ride = rides[_selectedIdx.clamp(0, rides.length - 1)];

    return Scaffold(
      body: Stack(
        children: [
          InteractiveRideMap(
            originLat: ride.origin.latitude,
            originLng: ride.origin.longitude,
            destLat: ride.destination.latitude,
            destLng: ride.destination.longitude,
            showRouteLine: true,
            showCarPins: true,
            carPrices: rides.take(3).map((r) => InrFormatter.formatWhole(r.pricePerSeat)).toList(),
            selectedCarIndex: _selectedIdx,
            onCarPinClick: (i) => setState(() => _selectedIdx = i),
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
                      GestureDetector(onTap: () => context.pop(), child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('${ride.origin.city} → ${ride.destination.city}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      GestureDetector(
                        onTap: () => context.pop(),
                        child: const Icon(Icons.format_list_bulleted, color: RideFlowColors.royalBlue),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: RideSummaryCard(ride: ride, onTap: () => context.push('/ride/${ride.id}')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 21: Ride Details Page
class RideDetailsScreen extends ConsumerWidget {
  final String rideId;
  const RideDetailsScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(rideId);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Ride Details Page', onBack: () => context.pop()),
      bottomNavigationBar: Container(
        color: RideFlowColors.surface,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(InrFormatter.format(ride.pricePerSeat), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    Text('per seat • ${ride.availableSeats} available', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 175,
                child: ctrl.activeRole == UserRole.publisher
                    ? RideFlowPrimaryButton(
                        text: 'Switch to Passenger',
                        style: RideFlowButtonStyle.deepNavy,
                        onPressed: () async {
                          await ctrl.switchRole(UserRole.passenger);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Switched to Passenger role — you can now select seats & book.')),
                            );
                          }
                        },
                      )
                    : RideFlowPrimaryButton(
                        text: 'Select Seat',
                        style: RideFlowButtonStyle.royalBlue,
                        onPressed: (ride.status == RideStatus.published || ride.status == RideStatus.ongoing) && ride.availableSeats > 0
                            ? () {
                                ctrl.resetSelectedSeatsForRide(ride);
                                context.push('/seat-selection/${ride.id}');
                              }
                            : null,
                      ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RideFlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ride.departureDate, style: const TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        const CircleAvatar(radius: 6, backgroundColor: RideFlowColors.royalBlue),
                        Container(width: 2, height: 42, color: RideFlowColors.border),
                        if (ride.intermediateStops.isNotEmpty) ...[
                          const CircleAvatar(radius: 4, backgroundColor: RideFlowColors.textMuted),
                          Container(width: 2, height: 32, color: RideFlowColors.border),
                        ],
                        const CircleAvatar(radius: 6, backgroundColor: RideFlowColors.deepNavy),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${ride.departureTime} • ${ride.origin.city}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(ride.origin.address, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          if (ride.intermediateStops.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text('Stopover: ${ride.intermediateStops.first.name}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                          ],
                          const SizedBox(height: 14),
                          Text('${ride.arrivalTime} • ${ride.destination.city}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(ride.destination.address, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          RideFlowCard(
            onTap: () => context.push('/driver-profile/${ride.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatarBadge(initials: ride.driver.initials, size: 50, isVerified: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ride.driver.fullName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          Row(
                            children: [
                              const Icon(Icons.star_rounded, color: RideFlowColors.amber, size: 15),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${ride.driver.rating} (${ride.driver.reviewCount} reviews)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chat_bubble_outline, color: RideFlowColors.royalBlue),
                      onPressed: () {
                        final th = ctrl.openOrCreateThread(ride.driver.id, ride.driver.fullName, '${ride.origin.city} → ${ride.destination.city}');
                        context.push('/chat/${th.id}');
                      },
                    ),
                    const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
                  ],
                ),
                if (ride.tripNote.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(ride.tripNote, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          RideFlowCard(
            onTap: () => context.push('/vehicle-details/${ride.id}'),
            child: Row(
              children: [
                const VehicleShowcaseGraphic(width: 78, height: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Vehicle Details', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                      Text('${ride.vehicle.displayName} (${ride.vehicle.year})', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${ride.vehicle.color} • ${ride.vehicle.licensePlate}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
              ],
            ),
          ),
          const SizedBox(height: 12),
          RideFlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Co-travelers', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  children: ride.coTravelers
                      .map((name) => Column(
                            children: [
                              UserAvatarBadge(initials: name, size: 38),
                              const SizedBox(height: 4),
                              Text(name, style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                            ],
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 22: Driver Public Profile
class DriverPublicProfileScreen extends ConsumerWidget {
  final String rideId;
  const DriverPublicProfileScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(rideId);
    final driver = ride.driver;
    final v = driver.verification;
    final isGovIdVerified = v.governmentIdStatus == VerificationStatus.verified &&
        v.driverLicenseStatus == VerificationStatus.verified;
    final isVerifiedDriver = v.isFullyVerified;
    final contactLabel = (v.phoneVerified && v.emailVerified)
        ? 'Phone & Email Verified'
        : v.phoneVerified
            ? 'Phone Verified • Email Pending'
            : v.emailVerified
                ? 'Email Verified • Phone Pending'
                : 'Phone & Email Verification Pending';

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: Column(
        children: [
          SizedBox(
            height: 170,
            child: Stack(
              children: [
                Container(
                  height: 120,
                  width: double.infinity,
                  color: RideFlowColors.softBlueTint,
                  alignment: Alignment.topLeft,
                  padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 4, left: 6),
                  child: IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    onPressed: () => context.pop(),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: UserAvatarBadge(initials: driver.initials, size: 88, isVerified: isVerifiedDriver),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              children: [
                Center(child: Text(driver.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                const SizedBox(height: 6),
                Center(
                  child: StatusPill(
                    text: isVerifiedDriver ? 'Verified Driver' : 'Verification Pending',
                    backgroundColor: isVerifiedDriver ? RideFlowColors.softBlueTint : RideFlowColors.amberTint,
                    textColor: isVerifiedDriver ? RideFlowColors.royalBlue : RideFlowColors.amber,
                  ),
                ),
                const SizedBox(height: 18),
                RideFlowCard(
                  child: Column(
                    children: [
                      _CheckLine(
                        isGovIdVerified ? Icons.verified_user : Icons.hourglass_top_rounded,
                        isGovIdVerified
                            ? 'Government ID (Aadhaar / DL) Verified'
                            : 'Government ID (Aadhaar / DL) Pending Verification',
                      ),
                      const SizedBox(height: 10),
                      _CheckLine(
                        (v.phoneVerified && v.emailVerified) ? Icons.mark_email_read : Icons.pending_outlined,
                        contactLabel,
                      ),
                      const SizedBox(height: 10),
                      _CheckLine(Icons.directions_car, '${driver.ridesPublished} Trips • Member since ${driver.memberSince}'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                RideFlowCard(
                  onTap: () => context.push('/ratings'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Reviews', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          Row(
                            children: [
                              ...List.generate(5, (_) => const Icon(Icons.star_rounded, color: RideFlowColors.amber, size: 16)),
                              const SizedBox(width: 4),
                              Text('${driver.rating}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(driver.bio, style: const TextStyle(color: RideFlowColors.textSecondary, height: 1.4)),
                      const SizedBox(height: 10),
                      Text('Trip Reviews (${driver.reviewCount}) →', style: const TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Message Driver',
                icon: Icons.chat_bubble_outline,
                style: RideFlowButtonStyle.royalBlue,
                onPressed: () {
                  final th = ctrl.openOrCreateThread(driver.id, driver.fullName, '${ride.origin.city} → ${ride.destination.city}');
                  context.push('/chat/${th.id}');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _CheckLine(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: RideFlowColors.royalBlue),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    );
  }
}

/// Screen 23: Vehicle Details
class VehicleDetailsScreen extends ConsumerWidget {
  final String rideId;
  const VehicleDetailsScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ride = ref.watch(rideFlowProvider).getRideById(rideId);
    final v = ride.vehicle;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Vehicle Details', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  height: 170,
                  decoration: BoxDecoration(color: RideFlowColors.surfaceVariant, borderRadius: BorderRadius.circular(18)),
                  alignment: Alignment.center,
                  child: const VehicleShowcaseGraphic(width: 240, height: 130),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                          Text('${v.color} • ${v.carType.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RideFlowColors.textSecondary)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const StatusPill(text: 'Verified', backgroundColor: RideFlowColors.emeraldTint, textColor: RideFlowColors.emerald),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _SpecBox('Make', v.make)),
                    const SizedBox(width: 10),
                    Expanded(child: _SpecBox('Year', '${v.year}')),
                    const SizedBox(width: 10),
                    Expanded(child: _SpecBox('Plate', v.licensePlate)),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: RideFlowCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.luggage, color: RideFlowColors.royalBlue),
                            const SizedBox(height: 8),
                            const Text('Trunk Space', style: TextStyle(fontWeight: FontWeight.w700)),
                            Text('${v.luggageCapacity.label} capacity', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: RideFlowCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.airline_seat_recline_normal, color: RideFlowColors.royalBlue),
                            const SizedBox(height: 8),
                            const Text('Interior', style: TextStyle(fontWeight: FontWeight.w700)),
                            Text('${v.totalPassengerSeats} comfy seats', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Builder(builder: (context) {
                final ctrl = ref.read(rideFlowProvider);
                if (ctrl.activeRole == UserRole.publisher) {
                  return RideFlowPrimaryButton(
                    text: 'Switch to Passenger to Book',
                    style: RideFlowButtonStyle.deepNavy,
                    onPressed: () async {
                      await ctrl.switchRole(UserRole.passenger);
                      if (context.mounted) context.push('/seat-selection/${ride.id}');
                    },
                  );
                }
                return RideFlowPrimaryButton(
                  text: 'Book Space',
                  style: RideFlowButtonStyle.deepNavy,
                  onPressed: () => context.push('/seat-selection/${ride.id}'),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecBox extends StatelessWidget {
  final String label;
  final String val;
  const _SpecBox(this.label, this.val);

  @override
  Widget build(BuildContext context) {
    return RideFlowCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
          const SizedBox(height: 4),
          Text(val, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Screen 24: Seat Selection (Top-down car diagram + ₹ Fare Breakdown)
class SeatSelectionScreen extends ConsumerWidget {
  final String rideId;
  const SeatSelectionScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(rideId);
    final isPublisher = ctrl.activeRole == UserRole.publisher;
    final selected = isPublisher ? const <String>{} : ctrl.selectedSeatIds;
    final fare = FareCalculator.calculate(pricePerSeat: ride.pricePerSeat, seatCount: selected.isEmpty ? 1 : selected.length);

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Seat Selection', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  if (isPublisher)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: RideFlowCard(
                        color: RideFlowColors.amberTint,
                        borderColor: RideFlowColors.amber,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Publisher Role Cannot Book Seats',
                              style: TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.deepNavy),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'You are currently signed in under the Publisher workspace. Switch to Passenger role to select seats and complete a booking.',
                              style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                            ),
                            const SizedBox(height: 10),
                            RideFlowPrimaryButton(
                              text: 'Switch to Passenger Role',
                              style: RideFlowButtonStyle.royalBlue,
                              onPressed: () async {
                                await ctrl.switchRole(UserRole.passenger);
                                ctrl.resetSelectedSeatsForRide(ride);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _SeatLegend(Colors.white, 'Available', bordered: true),
                      _SeatLegend(RideFlowColors.royalBlue, 'Selected'),
                      _SeatLegend(Color(0xFF94A3B8), 'Booked'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TopDownSeatSelector(
                    seats: ride.seats,
                    selectedSeatIds: selected,
                    onToggleSeat: isPublisher ? (_) {} : ctrl.toggleSeat,
                  ),
                  const SizedBox(height: 16),
                  RideFlowCard(
                    child: Column(
                      children: [
                        _FareRow('Subtotal (${selected.length}x)', InrFormatter.format(fare.seatSubtotal)),
                        const SizedBox(height: 8),
                        _FareRow('Platform Fee', InrFormatter.format(fare.platformFee)),
                        const Divider(height: 20),
                        _FareRow('Total', InrFormatter.format(fare.totalAmount), bold: true),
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
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Row(
                children: [
                  Expanded(child: RideFlowOutlinedButton(text: 'Cancel', onPressed: () => safePopOrGo(context))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: RideFlowPrimaryButton(
                      text: isPublisher ? 'Booking Blocked' : 'Save',
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: (isPublisher || selected.isEmpty)
                          ? null
                          : () => context.push('/booking-request/${ride.id}/${selected.join(',')}'),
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

class _SeatLegend extends StatelessWidget {
  final Color color;
  final String label;
  final bool bordered;
  const _SeatLegend(this.color, this.label, {this.bordered = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: bordered ? Border.all(color: RideFlowColors.border) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
      ],
    );
  }
}

class _FareRow extends StatelessWidget {
  final String label;
  final String val;
  final bool bold;
  const _FareRow(this.label, this.val, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: bold ? RideFlowColors.textPrimary : RideFlowColors.textSecondary)),
        Text(val, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 16 : 14)),
      ],
    );
  }
}
