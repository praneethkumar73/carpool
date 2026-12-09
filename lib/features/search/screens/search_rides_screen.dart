import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/ride_model.dart';
import '../../../data/repositories/ride_repository.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../maps/screens/map_location_picker_screen.dart';
import '../../maps/widgets/place_autocomplete_field.dart';
import '../../rides/providers/ride_providers.dart';
import '../../rides/widgets/ride_card.dart';

class SearchRidesScreen extends ConsumerStatefulWidget {
  const SearchRidesScreen({super.key});

  @override
  ConsumerState<SearchRidesScreen> createState() => _SearchRidesScreenState();
}

class _SearchRidesScreenState extends ConsumerState<SearchRidesScreen> {
  List<RideModel> _results = [];
  bool _loading = false;
  String? _error;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch());
  }

  Future<void> _runSearch() async {
    final filter = ref.read(activeSearchFilterProvider);
    setState(() {
      _loading = true;
      _error = null;
      _hasSearched = true;
    });
    try {
      final list = await ref.read(rideRepositoryProvider).searchRides(filter);
      if (!mounted) return;
      setState(() {
        _results = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _createRideAlert() async {
    final uid = ref.read(firebaseAuthStateProvider).valueOrNull?.uid;
    final filter = ref.read(activeSearchFilterProvider);
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to create a matching ride alert.')),
      );
      return;
    }
    if (filter.fromCity.isEmpty || filter.toCity.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter both origin and destination cities to save an alert.')),
      );
      return;
    }
    await ref.read(chatSocialRepositoryProvider).createRideAlert(
          uid: uid,
          fromCity: filter.fromCity,
          toCity: filter.toCity,
          travelDate: filter.travelDate ?? DateTime.now(),
          seatsNeeded: filter.passengers,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ride alert created for ${filter.fromCity} → ${filter.toCity}!'),
        backgroundColor: AppColors.tealAccent,
      ),
    );
  }

  void _openFilterSheet() {
    final current = ref.read(activeSearchFilterProvider);
    double maxPrice = (current.maxPrice ?? 2500).toDouble();
    double minRating = current.minDriverRating;
    bool instantOnly = current.instantBookingOnly;
    int maxDetour = current.maxDetourMinutes ?? 30;
    RideSortOption sortBy = current.sortBy;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Sort & Filter Rides',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  const Text('Sort by', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Earliest'),
                        selected: sortBy == RideSortOption.earliestDeparture,
                        onSelected: (_) => setSheetState(
                            () => sortBy = RideSortOption.earliestDeparture),
                      ),
                      ChoiceChip(
                        label: const Text('Lowest Price'),
                        selected: sortBy == RideSortOption.lowestPrice,
                        onSelected: (_) =>
                            setSheetState(() => sortBy = RideSortOption.lowestPrice),
                      ),
                      ChoiceChip(
                        label: const Text('Shortest'),
                        selected: sortBy == RideSortOption.shortestDuration,
                        onSelected: (_) => setSheetState(
                            () => sortBy = RideSortOption.shortestDuration),
                      ),
                      ChoiceChip(
                        label: const Text('Top Rated'),
                        selected: sortBy == RideSortOption.highestRating,
                        onSelected: (_) => setSheetState(
                            () => sortBy = RideSortOption.highestRating),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Max Price per Seat: ${Formatters.currency(maxPrice.round())}'),
                  Slider(
                    value: maxPrice,
                    min: 100,
                    max: 5000,
                    divisions: 49,
                    onChanged: (v) => setSheetState(() => maxPrice = v),
                  ),
                  Text('Minimum Driver Rating: ${minRating.toStringAsFixed(1)} ★'),
                  Slider(
                    value: minRating,
                    min: 0,
                    max: 5,
                    divisions: 10,
                    onChanged: (v) => setSheetState(() => minRating = v),
                  ),
                  Text('Max Driver Detour: $maxDetour mins'),
                  Slider(
                    value: maxDetour.toDouble(),
                    min: 5,
                    max: 60,
                    divisions: 11,
                    onChanged: (v) => setSheetState(() => maxDetour = v.round()),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Instant Booking Only'),
                    subtitle: const Text('Auto-confirm without waiting for driver approval'),
                    value: instantOnly,
                    onChanged: (v) => setSheetState(() => instantOnly = v),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      ref.read(activeSearchFilterProvider.notifier).state = current.copyWith(
                        maxPrice: maxPrice.round(),
                        minDriverRating: minRating,
                        instantBookingOnly: instantOnly,
                        maxDetourMinutes: maxDetour,
                        sortBy: sortBy,
                      );
                      Navigator.of(ctx).pop();
                      _runSearch();
                    },
                    child: const Text('Apply Filters'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(activeSearchFilterProvider);
    final mapsService = ref.watch(mapsServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Rides'),
        actions: [
          IconButton(
            tooltip: 'Create Ride Alert',
            icon: const Icon(Icons.notification_add_outlined),
            onPressed: _createRideAlert,
          ),
          IconButton(
            tooltip: 'Filter & Sort',
            icon: const Icon(Icons.tune),
            onPressed: _openFilterSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              children: [
                PlaceAutocompleteField(
                  label: 'From city or pickup point',
                  icon: Icons.trip_origin,
                  mapsService: mapsService,
                  initialValue: filter.fromCity,
                  onPlaceSelected: (place) {
                    ref.read(activeSearchFilterProvider.notifier).state =
                        filter.copyWith(fromCity: place.city);
                  },
                  onPickOnMap: () async {
                    final place = await Navigator.of(context).push<GeoPointPlace>(
                      MaterialPageRoute(
                        builder: (_) => const MapLocationPickerScreen(
                          title: 'Select Pickup Point',
                        ),
                      ),
                    );
                    if (place != null) {
                      ref.read(activeSearchFilterProvider.notifier).state =
                          ref.read(activeSearchFilterProvider).copyWith(fromCity: place.city);
                    }
                  },
                ),
                const SizedBox(height: 10),
                PlaceAutocompleteField(
                  label: 'To city or drop-off point',
                  icon: Icons.location_on,
                  mapsService: mapsService,
                  initialValue: filter.toCity,
                  onPlaceSelected: (place) {
                    ref.read(activeSearchFilterProvider.notifier).state =
                        ref.read(activeSearchFilterProvider).copyWith(toCity: place.city);
                  },
                  onPickOnMap: () async {
                    final place = await Navigator.of(context).push<GeoPointPlace>(
                      MaterialPageRoute(
                        builder: (_) => const MapLocationPickerScreen(
                          title: 'Select Drop-off Point',
                        ),
                      ),
                    );
                    if (place != null) {
                      ref.read(activeSearchFilterProvider.notifier).state =
                          ref.read(activeSearchFilterProvider).copyWith(toCity: place.city);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: filter.travelDate ?? DateTime.now(),
                            firstDate: DateTime.now().subtract(const Duration(hours: 1)),
                            lastDate: DateTime.now().add(const Duration(days: 180)),
                          );
                          if (picked != null) {
                            ref.read(activeSearchFilterProvider.notifier).state =
                                ref.read(activeSearchFilterProvider).copyWith(travelDate: picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          filter.travelDate == null
                              ? 'Any Date'
                              : Formatters.dateShort(filter.travelDate!),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _runSearch,
                        icon: const Icon(Icons.search),
                        label: const Text('Find Rides'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const AppLoadingView(message: 'Searching matching routes...')
                : _error != null
                    ? AppErrorState(message: _error!, onRetry: _runSearch)
                    : _results.isEmpty && _hasSearched
                        ? AppEmptyState(
                            icon: Icons.search_off,
                            title: 'No exact rides found',
                            subtitle:
                                'Try clearing the date filter, searching nearby cities, or create a Ride Alert to get notified automatically.',
                            actionLabel: 'Create Ride Alert',
                            onAction: _createRideAlert,
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _results.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final ride = _results[index];
                              return RideCard(
                                ride: ride,
                                onTap: () => context.push('/ride/${ride.id}'),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
