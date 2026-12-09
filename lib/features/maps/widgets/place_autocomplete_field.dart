import 'dart:async';
import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../../data/models/ride_model.dart';
import '../../../services/maps_service.dart';

class PlaceAutocompleteField extends StatefulWidget {
  const PlaceAutocompleteField({
    super.key,
    required this.label,
    required this.icon,
    required this.mapsService,
    this.initialValue = '',
    required this.onPlaceSelected,
    this.onPickOnMap,
  });

  final String label;
  final IconData icon;
  final MapsService mapsService;
  final String initialValue;
  final void Function(GeoPointPlace place) onPlaceSelected;
  final VoidCallback? onPickOnMap;

  @override
  State<PlaceAutocompleteField> createState() => _PlaceAutocompleteFieldState();
}

class _PlaceAutocompleteFieldState extends State<PlaceAutocompleteField> {
  late final TextEditingController _controller;
  Timer? _debounce;
  List<PlaceSuggestion> _suggestions = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void didUpdateWidget(covariant PlaceAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue &&
        widget.initialValue != _controller.text) {
      _controller.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted) return;
      if (value.trim().length < 2) {
        setState(() => _suggestions = []);
        return;
      }
      setState(() => _loading = true);
      final results = await widget.mapsService.autocompleteIndia(value);
      if (!mounted) return;
      setState(() {
        _suggestions = results;
        _loading = false;
      });
    });
  }

  Future<void> _selectSuggestion(PlaceSuggestion item) async {
    setState(() {
      _suggestions = [];
      _loading = true;
      _controller.text = item.mainText;
    });
    final place = await widget.mapsService.fetchPlaceDetails(item);
    if (!mounted) return;
    setState(() => _loading = false);
    if (place != null) {
      widget.onPlaceSelected(place);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          onChanged: _onChanged,
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon: Icon(widget.icon, color: AppColors.navyPrimary),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (widget.onPickOnMap != null)
                  IconButton(
                    tooltip: 'Select on map',
                    icon: const Icon(Icons.map_outlined, color: AppColors.tealAccent),
                    onPressed: widget.onPickOnMap,
                  ),
              ],
            ),
          ),
        ),
        if (_suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _suggestions.length > 5 ? 5 : _suggestions.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final s = _suggestions[index];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.location_on_outlined, size: 20),
                  title: Text(s.mainText, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.secondaryText, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _selectSuggestion(s),
                );
              },
            ),
          ),
      ],
    );
  }
}
