import 'dart:convert';
import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../core/utils/env_config.dart';
import '../data/models/ride_model.dart';

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.placeId,
    required this.description,
    required this.mainText,
    required this.secondaryText,
  });

  final String placeId;
  final String description;
  final String mainText;
  final String secondaryText;
}

class RouteEstimate {
  const RouteEstimate({
    required this.distanceKm,
    required this.durationMinutes,
    required this.encodedPolyline,
  });

  final double distanceKm;
  final int durationMinutes;
  final String encodedPolyline;
}

class MapsService {
  MapsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<Position?> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return null;
    }
    if (permission == LocationPermission.deniedForever) return null;

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  /// Queries Google Places Autocomplete restricted to India (`components=country:in`)
  Future<List<PlaceSuggestion>> autocompleteIndia(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    if (!EnvConfig.hasMapsKey) {
      return _fallbackIndianCities(trimmed);
    }

    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/autocomplete/json',
      {
        'input': trimmed,
        'components': 'country:in',
        'key': EnvConfig.googleMapsApiKey,
      },
    );

    final res = await _client.get(uri);
    if (res.statusCode != 200) return _fallbackIndianCities(trimmed);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final predictions = (data['predictions'] as List<dynamic>? ?? const []);
    return predictions.map((p) {
      final sf = (p['structured_formatting'] as Map<String, dynamic>? ?? const {});
      return PlaceSuggestion(
        placeId: (p['place_id'] ?? '') as String,
        description: (p['description'] ?? '') as String,
        mainText: (sf['main_text'] ?? p['description'] ?? '') as String,
        secondaryText: (sf['secondary_text'] ?? 'India') as String,
      );
    }).toList();
  }

  Future<GeoPointPlace?> fetchPlaceDetails(PlaceSuggestion suggestion) async {
    if (!EnvConfig.hasMapsKey || suggestion.placeId.startsWith('local_')) {
      return _resolveLocalIndianCity(suggestion.mainText);
    }

    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/details/json',
      {
        'place_id': suggestion.placeId,
        'fields': 'name,formatted_address,geometry,address_components',
        'key': EnvConfig.googleMapsApiKey,
      },
    );

    final res = await _client.get(uri);
    if (res.statusCode != 200) return _resolveLocalIndianCity(suggestion.mainText);

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final result = data['result'] as Map<String, dynamic>?;
    if (result == null) return _resolveLocalIndianCity(suggestion.mainText);

    final loc = result['geometry']?['location'] as Map<String, dynamic>? ?? const {};
    String city = suggestion.mainText;
    final components = result['address_components'] as List<dynamic>? ?? const [];
    for (final c in components) {
      final types = List<String>.from(c['types'] ?? const []);
      if (types.contains('locality')) {
        city = c['long_name'] as String;
        break;
      }
    }

    return GeoPointPlace(
      name: (result['name'] ?? suggestion.mainText) as String,
      city: city,
      address: (result['formatted_address'] ?? suggestion.description) as String,
      lat: (loc['lat'] ?? 12.9716).toDouble(),
      lng: (loc['lng'] ?? 77.5946).toDouble(),
      placeId: suggestion.placeId,
    );
  }

  Future<RouteEstimate> calculateRoute({
    required GeoPointPlace origin,
    required GeoPointPlace destination,
    List<GeoPointPlace> waypoints = const [],
  }) async {
    if (EnvConfig.hasMapsKey) {
      final params = <String, String>{
        'origin': '${origin.lat},${origin.lng}',
        'destination': '${destination.lat},${destination.lng}',
        'mode': 'driving',
        'key': EnvConfig.googleMapsApiKey,
      };
      if (waypoints.isNotEmpty) {
        params['waypoints'] = waypoints.map((w) => '${w.lat},${w.lng}').join('|');
      }
      final uri = Uri.https('maps.googleapis.com', '/maps/api/directions/json', params);
      final res = await _client.get(uri);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final routes = data['routes'] as List<dynamic>? ?? const [];
        if (routes.isNotEmpty) {
          final route = routes.first as Map<String, dynamic>;
          final legs = route['legs'] as List<dynamic>? ?? const [];
          double meters = 0;
          double seconds = 0;
          for (final leg in legs) {
            meters += (leg['distance']?['value'] ?? 0) as num;
            seconds += (leg['duration']?['value'] ?? 0) as num;
          }
          final poly = (route['overview_polyline']?['points'] ?? '') as String;
          return RouteEstimate(
            distanceKm: double.parse((meters / 1000).toStringAsFixed(1)),
            durationMinutes: math.max(15, (seconds / 60).round()),
            encodedPolyline: poly,
          );
        }
      }
    }

    // Haversine road-factor fallback when API key is not configured
    final straightKm = haversineKm(origin.lat, origin.lng, destination.lat, destination.lng);
    final roadKm = double.parse((straightKm * 1.24).toStringAsFixed(1));
    final durationMins = math.max(20, ((roadKm / 52.0) * 60).round());
    return RouteEstimate(
      distanceKm: roadKm,
      durationMinutes: durationMins,
      encodedPolyline: '',
    );
  }

  static double haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static const Map<String, List<double>> _indianCityCoords = {
    'Bengaluru': [12.9716, 77.5946],
    'Mysuru': [12.2958, 76.6394],
    'Chennai': [13.0827, 80.2707],
    'Hyderabad': [17.3850, 78.4867],
    'Vijayawada': [16.5062, 80.6480],
    'Mumbai': [19.0760, 72.8777],
    'Pune': [18.5204, 73.8567],
    'Delhi': [28.6139, 77.2090],
    'Jaipur': [26.9124, 75.7873],
    'Ahmedabad': [23.0225, 72.5714],
    'Kochi': [9.9312, 76.2673],
    'Coimbatore': [11.0168, 76.9558],
    'Kolkata': [22.5726, 88.3639],
    'Chandigarh': [30.7333, 76.7794],
  };

  List<PlaceSuggestion> _fallbackIndianCities(String query) {
    final q = query.toLowerCase();
    return _indianCityCoords.keys
        .where((city) => city.toLowerCase().contains(q))
        .map((city) => PlaceSuggestion(
              placeId: 'local_${city.toLowerCase()}',
              description: '$city, India',
              mainText: city,
              secondaryText: 'India',
            ))
        .toList();
  }

  GeoPointPlace _resolveLocalIndianCity(String cityName) {
    final match = _indianCityCoords.entries.firstWhere(
      (e) => e.key.toLowerCase() == cityName.trim().toLowerCase(),
      orElse: () => const MapEntry('Bengaluru', [12.9716, 77.5946]),
    );
    return GeoPointPlace(
      name: cityName.trim(),
      city: cityName.trim(),
      address: '${cityName.trim()}, India',
      lat: match.value[0],
      lng: match.value[1],
    );
  }
}
