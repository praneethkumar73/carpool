import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carpool/core/theme/rideflow_theme.dart';
import 'package:carpool/core/theme/rideflow_widgets.dart';
import 'package:carpool/features/admin/admin_screens.dart';
import 'package:carpool/features/auth/auth_screens.dart';
import 'package:carpool/features/booking/booking_screens.dart';
import 'package:carpool/features/communication/communication_screens.dart';
import 'package:carpool/features/driver/driver_management_screens.dart';
import 'package:carpool/features/driver/driver_role_screens.dart';
import 'package:carpool/features/driver/publish_ride_screens.dart';
import 'package:carpool/features/profile/profile_screens_part1.dart';
import 'package:carpool/features/profile/profile_screens_part2.dart';
import 'package:carpool/features/search/search_screens_part1.dart';
import 'package:carpool/features/search/search_screens_part2.dart';

Future<void> _pumpScreenAtSize(WidgetTester tester, Widget screen, String label, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final errors = <FlutterErrorDetails>[];
  final origOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details);
  };

  try {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: RideFlowTheme.light,
          home: screen,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  } finally {
    FlutterError.onError = origOnError;
  }

  final fatalErrors = errors
      .where((e) {
        final msg = e.exceptionAsString().toLowerCase();
        return msg.contains('overflowed') ||
            msg.contains('stateerror') ||
            msg.contains('rangeerror') ||
            msg.contains('null check operator');
      })
      .map((e) => e.exceptionAsString())
      .toList();

  expect(fatalErrors, isEmpty, reason: 'Error/Overflow detected on $label: $fatalErrors');
}

void main() {
  final screens = <(String, Widget)>[
    ('OnboardingScreen', const OnboardingScreen()),
    ('LoginScreen', const LoginScreen()),
    ('RegisterScreen', const RegisterScreen()),
    ('ForgotPasswordScreen', const ForgotPasswordScreen()),
    ('OtpVerificationScreen', const OtpVerificationScreen()),
    ('PhoneEmailVerificationScreen', const PhoneEmailVerificationScreen()),
    ('PassengerHomeScreen', const PassengerHomeScreen()),
    ('SearchLocationsScreen', const SearchLocationsScreen()),
    ('DateTimeSelectionScreen', const DateTimeSelectionScreen()),
    ('PassengerCountScreen', const PassengerCountScreen()),
    ('SearchResultsListScreen', const SearchResultsListScreen()),
    ('SearchFiltersScreen', const SearchFiltersScreen()),
    ('SortOptionsScreen', const SortOptionsScreen()),
    ('RideDetailsScreen', const RideDetailsScreen(rideId: 'ride_101')),
    ('DriverPublicProfileScreen', const DriverPublicProfileScreen(rideId: 'ride_101')),
    ('VehicleDetailsScreen', const VehicleDetailsScreen(rideId: 'ride_101')),
    ('SeatSelectionScreen', const SeatSelectionScreen(rideId: 'ride_101')),
    ('BookingRequestFormScreen', const BookingRequestFormScreen(rideId: 'ride_101', seatIds: ['P1'])),
    ('BookingStatusPendingScreen', const BookingStatusPendingScreen()),
    ('BookingConfirmedScreen', const BookingConfirmedScreen()),
    ('PaymentMethodSelectionScreen', const PaymentMethodSelectionScreen()),
    ('PaymentCheckoutScreen', const PaymentCheckoutScreen()),
    ('PaymentSuccessScreen', const PaymentSuccessScreen()),
    ('PaymentFailureScreen', const PaymentFailureScreen()),
    ('TransactionHistoryScreen', const TransactionHistoryScreen()),
    ('RefundDetailsScreen', const RefundDetailsScreen(txnId: 'RFD-774109')),
    ('BookingCancellationScreen', const BookingCancellationScreen()),
    ('PassengerTripHistoryScreen', const PassengerTripHistoryScreen()),
    ('DriverPortalScreen', const DriverPortalScreen()),
    ('DriverDashboardScreen (Publisher Hub)', const DriverDashboardScreen()),
    ('PublishRideStep1Screen', const PublishRideStep1Screen()),
    ('PublishRideStep2Screen', const PublishRideStep2Screen()),
    ('PublishRideStep3Screen', const PublishRideStep3Screen()),
    ('PublishRideStep4Screen', const PublishRideStep4Screen()),
    ('PublishRideStep5Screen', const PublishRideStep5Screen()),
    ('RidePreviewScreen', const RidePreviewScreen()),
    ('RidePublishedSuccessScreen', const RidePublishedSuccessScreen()),
    ('BookingRequestsScreen', const BookingRequestsScreen()),
    ('PassengerListScreen', const PassengerListScreen()),
    ('EditRideDetailsScreen', const EditRideDetailsScreen(rideId: 'ride_101')),
    ('CancelRideFormScreen', const CancelRideFormScreen(rideId: 'ride_101')),
    ('TripCompletedScreen', const TripCompletedScreen()),
    ('AdminDashboardScreen', const AdminDashboardScreen()),
    ('ChatListScreen', const ChatListScreen()),
    ('ChatConversationScreen', const ChatConversationScreen(threadId: 'th_1')),
    ('PushNotificationsScreen', const PushNotificationsScreen()),
    ('RideAlertsSetupScreen', const RideAlertsSetupScreen()),
    ('UserProfileScreen', const UserProfileScreen()),
    ('EditProfileScreen', const EditProfileScreen()),
    ('VerificationCentreScreen', const VerificationCentreScreen()),
    ('VehicleManagementScreen', const VehicleManagementScreen()),
    ('RatingsReviewsListScreen', const RatingsReviewsListScreen()),
    ('WriteReviewScreen', const WriteReviewScreen()),
    ('SafetyCentreScreen', const SafetyCentreScreen()),
    ('EmergencyAssistanceScreen', const EmergencyAssistanceScreen()),
    ('ReportUserRideScreen', const ReportUserRideScreen()),
    ('HelpCentreFaqScreen', const HelpCentreFaqScreen()),
    ('SettingsScreen', const SettingsScreen()),
  ];

  for (final entry in screens) {
    testWidgets('No RenderFlex overflow at 360x640 on ${entry.$1}', (tester) async {
      await _pumpScreenAtSize(tester, entry.$2, '${entry.$1} (360x640)', const Size(360, 640));
    });
    testWidgets('No RenderFlex overflow at 640x360 landscape on ${entry.$1}', (tester) async {
      await _pumpScreenAtSize(tester, entry.$2, '${entry.$1} (640x360)', const Size(640, 360));
    });
  }

  testWidgets('No RenderFlex overflow when opening RoleSwitcher bottom sheet at 360x640', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final errors = <FlutterErrorDetails>[];
    final origOnError = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d);

    try {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: RideFlowTheme.light,
            home: const DriverPortalScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(RoleSwitcherPill));
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = origOnError;
    }

    final overflowErrors = errors
        .where((e) => e.exceptionAsString().toLowerCase().contains('overflowed'))
        .map((e) => e.exceptionAsString())
        .toList();
    expect(overflowErrors, isEmpty, reason: 'Overflow in RoleSwitcher sheet: $overflowErrors');
  });
}
