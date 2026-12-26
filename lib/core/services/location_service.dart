import 'dart:convert';
import 'dart:math';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../models/rideflow_models.dart';

enum LocationPermissionState {
  unknown,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

class LocationService {
  final http.Client _httpClient;
  String? lastSearchError;

  LocationService({http.Client? httpClient}) : _httpClient = httpClient ?? http.Client();

  static bool isValidCoordinate(double lat, double lng) =>
      lat.isFinite && lng.isFinite && lat >= -90.0 && lat <= 90.0 && lng >= -180.0 && lng <= 180.0;

  /// Comprehensive curated Indian locations (Metros, Airports, Railway Stations, IT Parks, Expressway Exits & Tier-1/2 Cities).
  /// First 10 indices are preserved for seeded intercity rides and popular routes.
  static const List<LocationPoint> curatedIndianPlaces = [
    // 0–9: Seeded corridor anchors
    LocationPoint(name: 'Bandra Kurla Complex', address: 'BKC Main Rd, Bandra East, Mumbai, Maharashtra', city: 'Mumbai', latitude: 19.0653, longitude: 72.8687),
    LocationPoint(name: 'Lonavala Expressway Exit', address: 'Mumbai–Pune Expy, Lonavala, Maharashtra', city: 'Lonavala', latitude: 18.7557, longitude: 73.4091),
    LocationPoint(name: 'Shivajinagar Hub', address: 'JM Road, Shivajinagar, Pune, Maharashtra', city: 'Pune', latitude: 18.5308, longitude: 73.8475),
    LocationPoint(name: 'Silk Board Junction', address: 'Outer Ring Rd, BTM Layout, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.9177, longitude: 77.6238),
    LocationPoint(name: 'Mysuru Palace Gate', address: 'Sayyaji Rao Rd, Mysuru, Karnataka', city: 'Mysuru', latitude: 12.3052, longitude: 76.6552),
    LocationPoint(name: 'Connaught Place', address: 'Inner Circle, New Delhi, Delhi', city: 'New Delhi', latitude: 28.6315, longitude: 77.2167),
    LocationPoint(name: 'Jaipur Sindhi Camp', address: 'Station Rd, Sindhi Camp, Jaipur, Rajasthan', city: 'Jaipur', latitude: 26.9221, longitude: 75.7995),
    LocationPoint(name: 'Gachibowli Circle', address: 'ORR / HITEC City Rd, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.4401, longitude: 78.3489),
    LocationPoint(name: 'Benz Circle', address: 'MG Road, Vijayawada, Andhra Pradesh', city: 'Vijayawada', latitude: 16.4997, longitude: 80.6561),
    LocationPoint(name: 'Koyambedu Terminal', address: '100 Feet Rd, CMBT, Chennai, Tamil Nadu', city: 'Chennai', latitude: 13.0694, longitude: 80.1948),

    // Mumbai / MMR
    LocationPoint(name: 'Mumbai Airport (CSMIA T2)', address: 'Sahar, Andheri East, Mumbai, Maharashtra', city: 'Mumbai', latitude: 19.0896, longitude: 72.8656),
    LocationPoint(name: 'Dadar TT Circle', address: 'Dr B Ambedkar Rd, Dadar East, Mumbai, Maharashtra', city: 'Mumbai', latitude: 19.0178, longitude: 72.8478),
    LocationPoint(name: 'Andheri East Metro', address: 'Western Express Hwy, Andheri East, Mumbai, Maharashtra', city: 'Mumbai', latitude: 19.1197, longitude: 72.8464),
    LocationPoint(name: 'Powai Hiranandani', address: 'Central Ave, Powai, Mumbai, Maharashtra', city: 'Mumbai', latitude: 19.1176, longitude: 72.9060),
    LocationPoint(name: 'Borivali National Park', address: 'Western Express Hwy, Borivali East, Mumbai, Maharashtra', city: 'Mumbai', latitude: 19.2288, longitude: 72.8641),
    LocationPoint(name: 'Thane Ghodbunder Road', address: 'Majiwada Junction, Thane West, Maharashtra', city: 'Thane', latitude: 19.2183, longitude: 72.9781),
    LocationPoint(name: 'Vashi Plaza', address: 'Sector 17, Vashi, Navi Mumbai, Maharashtra', city: 'Navi Mumbai', latitude: 19.0771, longitude: 72.9986),
    LocationPoint(name: 'Panvel Expressway Entry', address: 'Kalamboli Circle, Panvel, Navi Mumbai, Maharashtra', city: 'Navi Mumbai', latitude: 18.9894, longitude: 73.1175),

    // Pune
    LocationPoint(name: 'Hinjewadi Phase 2 IT Park', address: 'Rajiv Gandhi Infotech Park, Hinjewadi, Pune, Maharashtra', city: 'Pune', latitude: 18.5913, longitude: 73.7389),
    LocationPoint(name: 'Wakad Bhumkar Chowk', address: 'Mumbai–Bengaluru Hwy, Wakad, Pune, Maharashtra', city: 'Pune', latitude: 18.5987, longitude: 73.7615),
    LocationPoint(name: 'Pune Railway Station', address: 'Agarkar Nagar, Pune, Maharashtra', city: 'Pune', latitude: 18.5289, longitude: 73.8744),
    LocationPoint(name: 'Swargate Bus Stand', address: 'Satara Rd, Swargate, Pune, Maharashtra', city: 'Pune', latitude: 18.5018, longitude: 73.8636),
    LocationPoint(name: 'Pune Airport (Lohegaon)', address: 'New Airport Rd, Viman Nagar, Pune, Maharashtra', city: 'Pune', latitude: 18.5822, longitude: 73.9197),
    LocationPoint(name: 'Baner High Street', address: 'Baner Rd, Balewadi, Pune, Maharashtra', city: 'Pune', latitude: 18.5590, longitude: 73.7868),

    // Bengaluru
    LocationPoint(name: 'Kempegowda Intl Airport (BLR)', address: 'Devanahalli, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 13.1986, longitude: 77.7066),
    LocationPoint(name: 'Majestic Bus Stand (KBS)', address: 'Kempegowda Bus Station, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.9778, longitude: 77.5713),
    LocationPoint(name: 'Electronic City Phase 1', address: 'Hosur Rd, Electronic City, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.8452, longitude: 77.6602),
    LocationPoint(name: 'Whitefield ITPL', address: 'ITPL Main Rd, Whitefield, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.9850, longitude: 77.7363),
    LocationPoint(name: 'Koramangala Sony World', address: '80 Feet Rd, Koramangala, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.9352, longitude: 77.6245),
    LocationPoint(name: 'Indiranagar 100 Feet Rd', address: 'HAL 2nd Stage, Indiranagar, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.9784, longitude: 77.6408),
    LocationPoint(name: 'Hebbal Flyover', address: 'Bellary Rd, Hebbal, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 13.0358, longitude: 77.5970),
    LocationPoint(name: 'Marathahalli Bridge', address: 'Outer Ring Rd, Marathahalli, Bengaluru, Karnataka', city: 'Bengaluru', latitude: 12.9591, longitude: 77.6974),

    // Delhi NCR
    LocationPoint(name: 'Indira Gandhi Intl Airport (T3)', address: 'Aerocity, New Delhi, Delhi', city: 'New Delhi', latitude: 28.5562, longitude: 77.1000),
    LocationPoint(name: 'New Delhi Railway Station', address: 'Ajmeri Gate, Paharganj, New Delhi, Delhi', city: 'New Delhi', latitude: 28.6429, longitude: 77.2191),
    LocationPoint(name: 'Kashmere Gate ISBT', address: 'Ring Rd, Kashmere Gate, New Delhi, Delhi', city: 'New Delhi', latitude: 28.6675, longitude: 77.2282),
    LocationPoint(name: 'Anand Vihar ISBT', address: 'Anand Vihar, East Delhi, Delhi', city: 'New Delhi', latitude: 28.6469, longitude: 77.3160),
    LocationPoint(name: 'Gurugram Cyber City', address: 'DLF Phase 2, NH-48, Gurugram, Haryana', city: 'Gurugram', latitude: 28.4950, longitude: 77.0895),
    LocationPoint(name: 'IFFCO Chowk Gurugram', address: 'MG Road, Sector 29, Gurugram, Haryana', city: 'Gurugram', latitude: 28.4776, longitude: 77.0715),
    LocationPoint(name: 'Noida Sector 18 Metro', address: 'Atta Market, Sector 18, Noida, Uttar Pradesh', city: 'Noida', latitude: 28.5708, longitude: 77.3261),
    LocationPoint(name: 'Botanical Garden Metro', address: 'Sector 37, Noida, Uttar Pradesh', city: 'Noida', latitude: 28.5642, longitude: 77.3342),
    LocationPoint(name: 'Greater Noida Pari Chowk', address: 'Yamuna Expy Entry, Greater Noida, Uttar Pradesh', city: 'Greater Noida', latitude: 28.4651, longitude: 77.5105),
    LocationPoint(name: 'Faridabad Badarpur Border', address: 'Mathura Rd, Sector 37, Faridabad, Haryana', city: 'Faridabad', latitude: 28.4930, longitude: 77.3033),

    // Hyderabad & Telangana
    LocationPoint(name: 'Rajiv Gandhi Intl Airport (HYD)', address: 'Shamshabad, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.2403, longitude: 78.4294),
    LocationPoint(name: 'HITEC City Mindspace', address: 'Madhapur, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.4435, longitude: 78.3772),
    LocationPoint(name: 'Secunderabad Railway Station', address: 'Regimental Bazaar, Secunderabad, Telangana', city: 'Hyderabad', latitude: 17.4344, longitude: 78.5013),
    LocationPoint(name: 'Ameerpet Metro Hub', address: 'NH-65, Ameerpet, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.4375, longitude: 78.4483),
    LocationPoint(name: 'Kukatpally JNTU', address: 'KPHB Colony, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.4933, longitude: 78.3914),
    LocationPoint(name: 'LB Nagar Ring Road', address: 'Vijayawada Hwy, LB Nagar, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.3457, longitude: 78.5522),
    LocationPoint(name: 'Banjara Hills Road No 12', address: 'Banjara Hills, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.4126, longitude: 78.4398),
    LocationPoint(name: 'Miyapur X Roads', address: 'Bollaram Rd, Miyapur, Hyderabad, Telangana', city: 'Hyderabad', latitude: 17.4968, longitude: 78.3614),
    LocationPoint(name: 'Warangal Hanamkonda', address: 'Bus Stand Rd, Hanamkonda, Warangal, Telangana', city: 'Warangal', latitude: 18.0001, longitude: 79.5581),

    // Andhra Pradesh
    LocationPoint(name: 'Visakhapatnam RTC Complex', address: 'Dwaraka Nagar, Visakhapatnam, Andhra Pradesh', city: 'Visakhapatnam', latitude: 17.7241, longitude: 83.3067),
    LocationPoint(name: 'Tirupati Railway Station', address: 'Tilak Rd, Tirupati, Andhra Pradesh', city: 'Tirupati', latitude: 13.6288, longitude: 79.4192),
    LocationPoint(name: 'Guntur NTR Bus Stand', address: 'GNT Rd, Guntur, Andhra Pradesh', city: 'Guntur', latitude: 16.3067, longitude: 80.4365),
    LocationPoint(name: 'Rajahmundry Kotipalli', address: 'Main Rd, Rajamahendravaram, Andhra Pradesh', city: 'Rajahmundry', latitude: 17.0005, longitude: 81.8040),
    LocationPoint(name: 'Nellore RTC Bus Stand', address: 'Grand Trunk Rd, Nellore, Andhra Pradesh', city: 'Nellore', latitude: 14.4426, longitude: 79.9865),
    LocationPoint(name: 'Kurnool Bellary Chowrasta', address: 'NH-44, Kurnool, Andhra Pradesh', city: 'Kurnool', latitude: 15.8281, longitude: 78.0373),

    // Chennai, Tamil Nadu & Kerala
    LocationPoint(name: 'Chennai Intl Airport (MAA)', address: 'GST Rd, Meenambakkam, Chennai, Tamil Nadu', city: 'Chennai', latitude: 12.9941, longitude: 80.1709),
    LocationPoint(name: 'Chennai Central Station', address: 'Park Town, Chennai, Tamil Nadu', city: 'Chennai', latitude: 13.0827, longitude: 80.2707),
    LocationPoint(name: 'Guindy Kathipara Junction', address: 'GST Rd, Guindy, Chennai, Tamil Nadu', city: 'Chennai', latitude: 13.0067, longitude: 80.2054),
    LocationPoint(name: 'OMR Sholinganallur', address: 'Rajiv Gandhi Salai, Chennai, Tamil Nadu', city: 'Chennai', latitude: 12.9010, longitude: 80.2279),
    LocationPoint(name: 'Tambaram Sanatorium', address: 'GST Rd, Tambaram, Chennai, Tamil Nadu', city: 'Chennai', latitude: 12.9249, longitude: 80.1000),
    LocationPoint(name: 'Coimbatore Gandhipuram', address: 'Cross Cut Rd, Gandhipuram, Coimbatore, Tamil Nadu', city: 'Coimbatore', latitude: 11.0168, longitude: 76.9558),
    LocationPoint(name: 'Madurai Mattuthavani', address: 'MGR Bus Stand, Madurai, Tamil Nadu', city: 'Madurai', latitude: 9.9390, longitude: 78.1583),
    LocationPoint(name: 'Puducherry White Town', address: 'Beach Rd, Puducherry', city: 'Puducherry', latitude: 11.9338, longitude: 79.8350),
    LocationPoint(name: 'Kochi Edappally / Lulu Mall', address: 'NH-66, Edappally, Kochi, Kerala', city: 'Kochi', latitude: 10.0261, longitude: 76.3125),
    LocationPoint(name: 'Thiruvananthapuram Thampanoor', address: 'Central Railway Stn, Thiruvananthapuram, Kerala', city: 'Thiruvananthapuram', latitude: 8.4875, longitude: 76.9525),
    LocationPoint(name: 'Kozhikode Mavoor Road', address: 'KSRTC Terminal, Kozhikode, Kerala', city: 'Kozhikode', latitude: 11.2588, longitude: 75.7804),

    // Kolkata & East India
    LocationPoint(name: 'Kolkata Airport (CCU)', address: 'Dum Dum, Kolkata, West Bengal', city: 'Kolkata', latitude: 22.6547, longitude: 88.4467),
    LocationPoint(name: 'Howrah Railway Station', address: 'Station Rd, Howrah, Kolkata, West Bengal', city: 'Kolkata', latitude: 22.5839, longitude: 88.3426),
    LocationPoint(name: 'Salt Lake Sector V', address: 'Bidhannagar, Kolkata, West Bengal', city: 'Kolkata', latitude: 22.5726, longitude: 88.4310),
    LocationPoint(name: 'Bhubaneswar Master Canteen', address: 'Janpath Rd, Bhubaneswar, Odisha', city: 'Bhubaneswar', latitude: 20.2668, longitude: 85.8436),
    LocationPoint(name: 'Patna Dakbungalow Chowk', address: 'Fraser Rd, Patna, Bihar', city: 'Patna', latitude: 25.6110, longitude: 85.1376),
    LocationPoint(name: 'Ranchi Firayalal Chowk', address: 'Main Rd, Ranchi, Jharkhand', city: 'Ranchi', latitude: 23.3688, longitude: 85.3256),
    LocationPoint(name: 'Guwahati Paltan Bazar', address: 'GS Rd, Guwahati, Assam', city: 'Guwahati', latitude: 26.1818, longitude: 91.7510),

    // Gujarat, Rajasthan, MP & Rest of West/North
    LocationPoint(name: 'Ahmedabad SG Highway', address: 'Prahlad Nagar, Ahmedabad, Gujarat', city: 'Ahmedabad', latitude: 23.0225, longitude: 72.5076),
    LocationPoint(name: 'Surat Railway Station', address: 'Varachha Rd, Surat, Gujarat', city: 'Surat', latitude: 21.2049, longitude: 72.8407),
    LocationPoint(name: 'Vadodara Alkapuri', address: 'RC Dutt Rd, Vadodara, Gujarat', city: 'Vadodara', latitude: 22.3072, longitude: 73.1812),
    LocationPoint(name: 'Rajkot Race Course', address: 'Ring Rd, Rajkot, Gujarat', city: 'Rajkot', latitude: 22.3039, longitude: 70.8022),
    LocationPoint(name: 'Jaipur Intl Airport (JAI)', address: 'Sanganer, Jaipur, Rajasthan', city: 'Jaipur', latitude: 26.8242, longitude: 75.8122),
    LocationPoint(name: 'Udaipur Fateh Sagar', address: 'Chetak Circle, Udaipur, Rajasthan', city: 'Udaipur', latitude: 24.5854, longitude: 73.7125),
    LocationPoint(name: 'Jodhpur Paota Circle', address: 'Mandore Rd, Jodhpur, Rajasthan', city: 'Jodhpur', latitude: 26.2923, longitude: 73.0389),
    LocationPoint(name: 'Indore Vijay Nagar', address: 'AB Road, Vijay Nagar, Indore, Madhya Pradesh', city: 'Indore', latitude: 22.7533, longitude: 75.8937),
    LocationPoint(name: 'Bhopal Rani Kamlapati Stn', address: 'Habibganj, Bhopal, Madhya Pradesh', city: 'Bhopal', latitude: 23.2295, longitude: 77.4388),
    LocationPoint(name: 'Nagpur Sitabuldi', address: 'Variety Square, Nagpur, Maharashtra', city: 'Nagpur', latitude: 21.1458, longitude: 79.0882),
    LocationPoint(name: 'Nashik CBS Stand', address: 'Trimbak Rd, Nashik, Maharashtra', city: 'Nashik', latitude: 19.9975, longitude: 73.7898),
    LocationPoint(name: 'Goa Panaji Bus Stand', address: 'Patto, Panaji, Goa', city: 'Goa', latitude: 15.4909, longitude: 73.8278),
    LocationPoint(name: 'Chandigarh ISBT Sector 43', address: 'Sector 43, Chandigarh', city: 'Chandigarh', latitude: 30.7186, longitude: 76.7429),
    LocationPoint(name: 'Amritsar Hall Gate', address: 'GT Road, Amritsar, Punjab', city: 'Amritsar', latitude: 31.6340, longitude: 74.8723),
    LocationPoint(name: 'Agra Taj East Gate', address: 'Fatehabad Rd, Agra, Uttar Pradesh', city: 'Agra', latitude: 27.1767, longitude: 78.0081),
    LocationPoint(name: 'Lucknow Gomti Nagar', address: 'Vibhuti Khand, Lucknow, Uttar Pradesh', city: 'Lucknow', latitude: 26.8500, longitude: 81.0000),
    LocationPoint(name: 'Varanasi Cantt Station', address: 'GT Road, Varanasi, Uttar Pradesh', city: 'Varanasi', latitude: 25.3266, longitude: 82.9864),
    LocationPoint(name: 'Dehradun ISBT', address: 'Saharanpur Rd, Dehradun, Uttarakhand', city: 'Dehradun', latitude: 30.2896, longitude: 77.9977),
    LocationPoint(name: 'Mangaluru KSRTC Bejai', address: 'Bejai Main Rd, Mangaluru, Karnataka', city: 'Mangaluru', latitude: 12.8857, longitude: 74.8424),
  ];

  /// Requests Android runtime location permission and fetches user's real GPS location in India.
  Future<({LocationPermissionState state, LocationPoint? location, String? message})> requestAndFetchCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return (
          state: LocationPermissionState.serviceDisabled,
          location: null,
          message: 'Location (GPS) is turned off. Please enable Location Services on your phone.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return (
          state: LocationPermissionState.denied,
          location: null,
          message: 'Location permission denied. Allow location access to autofill nearby Indian pickup points.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return (
          state: LocationPermissionState.deniedForever,
          location: null,
          message: 'Location permission is permanently denied. Open App Settings to enable it.',
        );
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) {
        return (
          state: LocationPermissionState.granted,
          location: null,
          message: 'Permission granted, acquiring GPS fix...',
        );
      }

      final resolved = await reverseGeocode(pos.latitude, pos.longitude);
      return (
        state: LocationPermissionState.granted,
        location: resolved,
        message: null,
      );
    } catch (_) {
      return (
        state: LocationPermissionState.denied,
        location: null,
        message: 'Could not read device GPS right now.',
      );
    }
  }

  Future<void> openAppLocationSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }

  /// Zero-latency instant offline Indian location autofill, sorted by relevance + GPS proximity.
  List<LocationPoint> filterLocalInstant(String query, {double? biasLat, double? biasLng}) {
    final q = query.trim().toLowerCase();
    final List<LocationPoint> matches;
    if (q.isEmpty) {
      matches = List<LocationPoint>.from(curatedIndianPlaces);
    } else {
      matches = curatedIndianPlaces.where((p) {
        return p.name.toLowerCase().contains(q) ||
            p.city.toLowerCase().contains(q) ||
            p.address.toLowerCase().contains(q);
      }).toList();
    }

    matches.sort((a, b) {
      if (q.isNotEmpty) {
        final aStarts = a.name.toLowerCase().startsWith(q) || a.city.toLowerCase().startsWith(q);
        final bStarts = b.name.toLowerCase().startsWith(q) || b.city.toLowerCase().startsWith(q);
        if (aStarts != bStarts) return aStarts ? -1 : 1;
      }
      if (biasLat != null && biasLng != null) {
        final da = _haversineKm(biasLat, biasLng, a.latitude, a.longitude);
        final db = _haversineKm(biasLat, biasLng, b.latitude, b.longitude);
        return da.compareTo(db);
      }
      return 0;
    });

    return matches.take(15).toList();
  }

  /// Hybrid BlaBlaCar/Uber/Ola-style Indian autocomplete:
  /// 1) Queries Photon OSM prefix autocomplete restricted to India bounding box & biased around user's GPS
  /// 2) Falls back to Nominatim India (`countrycodes=in`)
  /// 3) Merges & deduplicates with curated local Indian locations!
  Future<List<LocationPoint>> searchPlaces(String query, {double? biasLat, double? biasLng}) async {
    final trimmed = query.trim();
    lastSearchError = null;
    final local = filterLocalInstant(trimmed, biasLat: biasLat, biasLng: biasLng);
    if (trimmed.isEmpty) return local;

    final remote = <LocationPoint>[];
    String? providerErr;

    // 1. Photon fast prefix autocomplete biased to India + user's GPS
    try {
      final params = <String, String>{
        'q': trimmed,
        'limit': '8',
        'lang': 'en',
        'bbox': '68.1,6.5,97.4,35.7', // India bounding box
        if (biasLat != null && biasLng != null && isValidCoordinate(biasLat, biasLng)) 'lat': biasLat.toStringAsFixed(5),
        if (biasLat != null && biasLng != null && isValidCoordinate(biasLat, biasLng)) 'lon': biasLng.toStringAsFixed(5),
      };
      final uri = Uri.https('photon.komoot.io', '/api/', params);
      final res = await _httpClient.get(uri, headers: {'User-Agent': 'RideFlowFlutter/1.0'}).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          final features = (decoded['features'] as List<dynamic>? ?? []);
          for (final raw in features) {
            if (raw is! Map) continue;
            final f = Map<String, dynamic>.from(raw);
            final props = f['properties'] is Map ? Map<String, dynamic>.from(f['properties'] as Map) : const <String, dynamic>{};
            final country = (props['country'] ?? '').toString().toLowerCase();
            final countryCode = (props['countrycode'] ?? '').toString().toLowerCase();
            if (countryCode.isNotEmpty && countryCode != 'in' && !country.contains('india')) {
              continue;
            }
            final geom = f['geometry'] is Map ? Map<String, dynamic>.from(f['geometry'] as Map) : const <String, dynamic>{};
            final coords = (geom['coordinates'] as List<dynamic>? ?? []);
            if (coords.length < 2 || coords[0] is! num || coords[1] is! num) continue;
            final lng = (coords[0] as num).toDouble();
            final lat = (coords[1] as num).toDouble();
            if (!isValidCoordinate(lat, lng)) continue;

            final name = (props['name'] ?? props['street'] ?? props['city'] ?? '').toString().trim();
            if (name.isEmpty) continue;
            final city = (props['city'] ?? props['county'] ?? props['district'] ?? props['state'] ?? name).toString().trim();
            final state = (props['state'] ?? '').toString().trim();
            final locality = (props['district'] ?? props['locality'] ?? props['street'] ?? '').toString().trim();
            final addrParts = [
              if (locality.isNotEmpty && locality != name) locality,
              if (city.isNotEmpty && city != name) city,
              if (state.isNotEmpty) state,
              'India',
            ];

            remote.add(
              LocationPoint(
                name: name,
                address: addrParts.join(', '),
                city: city,
                latitude: lat,
                longitude: lng,
              ),
            );
          }
        } else {
          providerErr = 'Location provider returned an unexpected response.';
        }
      } else {
        providerErr = 'Location lookup failed (HTTP ${res.statusCode}).';
      }
    } catch (_) {
      providerErr = 'Unable to reach location provider.';
    }

    // 2. Fallback to Nominatim India if Photon returned fewer than 3 hits
    if (remote.length < 3) {
      try {
        final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(trimmed)}&format=json&limit=6&addressdetails=1&countrycodes=in',
        );
        final res = await _httpClient.get(uri, headers: {'User-Agent': 'RideFlowFlutter/1.0'}).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          if (decoded is List<dynamic>) {
            for (final item in decoded) {
              if (item is! Map) continue;
              final map = Map<String, dynamic>.from(item);
              final lat = double.tryParse((map['lat'] ?? '').toString());
              final lng = double.tryParse((map['lon'] ?? '').toString());
              if (lat == null || lng == null || !isValidCoordinate(lat, lng)) continue;
              final display = (map['display_name'] ?? '').toString().trim();
              if (display.isEmpty) continue;
              final parts = display.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
              if (parts.isEmpty) continue;
              final addr = map['address'] is Map ? Map<String, dynamic>.from(map['address'] as Map) : null;
              final city = (addr?['city'] ?? addr?['town'] ?? addr?['state_district'] ?? parts.first).toString().trim();
              remote.add(
                LocationPoint(
                  name: parts.first,
                  address: display,
                  city: city.isNotEmpty ? city : parts.first,
                  latitude: lat,
                  longitude: lng,
                ),
              );
            }
          } else {
            providerErr ??= 'Location provider returned an unexpected response.';
          }
        } else {
          providerErr ??= 'Location lookup failed (HTTP ${res.statusCode}).';
        }
      } catch (_) {
        providerErr ??= 'Unable to reach location provider.';
      }
    }

    // 3. Merge & deduplicate valid local + remote hits (SRC-043: NEVER fabricate coordinates on failure!)
    final merged = <LocationPoint>[];
    final seen = <String>{};
    for (final p in [...local, ...remote]) {
      if (!isValidCoordinate(p.latitude, p.longitude)) continue;
      final key = '${p.name.toLowerCase()}|${p.city.toLowerCase()}';
      if (seen.add(key)) {
        merged.add(p);
      }
    }

    if (merged.isEmpty) {
      lastSearchError = providerErr ?? 'No matching Indian locations found for "$trimmed".';
      return const [];
    }

    if (biasLat != null && biasLng != null) {
      merged.sort((a, b) {
        final q = trimmed.toLowerCase();
        final aExact = a.name.toLowerCase().startsWith(q) || a.city.toLowerCase().startsWith(q);
        final bExact = b.name.toLowerCase().startsWith(q) || b.city.toLowerCase().startsWith(q);
        if (aExact != bExact) return aExact ? -1 : 1;
        final da = _haversineKm(biasLat, biasLng, a.latitude, a.longitude);
        final db = _haversineKm(biasLat, biasLng, b.latitude, b.longitude);
        return da.compareTo(db);
      });
    }

    return merged.take(12).toList();
  }

  Future<LocationPoint> reverseGeocode(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json&addressdetails=1',
      );
      final res = await http.get(uri, headers: {'User-Agent': 'RideFlowFlutter/1.0'}).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final map = jsonDecode(res.body) as Map<String, dynamic>;
        final display = (map['display_name'] ?? '').toString();
        if (display.isNotEmpty) {
          final parts = display.split(',').map((e) => e.trim()).toList();
          final addr = map['address'] as Map<String, dynamic>?;
          final suburb = (addr?['suburb'] ?? addr?['neighbourhood'] ?? addr?['road'] ?? parts.first).toString();
          final city = (addr?['city'] ?? addr?['town'] ?? addr?['state_district'] ?? addr?['county'] ?? (parts.length > 1 ? parts[1] : parts.first)).toString();
          return LocationPoint(
            name: suburb,
            address: display,
            city: city,
            latitude: lat,
            longitude: lng,
          );
        }
      }
    } catch (_) {}

    return LocationPoint(
      name: 'Current Location',
      address: '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}, India',
      city: 'India',
      latitude: lat,
      longitude: lng,
    );
  }

  String? formatDistanceFrom(LocationPoint target, {double? fromLat, double? fromLng}) {
    if (fromLat == null || fromLng == null) return null;
    final km = _haversineKm(fromLat, fromLng, target.latitude, target.longitude);
    if (km < 1.0) return '${(km * 1000).round()} m';
    if (km < 10.0) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }

  ({int distanceKm, String durationText}) estimateRoute(LocationPoint origin, LocationPoint destination) {
    final km = _haversineKm(origin.latitude, origin.longitude, destination.latitude, destination.longitude).round().clamp(18, 2500);
    final hrs = km ~/ 65;
    final mins = ((km % 65) * 60) ~/ 65;
    final text = hrs > 0 ? '${hrs}h ${mins}m' : '${mins.clamp(20, 59)}m';
    return (distanceKm: km, durationText: text);
  }

  double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;
    final a = pow(sin(dLat / 2), 2) + cos(lat1 * pi / 180) * cos(lat2 * pi / 180) * pow(sin(dLon / 2), 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }
}
