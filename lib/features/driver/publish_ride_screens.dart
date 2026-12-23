import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../services/whatsapp_helper.dart';

/// Screen 37: Publish Ride Step 1 (Route with Live Indian Location Autofill + GPS Current Location)
class PublishRideStep1Screen extends ConsumerStatefulWidget {
  const PublishRideStep1Screen({super.key});

  @override
  ConsumerState<PublishRideStep1Screen> createState() => _PublishRideStep1ScreenState();
}

class _PublishRideStep1ScreenState extends ConsumerState<PublishRideStep1Screen> {
  late final TextEditingController _depCtrl;
  late final TextEditingController _stopCtrl;
  late final TextEditingController _arrCtrl;
  late LocationPoint _originPoint;
  late LocationPoint _destPoint;
  Timer? _debounce;
  int _activeField = 0; // 0 = Departure, 1 = Stopover, 2 = Arrival
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    final d = ref.read(rideFlowProvider).publishDraft;
    _originPoint = d.origin;
    _destPoint = d.destination;
    _depCtrl = TextEditingController(text: '${d.origin.name}, ${d.origin.city}');
    _stopCtrl = TextEditingController(text: d.intermediateStop);
    _arrCtrl = TextEditingController(text: '${d.destination.name}, ${d.destination.city}');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _depCtrl.dispose();
    _stopCtrl.dispose();
    _arrCtrl.dispose();
    super.dispose();
  }

  void _triggerAutofill(String query, int fieldIndex) {
    setState(() {
      _activeField = fieldIndex;
      _showSuggestions = true;
    });
    final ctrl = ref.read(rideFlowProvider);
    _debounce?.cancel();
    if (query.trim().length < 2) {
      ctrl.searchPlaces(query);
      return;
    }
    ctrl.placeSuggestions = ctrl.locationService.filterLocalInstant(
      query,
      biasLat: ctrl.userCurrentLocation?.latitude,
      biasLng: ctrl.userCurrentLocation?.longitude,
    );
    _debounce = Timer(const Duration(milliseconds: 240), () {
      if (mounted) ctrl.searchPlaces(query);
    });
  }

  void _applySuggestion(LocationPoint place) {
    setState(() {
      if (_activeField == 0) {
        _originPoint = place;
        _depCtrl.text = '${place.name}, ${place.city}';
      } else if (_activeField == 1) {
        _stopCtrl.text = '${place.name}, ${place.city}';
      } else {
        _destPoint = place;
        _arrCtrl.text = '${place.name}, ${place.city}';
      }
      _showSuggestions = false;
    });
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final userLoc = ctrl.userCurrentLocation;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Publish Ride', subtitle: 'Step 1 of 5 • Indian Route Autofill', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RideFlowTextField(
                  controller: _depCtrl,
                  label: 'Departure / Pickup Point (India)',
                  placeholder: 'Type Indian city, area, airport or hub...',
                  leadingIcon: Icons.my_location,
                  trailing: IconButton(
                    tooltip: 'Use Current GPS Location',
                    icon: ctrl.isLocatingUser
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.gps_fixed, color: RideFlowColors.royalBlue, size: 18),
                    onPressed: () async {
                      final loc = await ctrl.requestLocationPermissionAndFetch();
                      if (loc != null && mounted) {
                        setState(() {
                          _originPoint = loc;
                          _depCtrl.text = '${loc.name}, ${loc.city}';
                          _showSuggestions = false;
                        });
                      }
                    },
                  ),
                  onChanged: (v) => _triggerAutofill(v, 0),
                ),
                const SizedBox(height: 14),
                RideFlowTextField(
                  controller: _stopCtrl,
                  label: 'Intermediate Stopover (Optional)',
                  placeholder: 'e.g., Lonavala, Hosur, Gurugram...',
                  leadingIcon: Icons.add_location_alt,
                  onChanged: (v) => _triggerAutofill(v, 1),
                ),
                const SizedBox(height: 14),
                RideFlowTextField(
                  controller: _arrCtrl,
                  label: 'Arrival / Dropping Point (India)',
                  placeholder: 'Type Indian destination city or hub...',
                  leadingIcon: Icons.location_on,
                  onChanged: (v) => _triggerAutofill(v, 2),
                ),
                if (ctrl.isSearchingPlaces) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2, color: RideFlowColors.royalBlue),
                ],
                if (_showSuggestions && ctrl.placeSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  RideFlowCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    borderColor: RideFlowColors.softBlueBorder,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                          child: Text(
                            _activeField == 0
                                ? 'Select Indian Pickup Point'
                                : _activeField == 1
                                    ? 'Select Highway Stopover'
                                    : 'Select Indian Drop Point',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlueDark),
                          ),
                        ),
                        ...ctrl.placeSuggestions.take(6).map((place) {
                          final dist = ctrl.locationService.formatDistanceFrom(
                            place,
                            fromLat: userLoc?.latitude,
                            fromLng: userLoc?.longitude,
                          );
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.location_on_outlined, color: RideFlowColors.royalBlue, size: 18),
                            title: Text('${place.name}, ${place.city}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text(place.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                            trailing: dist != null
                                ? Text(dist, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.textSecondary))
                                : null,
                            onTap: () => _applySuggestion(place),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const RideFlowCard(
                  color: RideFlowColors.softBlueTint,
                  borderColor: RideFlowColors.softBlueBorder,
                  child: Row(
                    children: [
                      Icon(Icons.route, color: RideFlowColors.royalBlue),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Adding a highway stopover increases seat fill-rate by up to 40%.',
                          style: TextStyle(fontSize: 12, color: RideFlowColors.royalBlueDark),
                        ),
                      ),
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
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).updatePublishDraft((d) => d.copyWith(
                        origin: _originPoint,
                        intermediateStop: _stopCtrl.text.trim(),
                        destination: _destPoint,
                      ));
                  context.push('/publish/step2');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 38: Publish Ride Step 2 (Schedule)
class PublishRideStep2Screen extends ConsumerStatefulWidget {
  const PublishRideStep2Screen({super.key});

  @override
  ConsumerState<PublishRideStep2Screen> createState() => _PublishRideStep2ScreenState();
}

class _PublishRideStep2ScreenState extends ConsumerState<PublishRideStep2Screen> {
  late final TextEditingController _dateCtrl;
  late final TextEditingController _timeCtrl;
  late bool _recurring;
  late bool _returnTrip;

  @override
  void initState() {
    super.initState();
    final d = ref.read(rideFlowProvider).publishDraft;
    _dateCtrl = TextEditingController(text: d.date);
    _timeCtrl = TextEditingController(text: d.departureTime);
    _recurring = d.isRecurring;
    _returnTrip = d.returnTripAvailable;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Publish Ride', subtitle: 'Step 2 of 5 • Schedule', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RideFlowTextField(controller: _dateCtrl, label: 'Date', leadingIcon: Icons.calendar_today),
                const SizedBox(height: 14),
                RideFlowTextField(controller: _timeCtrl, label: 'Departure Time', leadingIcon: Icons.schedule),
                const SizedBox(height: 18),
                const Text('Recurring', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                RideFlowCard(
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _recurring,
                        onChanged: (v) => setState(() => _recurring = v),
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.repeat, color: RideFlowColors.royalBlue),
                        title: const Text('Recurring Weekly', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: const Text('Repeat every week on this day', style: TextStyle(fontSize: 12)),
                      ),
                      const Divider(),
                      SwitchListTile(
                        value: _returnTrip,
                        onChanged: (v) => setState(() => _returnTrip = v),
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.swap_horiz, color: RideFlowColors.royalBlue),
                        title: const Text('Return Trip Available', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: const Text('Offer empty seats on return journey', style: TextStyle(fontSize: 12)),
                      ),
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
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).updatePublishDraft((d) => d.copyWith(
                        date: _dateCtrl.text,
                        departureTime: _timeCtrl.text,
                        isRecurring: _recurring,
                        returnTripAvailable: _returnTrip,
                      ));
                  context.push('/publish/step3');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 39: Publish Ride Step 3 (Seats & Pricing Suggestion in ₹)
class PublishRideStep3Screen extends ConsumerStatefulWidget {
  const PublishRideStep3Screen({super.key});

  @override
  ConsumerState<PublishRideStep3Screen> createState() => _PublishRideStep3ScreenState();
}

class _PublishRideStep3ScreenState extends ConsumerState<PublishRideStep3Screen> {
  late int _seats;
  late double _price;

  @override
  void initState() {
    super.initState();
    final d = ref.read(rideFlowProvider).publishDraft;
    _seats = d.seatsAvailable;
    _price = d.pricePerSeat.clamp(200, 2000);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Publish Ride', subtitle: 'Step 3 of 5 • Seats & ₹ Price', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Seats Available', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Row(
                  children: List.generate(5, (i) {
                    final num = i + 1;
                    final active = num == _seats;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: GestureDetector(
                          onTap: () => setState(() => _seats = num),
                          child: Container(
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? RideFlowColors.softBlueTint : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: active ? RideFlowColors.royalBlue : RideFlowColors.border, width: active ? 2 : 1),
                            ),
                            child: Text(
                              '$num',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: active ? RideFlowColors.royalBlue : RideFlowColors.textPrimary),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Pricing Suggestion', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    Text('${InrFormatter.formatWhole(_price)} / seat', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                  ],
                ),
                Slider(
                  value: _price,
                  min: 200,
                  max: 2000,
                  divisions: 36,
                  activeColor: RideFlowColors.royalBlue,
                  onChanged: (v) => setState(() => _price = v),
                ),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Min ₹200', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                    Flexible(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text('Recommended ₹550–₹750', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: RideFlowColors.emerald, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    Text('Max ₹2,000', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 18),
                const RideFlowCard(
                  color: RideFlowColors.softBlueTint,
                  borderColor: RideFlowColors.softBlueBorder,
                  child: Text(
                    'Fair ₹ pricing within the recommended range fills seats 2.4× faster and splits highway tolls & fuel smoothly.',
                    style: TextStyle(fontSize: 12, color: RideFlowColors.royalBlueDark),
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
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).updatePublishDraft((d) => d.copyWith(seatsAvailable: _seats, pricePerSeat: _price));
                  context.push('/publish/step4');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 40: Publish Ride Step 4 (Vehicle & Passenger Preferences)
class PublishRideStep4Screen extends ConsumerStatefulWidget {
  const PublishRideStep4Screen({super.key});

  @override
  ConsumerState<PublishRideStep4Screen> createState() => _PublishRideStep4ScreenState();
}

class _PublishRideStep4ScreenState extends ConsumerState<PublishRideStep4Screen> {
  late String _vehicleId;
  late String _driverId;
  late bool _smoking;
  late bool _pets;
  late bool _music;

  @override
  void initState() {
    super.initState();
    final ctrl = ref.read(rideFlowProvider);
    final d = ctrl.publishDraft;
    final approvedVehs = ctrl.approvedVehicles;
    final availDrvs = ctrl.availableApprovedDrivers;
    _vehicleId = approvedVehs.any((v) => v.id == d.selectedVehicleId)
        ? d.selectedVehicleId
        : (approvedVehs.isNotEmpty ? approvedVehs.first.id : d.selectedVehicleId);
    _driverId = availDrvs.any((dr) => dr.driverId == d.selectedDriverId)
        ? d.selectedDriverId
        : (availDrvs.isNotEmpty ? availDrvs.first.driverId : d.selectedDriverId);
    _smoking = d.preferences.smokingAllowed;
    _pets = d.preferences.petsAllowed;
    _music = d.preferences.music;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final approvedVehicles = ctrl.approvedVehicles;
    final pendingCount = ctrl.vehiclesForActivePublisher.where((v) => v.approvalStatus == VehicleApprovalStatus.pendingApproval).length;
    final onlineDrivers = ctrl.availableApprovedDrivers;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Publish Ride', subtitle: 'Step 4 of 5 • Fleet & Driver', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Approved Vehicle Selection', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                if (pendingCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: RideFlowCard(
                      color: RideFlowColors.amberTint,
                      borderColor: RideFlowColors.amber,
                      padding: const EdgeInsets.all(10),
                      onTap: () => context.push('/vehicles'),
                      child: Text(
                        '$pendingCount vehicle(s) are pending Admin RC/Insurance approval and cannot be assigned yet.',
                        style: const TextStyle(fontSize: 11, color: RideFlowColors.textPrimary),
                      ),
                    ),
                  ),
                Container(
                  height: 110,
                  decoration: BoxDecoration(color: RideFlowColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
                  alignment: Alignment.center,
                  child: const VehicleShowcaseGraphic(width: 185, height: 90),
                ),
                const SizedBox(height: 12),
                if (approvedVehicles.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: RideFlowCard(
                      color: RideFlowColors.amberTint,
                      borderColor: RideFlowColors.amber,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ctrl.activePublisher == null
                                ? 'Create a Publisher Account first, then add a vehicle and get Admin approval.'
                                : 'No Admin-approved vehicles yet under ${ctrl.activePublisherId}. Add a vehicle and approve it in Admin Console first.',
                            style: const TextStyle(fontSize: 12, color: RideFlowColors.textPrimary),
                          ),
                          const SizedBox(height: 8),
                          RideFlowOutlinedButton(
                            text: 'Manage Fleet Vehicles',
                            icon: Icons.directions_car_outlined,
                            onPressed: () => context.push('/vehicles'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...approvedVehicles.map(
                  (v) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SelectableOptionCard(
                      title: '${v.displayName} (${v.year})',
                      subtitle: '${v.licensePlate} • RC & Insurance Verified',
                      selected: _vehicleId == v.id,
                      icon: Icons.directions_car,
                      onTap: () => setState(() => _vehicleId = v.id),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Assign Online Approved Driver (${ctrl.activePublisherId})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Only drivers registered with your Publisher ID (${ctrl.activePublisherId}) are visible here. Trip enters awaiting_driver until accepted.',
                  style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                ),
                const SizedBox(height: 10),
                if (onlineDrivers.isEmpty)
                  RideFlowCard(
                    color: RideFlowColors.amberTint,
                    borderColor: RideFlowColors.amber,
                    child: Text(
                      'No online approved drivers registered under ${ctrl.activePublisherId}. Share your Publisher ID with drivers so they can register and go online.',
                      style: const TextStyle(fontSize: 12, color: RideFlowColors.textPrimary),
                    ),
                  )
                else
                  ...onlineDrivers.map(
                  (dr) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SelectableOptionCard(
                      title: dr.fullName,
                      subtitle: 'DL Verified • Online • ${dr.homeTerminal} • ★ ${dr.rating}',
                      selected: _driverId == dr.driverId,
                      icon: Icons.verified_user_outlined,
                      onTap: () => setState(() => _driverId = dr.driverId),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text('Passenger Preferences', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                RideFlowCard(
                  child: Column(
                    children: [
                      SwitchListTile(value: _smoking, onChanged: (v) => setState(() => _smoking = v), contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.smoking_rooms, color: RideFlowColors.royalBlue), title: const Text('Smoking')),
                      const Divider(),
                      SwitchListTile(value: _pets, onChanged: (v) => setState(() => _pets = v), contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.pets, color: RideFlowColors.royalBlue), title: const Text('Pets')),
                      const Divider(),
                      SwitchListTile(value: _music, onChanged: (v) => setState(() => _music = v), contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.music_note, color: RideFlowColors.royalBlue), title: const Text('Music')),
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
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: onlineDrivers.isEmpty || approvedVehicles.isEmpty
                    ? null
                    : () {
                        ref.read(rideFlowProvider).updatePublishDraft((d) => d.copyWith(
                              selectedVehicleId: _vehicleId,
                              selectedDriverId: _driverId,
                              preferences: d.preferences.copyWith(smokingAllowed: _smoking, petsAllowed: _pets, music: _music),
                            ));
                        context.push('/publish/step5');
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 41: Publish Ride Step 5 (Booking Preferences & Trip Note)
class PublishRideStep5Screen extends ConsumerStatefulWidget {
  const PublishRideStep5Screen({super.key});

  @override
  ConsumerState<PublishRideStep5Screen> createState() => _PublishRideStep5ScreenState();
}

class _PublishRideStep5ScreenState extends ConsumerState<PublishRideStep5Screen> {
  late BookingMode _mode;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final d = ref.read(rideFlowProvider).publishDraft;
    _mode = d.bookingMode;
    _noteCtrl = TextEditingController(text: d.tripNote);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Publish Ride', subtitle: 'Step 5 of 5 • Rules', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Booking Preferences', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                ...BookingMode.values.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SelectableOptionCard(
                      title: m.label,
                      subtitle: m.subtitle,
                      selected: _mode == m,
                      icon: m == BookingMode.instant ? Icons.bolt : Icons.verified_user,
                      onTap: () => setState(() => _mode = m),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _noteCtrl, label: 'Trip Notes', placeholder: 'Pickup point, luggage allowance, breaks...', maxLines: 4),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Next',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).updatePublishDraft((d) => d.copyWith(bookingMode: _mode, tripNote: _noteCtrl.text));
                  context.push('/publish/preview');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 42: Ride Preview
class RidePreviewScreen extends ConsumerWidget {
  const RidePreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final d = ctrl.publishDraft;
    final vehicle = ctrl.vehiclesForActivePublisher.where((v) => v.id == d.selectedVehicleId).firstOrNull ??
        ctrl.approvedVehicles.firstOrNull ??
        ctrl.vehicles.firstOrNull;
    final assignedDriver = ctrl.driversForActivePublisher.where((dr) => dr.driverId == d.selectedDriverId).firstOrNull ??
        ctrl.availableApprovedDrivers.firstOrNull ??
        ctrl.driversForActivePublisher.firstOrNull;

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Ride Preview', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RideFlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${d.origin.city} → ${d.destination.city}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text('${d.date} at ${d.departureTime}', style: const TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600)),
                      if (d.intermediateStop.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Stopover: ${d.intermediateStop}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                RideFlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Vehicle', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                                Text(vehicle?.displayName ?? 'No approved vehicle selected', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Price / Seat', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                              Text(InrFormatter.formatWhole(d.pricePerSeat), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                            ],
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Text(
                        assignedDriver != null
                            ? 'Assigned Driver: ${assignedDriver.fullName} (awaiting_driver)'
                            : 'Assigned Driver: None selected (approve & toggle a driver online first)',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark),
                      ),
                      const SizedBox(height: 6),
                      Text('Seats Offered: ${d.seatsAvailable} • ${d.bookingMode.label}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(d.tripNote, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                    ],
                  ),
                ),
                TextButton(onPressed: () => context.pop(), child: const Text('View More Details / Edit', style: TextStyle(color: RideFlowColors.royalBlue))),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Publish',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: vehicle == null || assignedDriver == null
                    ? null
                    : () async {
                        await ctrl.publishRide();
                        if (context.mounted) context.push('/publish/success');
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 43: Ride Published Success (Dispatched to Assigned Driver in `awaiting_driver`)
class RidePublishedSuccessScreen extends ConsumerStatefulWidget {
  const RidePublishedSuccessScreen({super.key});

  @override
  ConsumerState<RidePublishedSuccessScreen> createState() => _RidePublishedSuccessScreenState();
}

class _RidePublishedSuccessScreenState extends ConsumerState<RidePublishedSuccessScreen> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 24),
              Column(
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.amberTint),
                    child: const Icon(Icons.celebration_rounded, color: RideFlowColors.amber, size: 54),
                  ),
                  const SizedBox(height: 24),
                  const Text('Trip Dispatched to Driver', textAlign: TextAlign.center, style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text(
                    'Your ride is in awaiting_driver status. As soon as the assigned Driver accepts, it becomes published for passengers.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: RideFlowColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: 220,
                    child: RideFlowPrimaryButton(
                      text: _copied ? 'Ride Shared!' : 'Share Ride on WhatsApp',
                      icon: Icons.share,
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () async {
                        final ctrl = ref.read(rideFlowProvider);
                        final r = ctrl.rides.firstOrNull;
                        final msg = r != null
                            ? 'RideFlow Carpool: ${r.origin.city} -> ${r.destination.city} on ${r.departureDate} at ${r.departureTime} • ${InrFormatter.formatWhole(r.pricePerSeat)}/seat • ${r.availableSeats} seats left (${r.vehicle.displayName}). Book on RideFlow!'
                            : 'Check out my published carpool ride on RideFlow!';
                        await WhatsAppHelper.shareText(msg);
                        if (mounted) setState(() => _copied = true);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 36),
              Column(
                children: [
                  RideFlowPrimaryButton(
                    text: 'Open Publisher Dashboard',
                    style: RideFlowButtonStyle.deepNavy,
                    onPressed: () => context.go('/driver-dashboard'),
                  ),
                  const SizedBox(height: 10),
                  RideFlowOutlinedButton(
                    text: 'Switch to Driver Portal to Accept',
                    icon: Icons.directions_car_filled_outlined,
                    onPressed: () async {
                      final ctrl = ref.read(rideFlowProvider);
                      await ctrl.switchRole(UserRole.driver);
                      if (context.mounted) context.go('/driver-portal');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
