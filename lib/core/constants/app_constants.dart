class AppConstants {
  AppConstants._();

  static const String appName = 'RideFlow';
  static const String appTagline = 'Smart Intercity & Daily Carpooling for India';
  static const String currencySymbol = '₹';
  static const String currencyCode = 'INR';
  static const String supportEmail = 'support@rideflow.in';
  static const String emergencyHelpline = '112';

  // Platform defaults (overridden dynamically from Firestore appSettings/global)
  static const double defaultPlatformFeePercent = 10.0;
  static const int bookingExpiryMinutes = 15;
  static const int maxSeatsPerRide = 6;
  static const double defaultSuggestedRatePerKm = 2.5;

  // Major Indian Corridors for quick discovery
  static const List<Map<String, String>> popularIndianRoutes = [
    {'from': 'Bengaluru', 'to': 'Mysuru', 'distance': '145 km', 'avgPrice': '320'},
    {'from': 'Mumbai', 'to': 'Pune', 'distance': '150 km', 'avgPrice': '350'},
    {'from': 'Delhi', 'to': 'Jaipur', 'distance': '280 km', 'avgPrice': '620'},
    {'from': 'Hyderabad', 'to': 'Vijayawada', 'distance': '275 km', 'avgPrice': '580'},
    {'from': 'Chennai', 'to': 'Bengaluru', 'distance': '346 km', 'avgPrice': '720'},
  ];
}
