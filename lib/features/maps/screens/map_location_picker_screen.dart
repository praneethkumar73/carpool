import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../app/theme/app_theme.dart';
import '../../../data/models/ride_model.dart';
import '../../../services/maps_service.dart';

class MapLocationPickerScreen extends StatefulWidget {
  const MapLocationPickerScreen({
    super.key,
    this.initialLat = 12.9716,
    this.initialLng = 77.5946,
    this.title = 'Select Location on Map',
  });

  final double initialLat;
  final double initialLng;
  final String title;

  @override
  State<MapLocationPickerScreen> createState() => _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  late LatLng _selected;
  final _labelController = TextEditingController();
  final _cityController = TextEditingController(text: 'Bengaluru');
  GoogleMapController? _mapController;

  @override
  void initState() {
    super.initState();
    _selected = LatLng(widget.initialLat, widget.initialLng);
  }

  @override
  void dispose() {
    _labelController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    final pos = await MapsService().getCurrentLocation();
    if (pos == null || !mounted) return;
    setState(() => _selected = LatLng(pos.latitude, pos.longitude));
    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(_selected, 15));
  }

  void _confirm() {
    final city = _cityController.text.trim().isEmpty
        ? 'Selected City'
        : _cityController.text.trim();
    final name = _labelController.text.trim().isEmpty
        ? '$city Pickup Point'
        : _labelController.text.trim();

    Navigator.of(context).pop(
      GeoPointPlace(
        name: name,
        city: city,
        address: '$name, $city, India',
        lat: _selected.latitude,
        lng: _selected.longitude,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'My Current Location',
            icon: const Icon(Icons.my_location),
            onPressed: _useCurrentLocation,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(target: _selected, zoom: 13),
                  onMapCreated: (c) => _mapController = c,
                  onCameraMove: (pos) => _selected = pos.target,
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                ),
                const IgnorePointer(
                  child: Icon(Icons.location_pin, size: 46, color: AppColors.navyPrimary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Coordinates: ${_selected.latitude.toStringAsFixed(5)}, ${_selected.longitude.toStringAsFixed(5)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cityController,
                        decoration: const InputDecoration(labelText: 'City'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _labelController,
                        decoration: const InputDecoration(
                          labelText: 'Landmark / Point Name',
                          hintText: 'e.g. Silk Board Junction',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _confirm,
                  child: const Text('Confirm Pin Location'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
