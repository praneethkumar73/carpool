import 'package:go_router/go_router.dart';
import '../core/models/rideflow_models.dart';
import '../core/state/rideflow_controller.dart';
import '../features/admin/admin_screens.dart';
import '../features/auth/auth_screens.dart';
import '../features/booking/booking_screens.dart';
import '../features/communication/communication_screens.dart';
import '../features/driver/driver_management_screens.dart';
import '../features/driver/driver_role_screens.dart';
import '../features/driver/publish_ride_screens.dart';
import '../features/profile/profile_screens_part1.dart';
import '../features/profile/profile_screens_part2.dart';
import '../features/search/search_screens_part1.dart';
import '../features/search/search_screens_part2.dart';

/// Builds the canonical GoRouter with session-aware initialLocation and automatic route tracking
/// so returning from another app restores the user's exact screen without restarting from Splash.
GoRouter createRideFlowRouter({
  RideFlowController? controller,
  String? initialLocation,
}) {
  final startLoc = initialLocation ??
      (controller != null && controller.isAuthenticated
          ? controller.resolveInitialRoute()
          : '/splash');

  const publicAuthPaths = <String>{
    '/splash',
    '/onboarding',
    '/login',
    '/register',
    '/forgot-password',
    '/otp',
    '/phone-email-verification',
    '/id-verification',
    '/help',
  };

  final router = GoRouter(
    initialLocation: startLoc,
    refreshListenable: controller,
    redirect: (context, state) {
      final path = state.uri.path;
      // SRC-037: Protect all non-auth routes when unauthenticated
      if (controller != null && !controller.isAuthenticated && !publicAuthPaths.contains(path)) {
        return '/login';
      }
      // Passengers cannot access Publish Ride routes
      if (controller != null &&
          controller.activeRole == UserRole.passenger &&
          path.startsWith('/publish')) {
        return '/home';
      }
      return null;
    },
    routes: _rideFlowRoutes,
  );

  if (controller != null) {
    router.routerDelegate.addListener(() {
      final config = router.routerDelegate.currentConfiguration;
      if (config.isNotEmpty) {
        controller.recordRoute(config.uri.toString());
      }
    });
  }

  return router;
}

/// Canonical GoRouter connecting all 64 screens of the RideFlow UI/UX Design Atlas.
final rideFlowRouter = createRideFlowRouter();

final List<RouteBase> _rideFlowRoutes = [
    // 01–10: Auth & Verification
    GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
    GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordScreen()),
    GoRoute(path: '/otp', builder: (_, __) => const OtpVerificationScreen()),
    GoRoute(path: '/id-verification', builder: (_, __) => const IdVerificationScreen()),
    GoRoute(path: '/phone-email-verification', builder: (_, __) => const PhoneEmailVerificationScreen()),

    // 11–24: Passenger Search & Ride Details
    GoRoute(path: '/home', builder: (_, __) => const PassengerHomeScreen()),
    GoRoute(path: '/search-locations', builder: (_, __) => const SearchLocationsScreen()),
    GoRoute(path: '/pickup-selection', builder: (_, __) => const PickupSelectionScreen()),
    GoRoute(path: '/destination-selection', builder: (_, __) => const DestinationSelectionScreen()),
    GoRoute(path: '/date-time', builder: (_, __) => const DateTimeSelectionScreen()),
    GoRoute(path: '/passenger-count', builder: (_, __) => const PassengerCountScreen()),
    GoRoute(path: '/search-results', builder: (_, __) => const SearchResultsListScreen()),
    GoRoute(path: '/search-filters', builder: (_, __) => const SearchFiltersScreen()),
    GoRoute(path: '/sort-options', builder: (_, __) => const SortOptionsScreen()),
    GoRoute(path: '/map-search', builder: (_, __) => const MapBasedSearchScreen()),
    GoRoute(path: '/ride/:rideId', builder: (_, s) => RideDetailsScreen(rideId: s.pathParameters['rideId'] ?? 'ride_101')),
    GoRoute(path: '/driver-profile/:rideId', builder: (_, s) => DriverPublicProfileScreen(rideId: s.pathParameters['rideId'] ?? 'ride_101')),
    GoRoute(path: '/vehicle-details/:rideId', builder: (_, s) => VehicleDetailsScreen(rideId: s.pathParameters['rideId'] ?? 'ride_101')),
    GoRoute(path: '/seat-selection/:rideId', builder: (_, s) => SeatSelectionScreen(rideId: s.pathParameters['rideId'] ?? 'ride_101')),

    // 25–35: Booking & Payments
    GoRoute(
      path: '/booking-request/:rideId/:seats',
      builder: (_, s) => BookingRequestFormScreen(
        rideId: s.pathParameters['rideId'] ?? 'ride_101',
        seatIds: (s.pathParameters['seats'] ?? 'P1').split(',').where((e) => e.isNotEmpty).toList(),
      ),
    ),
    GoRoute(path: '/booking-pending', builder: (_, __) => const BookingStatusPendingScreen()),
    GoRoute(path: '/booking-confirmed', builder: (_, __) => const BookingConfirmedScreen()),
    GoRoute(path: '/payment-method', builder: (_, __) => const PaymentMethodSelectionScreen()),
    GoRoute(path: '/payment-checkout', builder: (_, __) => const PaymentCheckoutScreen()),
    GoRoute(path: '/payment-processing', builder: (_, __) => const PaymentProcessingScreen()),
    GoRoute(path: '/payment-success', builder: (_, __) => const PaymentSuccessScreen()),
    GoRoute(path: '/payment-failure', builder: (_, __) => const PaymentFailureScreen()),
    GoRoute(path: '/transactions', builder: (_, __) => const TransactionHistoryScreen()),
    GoRoute(path: '/refund/:txnId', builder: (_, s) => RefundDetailsScreen(txnId: s.pathParameters['txnId'] ?? 'RFD-774109')),
    GoRoute(path: '/booking-cancellation', builder: (_, __) => const BookingCancellationScreen()),
    GoRoute(path: '/passenger-trips', builder: (_, __) => const PassengerTripHistoryScreen()),

    // Dedicated Driver Role Portal & Boarding OTP Manifest
    GoRoute(path: '/driver-portal', builder: (_, __) => const DriverPortalScreen()),
    GoRoute(path: '/driver-portal/trip/:rideId', builder: (_, s) => DriverTripManifestScreen(rideId: s.pathParameters['rideId'] ?? 'ride_101')),

    // Admin Operations & Compliance Console
    GoRoute(path: '/admin', builder: (_, __) => const AdminDashboardScreen()),

    // 36–49: Driver Dashboard & Ride Management
    GoRoute(path: '/driver-dashboard', builder: (_, __) => const DriverDashboardScreen()),
    GoRoute(path: '/publish/step1', builder: (_, __) => const PublishRideStep1Screen()),
    GoRoute(path: '/publish/step2', builder: (_, __) => const PublishRideStep2Screen()),
    GoRoute(path: '/publish/step3', builder: (_, __) => const PublishRideStep3Screen()),
    GoRoute(path: '/publish/step4', builder: (_, __) => const PublishRideStep4Screen()),
    GoRoute(path: '/publish/step5', builder: (_, __) => const PublishRideStep5Screen()),
    GoRoute(path: '/publish/preview', builder: (_, __) => const RidePreviewScreen()),
    GoRoute(path: '/publish/success', builder: (_, __) => const RidePublishedSuccessScreen()),
    GoRoute(path: '/driver/requests', builder: (_, __) => const BookingRequestsScreen()),
    GoRoute(path: '/driver/passengers', builder: (_, __) => const PassengerListScreen()),
    GoRoute(path: '/driver/edit-ride/:rideId', builder: (_, s) => EditRideDetailsScreen(rideId: s.pathParameters['rideId'] ?? 'ride_105')),
    GoRoute(path: '/driver/cancel-ride/:rideId', builder: (_, s) => CancelRideFormScreen(rideId: s.pathParameters['rideId'] ?? 'ride_105')),
    GoRoute(path: '/driver/active-trip/:rideId', builder: (_, s) => ActiveTripMapScreen(rideId: s.pathParameters['rideId'] ?? 'ride_105')),
    GoRoute(path: '/trip-completed', builder: (_, __) => const TripCompletedScreen()),

    // 50–53: Communication
    GoRoute(path: '/chat', builder: (_, __) => const ChatListScreen()),
    GoRoute(path: '/chat/:threadId', builder: (_, s) => ChatConversationScreen(threadId: s.pathParameters['threadId'] ?? 'th_1')),
    GoRoute(path: '/notifications', builder: (_, __) => const PushNotificationsScreen()),
    GoRoute(path: '/ride-alerts', builder: (_, __) => const RideAlertsSetupScreen()),

    // 54–64: Profile, Safety, Reviews & Settings
    GoRoute(path: '/profile', builder: (_, __) => const UserProfileScreen()),
    GoRoute(path: '/edit-profile', builder: (_, __) => const EditProfileScreen()),
    GoRoute(path: '/verification-centre', builder: (_, __) => const VerificationCentreScreen()),
    GoRoute(path: '/vehicles', builder: (_, __) => const VehicleManagementScreen()),
    GoRoute(path: '/ratings', builder: (_, __) => const RatingsReviewsListScreen()),
    GoRoute(path: '/write-review', builder: (_, __) => const WriteReviewScreen()),
    GoRoute(path: '/safety', builder: (_, __) => const SafetyCentreScreen()),
    GoRoute(path: '/emergency', builder: (_, __) => const EmergencyAssistanceScreen()),
    GoRoute(path: '/report', builder: (_, __) => const ReportUserRideScreen()),
    GoRoute(path: '/help', builder: (_, __) => const HelpCentreFaqScreen()),
    GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
];
