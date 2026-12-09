import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/ride_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../services/maps_service.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../maps/screens/map_location_picker_screen.dart';
import '../../maps/widgets/place_autocomplete_field.dart';
import '../../rides/providers/ride_providers.dart';

class PublishRideScreen extends ConsumerStatefulWidget {
  const PublishRideScreen({super.key});

  @override
  ConsumerState<PublishRideScreen> createState() => _PublishRideScreenState();
}

class _PublishRideScreenState extends ConsumerState<PublishRideScreen> {
  int _step = 0;
  GeoPointPlace? _origin;
  GeoPointPlace? _destination;
  final List<GeoPointPlace> _stops = [];
  DateTime _departureDate = DateTime.now().add(const Duration(hours: 4));
  TimeOfDay _departureTime = TimeOfDay.fromDateTime(
    DateTime.now().add(const Duration(hours: 4)),
  );
  double _distanceKm = 0;
  int _durationMinutes = 120;
  String _encodedPolyline = '';
  int _availableSeats = 3;
  final _priceController = TextEditingController(text: '350');
  int _suggestedPrice = 350;
  VehicleModel? _selectedVehicle;
  bool _instantBooking = true;
  int _maxDetourMinutes = 15;
  final _descController = TextEditingController();

  // Preferences
  String _luggage = 'Medium (1 cabin bag)';
  String _chatLevel = 'Friendly chat';
  bool _acAvailable = true;
  bool _musicAllowed = true;
  bool _smokingAllowed = false;
  bool _petsAllowed = false;
  bool _womenOnly = false;
  bool _maxTwoInBack = true;

  bool _calculatingRoute = false;
  bool _publishing = false;

  @override
  void dispose() {
    _priceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  DateTime get _combinedDeparture => DateTime(
        _departureDate.year,
        _departureDate.month,
        _departureDate.day,
        _departureTime.hour,
        _departureTime.minute,
      );

  Future<void> _recalculateRoute() async {
    if (_origin == null || _destination == null) return;
    setState(() => _calculatingRoute = true);
    final est = await ref.read(mapsServiceProvider).calculateRoute(
          origin: _origin!,
          destination: _destination!,
          waypoints: _stops,
        );
    final suggested = (est.distanceKm * AppConstants.defaultSuggestedRatePerKm)
        .round()
        .clamp(100, 10000);
    if (!mounted) return;
    setState(() {
      _distanceKm = est.distanceKm;
      _durationMinutes = est.durationMinutes;
      _encodedPolyline = est.encodedPolyline;
      _suggestedPrice = suggested;
      _priceController.text = suggested.toString();
      _calculatingRoute = false;
    });
  }

  Future<void> _showAddVehicleDialog(String uid) async {
    final formKey = GlobalKey<FormState>();
    final makeCtrl = TextEditingController();
    final modelCtrl = TextEditingController();
    final colorCtrl = TextEditingController(text: 'White');
    final regCtrl = TextEditingController();
    int seats = 4;

    final created = await showDialog<VehicleModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Your Vehicle'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: makeCtrl,
                  validator: (v) => Validators.requiredField(v, label: 'Make'),
                  decoration: const InputDecoration(labelText: 'Make (e.g. Hyundai)'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: modelCtrl,
                  validator: (v) => Validators.requiredField(v, label: 'Model'),
                  decoration: const InputDecoration(labelText: 'Model (e.g. Creta)'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: colorCtrl,
                  validator: (v) => Validators.requiredField(v, label: 'Color'),
                  decoration: const InputDecoration(labelText: 'Color'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: regCtrl,
                  textCapitalization: TextCapitalization.characters,
                  validator: Validators.indianVehicleReg,
                  decoration: const InputDecoration(
                    labelText: 'Registration Number',
                    hintText: 'KA01AB1234',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final model = VehicleModel(
                id: '',
                ownerId: uid,
                make: makeCtrl.text.trim(),
                model: modelCtrl.text.trim(),
                color: colorCtrl.text.trim(),
                year: DateTime.now().year,
                registrationNumber: regCtrl.text.trim().toUpperCase(),
                seatsCapacity: seats,
              );
              final newId = await ref.read(rideRepositoryProvider).addVehicle(model);
              if (ctx.mounted) {
                Navigator.pop(
                  ctx,
                  VehicleModel(
                    id: newId,
                    ownerId: model.ownerId,
                    make: model.make,
                    model: model.model,
                    color: model.color,
                    year: model.year,
                    registrationNumber: model.registrationNumber,
                    seatsCapacity: model.seatsCapacity,
                  ),
                );
              }
            },
            child: const Text('Save Vehicle'),
          ),
        ],
      ),
    );

    if (created != null && mounted) {
      setState(() => _selectedVehicle = created);
    }
  }

  Future<void> _publishRide() async {
    final user = ref.read(firebaseAuthStateProvider).valueOrNull;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    if (user == null) {
      context.push('/login');
      return;
    }
    if (_origin == null || _destination == null) {
      _showError('Please select both origin and destination.');
      return;
    }
    if (_selectedVehicle == null) {
      _showError('Please select or add a vehicle first.');
      return;
    }
    final price = int.tryParse(_priceController.text.trim()) ?? 0;
    if (price < 50 || price > 20000) {
      _showError('Enter a valid price per passenger between ₹50 and ₹20,000.');
      return;
    }
    if (_combinedDeparture.isBefore(DateTime.now())) {
      _showError('Departure time must be in the future.');
      return;
    }

    setState(() => _publishing = true);
    try {
      final dep = _combinedDeparture;
      final ride = RideModel(
        id: '',
        driverId: user.uid,
        driverName: profile?.fullName ?? user.displayName ?? 'RideFlow Driver',
        driverPhotoUrl: profile?.photoUrl,
        driverRating: profile?.driverRating ?? 0.0,
        driverVerified: profile?.isDriverVerified ?? false,
        origin: _origin!,
        destination: _destination!,
        stops: _stops,
        departureTime: dep,
        estimatedArrivalTime: dep.add(Duration(minutes: _durationMinutes)),
        estimatedDurationMinutes: _durationMinutes,
        distanceKm: _distanceKm,
        pricePerSeat: price,
        totalSeats: _availableSeats,
        availableSeats: _availableSeats,
        vehicleId: _selectedVehicle!.id,
        vehicleModel: _selectedVehicle!.displayName,
        vehicleRegistrationMasked: _selectedVehicle!.maskedRegistration,
        vehiclePhotoUrls: _selectedVehicle!.photoUrls,
        preferences: RidePreferences(
          luggageSize: _luggage,
          chatLevel: _chatLevel,
          acAvailable: _acAvailable,
          musicAllowed: _musicAllowed,
          smokingAllowed: _smokingAllowed,
          petsAllowed: _petsAllowed,
          womenOnly: _womenOnly,
          maxTwoInBack: _maxTwoInBack,
        ),
        description: _descController.text.trim(),
        instantBooking: _instantBooking,
        maxDetourMinutes: _maxDetourMinutes,
        encodedPolyline: _encodedPolyline,
      );

      final rideId = await ref.read(rideRepositoryProvider).publishRide(ride);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride published live! Passengers can now discover and book.'),
          backgroundColor: AppColors.success,
        ),
      );
      context.push('/ride/$rideId');
    } on AppFailure catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(firebaseAuthStateProvider).valueOrNull;
    final vehiclesAsync = ref.watch(userVehiclesProvider);
    final mapsService = ref.watch(mapsServiceProvider);

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Publish a Ride')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.directions_car_filled, size: 54, color: AppColors.navyPrimary),
                const SizedBox(height: 16),
                const Text(
                  'Share empty seats & split fuel costs',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sign in or create an account to publish rides across India.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 220,
                  child: ElevatedButton(
                    onPressed: () => context.push('/login'),
                    child: const Text('Sign In to Publish'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Publish a Ride')),
      body: Stepper(
        type: StepperType.vertical,
        currentStep: _step,
        onStepTapped: (idx) => setState(() => _step = idx),
        onStepContinue: () {
          if (_step < 4) {
            if (_step == 0 && (_origin == null || _destination == null)) {
              _showError('Please choose both origin and destination.');
              return;
            }
            setState(() => _step++);
          } else {
            _publishRide();
          }
        },
        onStepCancel: _step > 0 ? () => setState(() => _step--) : null,
        controlsBuilder: (ctx, details) {
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _publishing ? null : details.onStepContinue,
                    child: Text(
                      _step == 4
                          ? (_publishing ? 'Publishing...' : 'Publish Ride Now')
                          : 'Continue',
                    ),
                  ),
                ),
                if (_step > 0) ...[
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Back'),
                  ),
                ],
              ],
            ),
          );
        },
        steps: [
          // Step 1-3: Route & Intermediate Stops
          Step(
            isActive: _step >= 0,
            title: const Text('Route & Intermediate Stops'),
            subtitle: Text(_origin != null && _destination != null
                ? '${_origin!.city} → ${_destination!.city}'
                : 'Pickup, drop-off & optional stops'),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PlaceAutocompleteField(
                  label: 'Departure location',
                  icon: Icons.trip_origin,
                  mapsService: mapsService,
                  initialValue: _origin?.name ?? '',
                  onPlaceSelected: (place) {
                    setState(() => _origin = place);
                    _recalculateRoute();
                  },
                  onPickOnMap: () async {
                    final place = await Navigator.of(context).push<GeoPointPlace>(
                      MaterialPageRoute(
                        builder: (_) => const MapLocationPickerScreen(
                          title: 'Departure Point',
                        ),
                      ),
                    );
                    if (place != null) {
                      setState(() => _origin = place);
                      _recalculateRoute();
                    }
                  },
                ),
                const SizedBox(height: 12),
                PlaceAutocompleteField(
                  label: 'Destination location',
                  icon: Icons.location_on,
                  mapsService: mapsService,
                  initialValue: _destination?.name ?? '',
                  onPlaceSelected: (place) {
                    setState(() => _destination = place);
                    _recalculateRoute();
                  },
                  onPickOnMap: () async {
                    final place = await Navigator.of(context).push<GeoPointPlace>(
                      MaterialPageRoute(
                        builder: (_) => const MapLocationPickerScreen(
                          title: 'Destination Point',
                        ),
                      ),
                    );
                    if (place != null) {
                      setState(() => _destination = place);
                      _recalculateRoute();
                    }
                  },
                ),
                const SizedBox(height: 12),
                ..._stops.asMap().entries.map((entry) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.stop_circle_outlined, color: AppColors.warning),
                    title: Text('Stop ${entry.key + 1}: ${entry.value.city}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        setState(() => _stops.removeAt(entry.key));
                        _recalculateRoute();
                      },
                    ),
                  );
                }),
                PlaceAutocompleteField(
                  label: '+ Add intermediate stop (optional)',
                  icon: Icons.add_location_alt_outlined,
                  mapsService: mapsService,
                  onPlaceSelected: (place) {
                    setState(() => _stops.add(place));
                    _recalculateRoute();
                  },
                ),
                if (_calculatingRoute)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: LinearProgressIndicator(),
                  ),
                if (_distanceKm > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Estimated route: ${_distanceKm.toStringAsFixed(1)} km • ${Formatters.durationMinutes(_durationMinutes)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.tealAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Step 4-5: Schedule & Duration
          Step(
            isActive: _step >= 1,
            title: const Text('Date, Departure Time & Duration'),
            subtitle: Text(Formatters.dateTime(_combinedDeparture)),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today),
                  title: const Text('Departure Date'),
                  subtitle: Text(Formatters.dateFull(_departureDate)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _departureDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 180)),
                    );
                    if (picked != null) setState(() => _departureDate = picked);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.access_time),
                  title: const Text('Departure Time'),
                  subtitle: Text(_departureTime.format(context)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _departureTime,
                    );
                    if (picked != null) setState(() => _departureTime = picked);
                  },
                ),
                const SizedBox(height: 8),
                Text('Estimated Journey Duration: ${Formatters.durationMinutes(_durationMinutes)}'),
                Slider(
                  value: _durationMinutes.toDouble().clamp(30, 1440),
                  min: 30,
                  max: 1440,
                  divisions: 94,
                  onChanged: (v) => setState(() => _durationMinutes = v.round()),
                ),
              ],
            ),
          ),

          // Step 6-7: Seats & Cost-Sharing Price
          Step(
            isActive: _step >= 2,
            title: const Text('Seats & Cost-Sharing Price'),
            subtitle: Text('$_availableSeats seats • ₹${_priceController.text}/seat'),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('Available Passenger Seats:', style: TextStyle(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    IconButton(
                      onPressed: _availableSeats > 1
                          ? () => setState(() => _availableSeats--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '$_availableSeats',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: _availableSeats < 6
                          ? () => setState(() => _availableSeats++)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Price per Passenger (INR)',
                    prefixText: '₹ ',
                    helperText: 'Recommended fuel-split price: ₹$_suggestedPrice',
                  ),
                ),
                const SizedBox(height: 12),
                Text('Max pickup/drop detour: $_maxDetourMinutes mins'),
                Slider(
                  value: _maxDetourMinutes.toDouble(),
                  min: 0,
                  max: 45,
                  divisions: 9,
                  onChanged: (v) => setState(() => _maxDetourMinutes = v.round()),
                ),
              ],
            ),
          ),

          // Step 8-11: Vehicle, Preferences & Booking Method
          Step(
            isActive: _step >= 3,
            title: const Text('Vehicle, Preferences & Booking Mode'),
            subtitle: Text(_selectedVehicle?.displayName ?? 'Select vehicle & rules'),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                vehiclesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading vehicles: $e'),
                  data: (vehicles) {
                    if (_selectedVehicle == null && vehicles.isNotEmpty) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() => _selectedVehicle = vehicles.first);
                      });
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (vehicles.isNotEmpty)
                          DropdownButtonFormField<String>(
                            value: _selectedVehicle?.id ?? vehicles.first.id,
                            decoration: const InputDecoration(labelText: 'Select Vehicle'),
                            items: vehicles
                                .map((v) => DropdownMenuItem(
                                      value: v.id,
                                      child: Text('${v.displayName} (${v.maskedRegistration})'),
                                    ))
                                .toList(),
                            onChanged: (id) {
                              setState(() {
                                _selectedVehicle =
                                    vehicles.firstWhere((v) => v.id == id);
                              });
                            },
                          ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _showAddVehicleDialog(user.uid),
                          icon: const Icon(Icons.add),
                          label: const Text('Add New Vehicle'),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _luggage,
                  decoration: const InputDecoration(labelText: 'Luggage Allowance'),
                  items: const [
                    DropdownMenuItem(value: 'Small backpack only', child: Text('Small backpack only')),
                    DropdownMenuItem(value: 'Medium (1 cabin bag)', child: Text('Medium (1 cabin bag)')),
                    DropdownMenuItem(value: 'Large suitcase OK', child: Text('Large suitcase OK')),
                  ],
                  onChanged: (v) => setState(() => _luggage = v ?? _luggage),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _chatLevel,
                  decoration: const InputDecoration(labelText: 'Conversation Preference'),
                  items: const [
                    DropdownMenuItem(value: 'Friendly chat', child: Text('Friendly chat')),
                    DropdownMenuItem(value: 'Chatty when comfortable', child: Text('Chatty when comfortable')),
                    DropdownMenuItem(value: 'Quiet ride preferred', child: Text('Quiet ride preferred')),
                  ],
                  onChanged: (v) => setState(() => _chatLevel = v ?? _chatLevel),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Instant Booking Confirmation'),
                  subtitle: const Text('Passengers book immediately without waiting for manual approval'),
                  value: _instantBooking,
                  onChanged: (v) => setState(() => _instantBooking = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Air Conditioning Available'),
                  value: _acAvailable,
                  onChanged: (v) => setState(() => _acAvailable = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Max 2 passengers in the back seat'),
                  value: _maxTwoInBack,
                  onChanged: (v) => setState(() => _maxTwoInBack = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Music Allowed'),
                  value: _musicAllowed,
                  onChanged: (v) => setState(() => _musicAllowed = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pets Allowed'),
                  value: _petsAllowed,
                  onChanged: (v) => setState(() => _petsAllowed = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Smoking Allowed'),
                  value: _smokingAllowed,
                  onChanged: (v) => setState(() => _smokingAllowed = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _descController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Trip Notes & Pickup Instructions',
                    hintText: 'e.g. Starting sharp at 7 AM from Electronic City Toll Plaza.',
                  ),
                ),
              ],
            ),
          ),

          // Step 12: Preview & Publish
          Step(
            isActive: _step >= 4,
            title: const Text('Preview & Publish'),
            content: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_origin?.city ?? 'Origin'} → ${_destination?.city ?? 'Destination'}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text('Departure: ${Formatters.dateTime(_combinedDeparture)}'),
                  Text('Seats: $_availableSeats • Price: ₹${_priceController.text}/seat'),
                  Text('Vehicle: ${_selectedVehicle?.displayName ?? 'Not selected'}'),
                  Text('Booking mode: ${_instantBooking ? 'Instant Booking' : 'Manual Approval'}'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
