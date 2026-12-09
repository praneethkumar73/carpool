class FirestorePaths {
  FirestorePaths._();

  static const String users = 'users';
  static const String driverProfiles = 'driverProfiles';
  static const String vehicles = 'vehicles';
  static const String rides = 'rides';
  static const String bookings = 'bookings';
  static const String conversations = 'conversations';
  static const String messages = 'messages';
  static const String payments = 'payments';
  static const String refunds = 'refunds';
  static const String reviews = 'reviews';
  static const String notifications = 'notifications';
  static const String savedRoutes = 'savedRoutes';
  static const String rideAlerts = 'rideAlerts';
  static const String reports = 'reports';
  static const String supportTickets = 'supportTickets';
  static const String verificationRequests = 'verificationRequests';
  static const String appSettings = 'appSettings';
  static const String auditLogs = 'auditLogs';

  static String userDoc(String uid) => '$users/$uid';
  static String driverProfileDoc(String uid) => '$driverProfiles/$uid';
  static String vehicleDoc(String vehicleId) => '$vehicles/$vehicleId';
  static String rideDoc(String rideId) => '$rides/$rideId';
  static String bookingDoc(String bookingId) => '$bookings/$bookingId';
  static String conversationDoc(String conversationId) => '$conversations/$conversationId';
  static String messageCollection(String conversationId) => '$conversations/$conversationId/$messages';
  static String userNotificationCollection(String uid) => '$users/$uid/$notifications';
}
