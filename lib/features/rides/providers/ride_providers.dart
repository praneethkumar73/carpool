import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/chat_models.dart';
import '../../../data/models/review_and_support_models.dart';
import '../../../data/models/ride_model.dart';
import '../../../data/models/vehicle_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/chat_and_social_repository.dart';
import '../../../data/repositories/ride_repository.dart';
import '../../../services/app_bootstrap.dart';
import '../../../services/fcm_notification_service.dart';
import '../../../services/maps_service.dart';
import '../../authentication/providers/auth_providers.dart';

final rideRepositoryProvider = Provider<RideRepository>((ref) => RideRepository());
final bookingRepositoryProvider = Provider<BookingRepository>((ref) => BookingRepository());
final chatSocialRepositoryProvider = Provider<ChatAndSocialRepository>((ref) => ChatAndSocialRepository());
final mapsServiceProvider = Provider<MapsService>((ref) => MapsService());
final fcmServiceProvider = Provider<FcmNotificationService>((ref) => FcmNotificationService());

final activeSearchFilterProvider = StateProvider<RideSearchFilter>((ref) {
  return const RideSearchFilter();
});

final upcomingRidesStreamProvider = StreamProvider<List<RideModel>>((ref) {
  if (!AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(rideRepositoryProvider).watchUpcomingRides();
});

final singleRideProvider = StreamProvider.family<RideModel?, String>((ref, rideId) {
  if (!AppBootstrap.isFirebaseReady) return Stream.value(null);
  return ref.watch(rideRepositoryProvider).watchRide(rideId);
});

final userVehiclesProvider = StreamProvider<List<VehicleModel>>((ref) {
  final uid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;
  if (uid == null || !AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(rideRepositoryProvider).watchUserVehicles(uid);
});

final driverRidesProvider = StreamProvider<List<RideModel>>((ref) {
  final uid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;
  if (uid == null || !AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(rideRepositoryProvider).watchDriverRides(uid);
});

final passengerBookingsProvider = StreamProvider<List<BookingModel>>((ref) {
  final uid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;
  if (uid == null || !AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(bookingRepositoryProvider).watchPassengerBookings(uid);
});

final driverBookingsProvider = StreamProvider<List<BookingModel>>((ref) {
  final uid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;
  if (uid == null || !AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(bookingRepositoryProvider).watchDriverBookings(uid);
});

final conversationsProvider = StreamProvider<List<ConversationModel>>((ref) {
  final uid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;
  if (uid == null || !AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(chatSocialRepositoryProvider).watchConversations(uid);
});

final rideAlertsProvider = StreamProvider<List<RideAlertModel>>((ref) {
  final uid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;
  if (uid == null || !AppBootstrap.isFirebaseReady) return Stream.value(const []);
  return ref.watch(chatSocialRepositoryProvider).watchUserRideAlerts(uid);
});
