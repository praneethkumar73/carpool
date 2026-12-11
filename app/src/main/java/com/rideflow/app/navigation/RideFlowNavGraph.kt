package com.rideflow.app.navigation

import androidx.compose.runtime.Composable
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.rideflow.core.designsystem.components.BottomNavTab
import com.rideflow.feature.auth.*
import com.rideflow.feature.booking.*
import com.rideflow.feature.communication.*
import com.rideflow.feature.driver.*
import com.rideflow.feature.profile.*
import com.rideflow.feature.search.*

@Composable
fun RideFlowNavGraph(
    navController: NavHostController = rememberNavController()
) {
    // Shared Hilt ViewModels across feature flows so multi-step journeys preserve state
    val authVm: AuthViewModel = hiltViewModel()
    val searchVm: SearchViewModel = hiltViewModel()
    val bookingVm: BookingViewModel = hiltViewModel()
    val driverVm: DriverViewModel = hiltViewModel()
    val commVm: CommunicationViewModel = hiltViewModel()
    val profileVm: ProfileViewModel = hiltViewModel()

    fun navigateBottomTab(tab: BottomNavTab) {
        val target = when (tab) {
            BottomNavTab.HOME -> RideFlowRoutes.PASSENGER_HOME
            BottomNavTab.SEARCH -> RideFlowRoutes.SEARCH_RESULTS
            BottomNavTab.PUBLISH -> RideFlowRoutes.PUBLISH_STEP_1
            BottomNavTab.CHAT -> RideFlowRoutes.CHAT_LIST
            BottomNavTab.PROFILE -> RideFlowRoutes.USER_PROFILE
        }
        navController.navigate(target) {
            launchSingleTop = true
        }
    }

    NavHost(
        navController = navController,
        startDestination = RideFlowRoutes.SPLASH
    ) {
        // --- 01–10: AUTHENTICATION & VERIFICATION ---
        composable(RideFlowRoutes.SPLASH) {
            SplashScreen(
                viewModel = authVm,
                onNavigateToOnboarding = {
                    navController.navigate(RideFlowRoutes.ONBOARDING) {
                        popUpTo(RideFlowRoutes.SPLASH) { inclusive = true }
                    }
                },
                onNavigateToLogin = {
                    navController.navigate(RideFlowRoutes.LOGIN) {
                        popUpTo(RideFlowRoutes.SPLASH) { inclusive = true }
                    }
                },
                onNavigateToHome = {
                    navController.navigate(RideFlowRoutes.PASSENGER_HOME) {
                        popUpTo(RideFlowRoutes.SPLASH) { inclusive = true }
                    }
                }
            )
        }

        composable(RideFlowRoutes.ONBOARDING) {
            OnboardingScreen(
                viewModel = authVm,
                onFinish = {
                    navController.navigate(RideFlowRoutes.LOGIN) {
                        popUpTo(RideFlowRoutes.ONBOARDING) { inclusive = true }
                    }
                }
            )
        }

        composable(RideFlowRoutes.LOGIN) {
            LoginScreen(
                viewModel = authVm,
                onLoginSuccess = {
                    navController.navigate(RideFlowRoutes.PASSENGER_HOME) {
                        popUpTo(RideFlowRoutes.LOGIN) { inclusive = true }
                    }
                },
                onNavigateToRegister = { navController.navigate(RideFlowRoutes.REGISTER) },
                onNavigateToForgotPassword = { navController.navigate(RideFlowRoutes.FORGOT_PASSWORD) },
                onNavigateToOtp = { navController.navigate(RideFlowRoutes.OTP_VERIFICATION) }
            )
        }

        composable(RideFlowRoutes.REGISTER) {
            RegisterScreen(
                viewModel = authVm,
                onBack = { navController.popBackStack() },
                onRegistered = { navController.navigate(RideFlowRoutes.OTP_VERIFICATION) }
            )
        }

        composable(RideFlowRoutes.FORGOT_PASSWORD) {
            ForgotPasswordScreen(
                viewModel = authVm,
                onBack = { navController.popBackStack() }
            )
        }

        composable(RideFlowRoutes.OTP_VERIFICATION) {
            OtpVerificationScreen(
                viewModel = authVm,
                onBack = { navController.popBackStack() },
                onVerified = { navController.navigate(RideFlowRoutes.PHONE_EMAIL_VERIFICATION) }
            )
        }

        composable(RideFlowRoutes.ID_VERIFICATION) {
            IdVerificationScreen(
                viewModel = authVm,
                onBack = { navController.popBackStack() },
                onCaptured = { navController.popBackStack() }
            )
        }

        composable(RideFlowRoutes.PHONE_EMAIL_VERIFICATION) {
            PhoneEmailVerificationScreen(
                viewModel = authVm,
                onBack = { navController.popBackStack() },
                onContinue = {
                    navController.navigate(RideFlowRoutes.PASSENGER_HOME) {
                        popUpTo(RideFlowRoutes.LOGIN) { inclusive = true }
                    }
                }
            )
        }

        // --- 11–24: PASSENGER SEARCH & RIDE DETAILS ---
        composable(RideFlowRoutes.PASSENGER_HOME) {
            PassengerHomeScreen(
                viewModel = searchVm,
                onOpenSearchLocations = { navController.navigate(RideFlowRoutes.SEARCH_LOCATIONS) },
                onOpenResults = { navController.navigate(RideFlowRoutes.SEARCH_RESULTS) },
                onOpenRideDetails = { id -> navController.navigate(RideFlowRoutes.rideDetails(id)) },
                onOpenNotifications = { navController.navigate(RideFlowRoutes.NOTIFICATIONS) },
                onSwitchToDriver = { navController.navigate(RideFlowRoutes.DRIVER_DASHBOARD) },
                onNavigateTab = ::navigateBottomTab
            )
        }

        composable(RideFlowRoutes.SEARCH_LOCATIONS) {
            SearchLocationsScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onOpenPickupMap = { navController.navigate(RideFlowRoutes.PICKUP_SELECTION) },
                onOpenDestinationMap = { navController.navigate(RideFlowRoutes.DESTINATION_SELECTION) },
                onProceedToDate = { navController.navigate(RideFlowRoutes.DATE_TIME_SELECTION) }
            )
        }

        composable(RideFlowRoutes.PICKUP_SELECTION) {
            PickupSelectionScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.DESTINATION_SELECTION) }
            )
        }

        composable(RideFlowRoutes.DESTINATION_SELECTION) {
            DestinationSelectionScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.DATE_TIME_SELECTION) }
            )
        }

        composable(RideFlowRoutes.DATE_TIME_SELECTION) {
            DateTimeSelectionScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.PASSENGER_COUNT) }
            )
        }

        composable(RideFlowRoutes.PASSENGER_COUNT) {
            PassengerCountScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onSearch = { navController.navigate(RideFlowRoutes.SEARCH_RESULTS) }
            )
        }

        composable(RideFlowRoutes.SEARCH_RESULTS) {
            SearchResultsListScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onOpenFilters = { navController.navigate(RideFlowRoutes.SEARCH_FILTERS) },
                onOpenSort = { navController.navigate(RideFlowRoutes.SORT_OPTIONS) },
                onOpenMapSearch = { navController.navigate(RideFlowRoutes.MAP_BASED_SEARCH) },
                onOpenRideDetails = { id -> navController.navigate(RideFlowRoutes.rideDetails(id)) }
            )
        }

        composable(RideFlowRoutes.SEARCH_FILTERS) {
            SearchFiltersScreen(viewModel = searchVm, onClose = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.SORT_OPTIONS) {
            SortOptionsScreen(viewModel = searchVm, onClose = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.MAP_BASED_SEARCH) {
            MapBasedSearchScreen(
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onOpenRideDetails = { id -> navController.navigate(RideFlowRoutes.rideDetails(id)) }
            )
        }

        composable(RideFlowRoutes.RIDE_DETAILS) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_101"
            RideDetailsScreen(
                rideId = rideId,
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onOpenDriverProfile = { id -> navController.navigate(RideFlowRoutes.driverProfile(id)) },
                onOpenVehicleDetails = { id -> navController.navigate(RideFlowRoutes.vehicleDetails(id)) },
                onOpenSeatSelection = { id -> navController.navigate(RideFlowRoutes.seatSelection(id)) },
                onOpenChat = { tid -> navController.navigate(RideFlowRoutes.chatConversation(tid)) }
            )
        }

        composable(RideFlowRoutes.DRIVER_PUBLIC_PROFILE) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_101"
            DriverPublicProfileScreen(
                rideId = rideId,
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onOpenFullReviews = { navController.navigate(RideFlowRoutes.RATINGS_REVIEWS) },
                onMessageDriver = { tid -> navController.navigate(RideFlowRoutes.chatConversation(tid)) }
            )
        }

        composable(RideFlowRoutes.VEHICLE_DETAILS) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_101"
            VehicleDetailsScreen(
                rideId = rideId,
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onContinueToSeats = { navController.navigate(RideFlowRoutes.seatSelection(rideId)) }
            )
        }

        composable(RideFlowRoutes.SEAT_SELECTION) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_101"
            SeatSelectionScreen(
                rideId = rideId,
                viewModel = searchVm,
                onBack = { navController.popBackStack() },
                onProceedToBooking = { id, seats ->
                    navController.navigate(RideFlowRoutes.bookingRequest(id, seats))
                }
            )
        }

        // --- 25–35: BOOKING & PAYMENTS ---
        composable(RideFlowRoutes.BOOKING_REQUEST) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_101"
            val seatsArg = entry.arguments?.getString("seats").orEmpty()
            val seatList = seatsArg.split(",").filter { it.isNotBlank() }
            BookingRequestFormScreen(
                rideId = rideId,
                seatIds = seatList,
                viewModel = bookingVm,
                onBack = { navController.popBackStack() },
                onGoToPending = { navController.navigate(RideFlowRoutes.BOOKING_PENDING) },
                onGoToConfirmed = { navController.navigate(RideFlowRoutes.BOOKING_CONFIRMED) }
            )
        }

        composable(RideFlowRoutes.BOOKING_PENDING) {
            BookingStatusPendingScreen(
                viewModel = bookingVm,
                onApproved = { navController.navigate(RideFlowRoutes.BOOKING_CONFIRMED) },
                onCancelBooking = { navController.navigate(RideFlowRoutes.BOOKING_CANCELLATION) }
            )
        }

        composable(RideFlowRoutes.BOOKING_CONFIRMED) {
            BookingConfirmedScreen(
                viewModel = bookingVm,
                onProceedToPayment = { navController.navigate(RideFlowRoutes.PAYMENT_METHOD) },
                onCancelBooking = { navController.navigate(RideFlowRoutes.BOOKING_CANCELLATION) },
                onDoneHome = {
                    navController.navigate(RideFlowRoutes.PASSENGER_HOME) {
                        popUpTo(RideFlowRoutes.PASSENGER_HOME) { inclusive = true }
                    }
                }
            )
        }

        composable(RideFlowRoutes.PAYMENT_METHOD) {
            PaymentMethodSelectionScreen(
                viewModel = bookingVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.PAYMENT_CHECKOUT) }
            )
        }

        composable(RideFlowRoutes.PAYMENT_CHECKOUT) {
            PaymentCheckoutScreen(
                viewModel = bookingVm,
                onBack = { navController.popBackStack() },
                onChangeMethod = { navController.popBackStack() },
                onStartProcessing = { navController.navigate(RideFlowRoutes.PAYMENT_PROCESSING) }
            )
        }

        composable(RideFlowRoutes.PAYMENT_PROCESSING) {
            PaymentProcessingScreen(
                viewModel = bookingVm,
                onPaymentSuccess = {
                    navController.navigate(RideFlowRoutes.PAYMENT_SUCCESS) {
                        popUpTo(RideFlowRoutes.PAYMENT_PROCESSING) { inclusive = true }
                    }
                },
                onPaymentFailure = {
                    navController.navigate(RideFlowRoutes.PAYMENT_FAILURE) {
                        popUpTo(RideFlowRoutes.PAYMENT_PROCESSING) { inclusive = true }
                    }
                }
            )
        }

        composable(RideFlowRoutes.PAYMENT_SUCCESS) {
            PaymentSuccessScreen(
                viewModel = bookingVm,
                onViewHistory = { navController.navigate(RideFlowRoutes.TRANSACTION_HISTORY) },
                onBackHome = {
                    navController.navigate(RideFlowRoutes.PASSENGER_HOME) {
                        popUpTo(RideFlowRoutes.PASSENGER_HOME) { inclusive = true }
                    }
                }
            )
        }

        composable(RideFlowRoutes.PAYMENT_FAILURE) {
            PaymentFailureScreen(
                viewModel = bookingVm,
                onRetry = { navController.popBackStack() },
                onSupport = { navController.navigate(RideFlowRoutes.HELP_CENTRE) }
            )
        }

        composable(RideFlowRoutes.TRANSACTION_HISTORY) {
            TransactionHistoryScreen(
                viewModel = bookingVm,
                onBack = { navController.popBackStack() },
                onOpenRefundDetail = { txnId -> navController.navigate(RideFlowRoutes.refundDetails(txnId)) }
            )
        }

        composable(RideFlowRoutes.REFUND_DETAILS) { entry ->
            val txnId = entry.arguments?.getString("txnId") ?: "RFD-774109"
            RefundDetailsScreen(
                transactionId = txnId,
                viewModel = bookingVm,
                onBack = { navController.popBackStack() }
            )
        }

        composable(RideFlowRoutes.BOOKING_CANCELLATION) {
            BookingCancellationScreen(
                viewModel = bookingVm,
                onBack = { navController.popBackStack() },
                onConfirmedCancellation = { refundTxnId ->
                    navController.navigate(RideFlowRoutes.refundDetails(refundTxnId))
                }
            )
        }

        // --- 36–49: DRIVER DASHBOARD & RIDE MANAGEMENT ---
        composable(RideFlowRoutes.DRIVER_DASHBOARD) {
            DriverDashboardScreen(
                viewModel = driverVm,
                onSwitchToPassenger = { navController.navigate(RideFlowRoutes.PASSENGER_HOME) },
                onOpenNotifications = { navController.navigate(RideFlowRoutes.NOTIFICATIONS) },
                onOpenBookingRequests = { navController.navigate(RideFlowRoutes.BOOKING_REQUESTS_MGMT) },
                onOpenPassengerList = { navController.navigate(RideFlowRoutes.PASSENGER_LIST) },
                onOpenEditRide = { id -> navController.navigate(RideFlowRoutes.editRide(id)) },
                onOpenCancelRide = { id -> navController.navigate(RideFlowRoutes.cancelRide(id)) },
                onOpenActiveTrip = { id -> navController.navigate(RideFlowRoutes.activeTrip(id)) },
                onNavigateTab = ::navigateBottomTab
            )
        }

        composable(RideFlowRoutes.PUBLISH_STEP_1) {
            PublishRideStep1Screen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.PUBLISH_STEP_2) }
            )
        }

        composable(RideFlowRoutes.PUBLISH_STEP_2) {
            PublishRideStep2Screen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.PUBLISH_STEP_3) }
            )
        }

        composable(RideFlowRoutes.PUBLISH_STEP_3) {
            PublishRideStep3Screen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.PUBLISH_STEP_4) }
            )
        }

        composable(RideFlowRoutes.PUBLISH_STEP_4) {
            PublishRideStep4Screen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.PUBLISH_STEP_5) }
            )
        }

        composable(RideFlowRoutes.PUBLISH_STEP_5) {
            PublishRideStep5Screen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onNext = { navController.navigate(RideFlowRoutes.RIDE_PREVIEW) }
            )
        }

        composable(RideFlowRoutes.RIDE_PREVIEW) {
            RidePreviewScreen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onPublished = { navController.navigate(RideFlowRoutes.RIDE_PUBLISHED_SUCCESS) }
            )
        }

        composable(RideFlowRoutes.RIDE_PUBLISHED_SUCCESS) {
            RidePublishedSuccessScreen(
                onGoToDashboard = {
                    navController.navigate(RideFlowRoutes.DRIVER_DASHBOARD) {
                        popUpTo(RideFlowRoutes.PASSENGER_HOME) { inclusive = false }
                    }
                }
            )
        }

        composable(RideFlowRoutes.BOOKING_REQUESTS_MGMT) {
            BookingRequestsScreen(viewModel = driverVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.PASSENGER_LIST) {
            PassengerListScreen(
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onOpenChat = { tid -> navController.navigate(RideFlowRoutes.chatConversation(tid)) }
            )
        }

        composable(RideFlowRoutes.EDIT_RIDE_DETAILS) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_105"
            EditRideDetailsScreen(rideId = rideId, viewModel = driverVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.CANCEL_RIDE_FORM) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_105"
            CancelRideFormScreen(
                rideId = rideId,
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onCancelled = { navController.popBackStack() }
            )
        }

        composable(RideFlowRoutes.ACTIVE_TRIP_MAP) { entry ->
            val rideId = entry.arguments?.getString("rideId") ?: "ride_105"
            ActiveTripMapScreen(
                rideId = rideId,
                viewModel = driverVm,
                onBack = { navController.popBackStack() },
                onCompleteTrip = { navController.navigate(RideFlowRoutes.TRIP_COMPLETED) },
                onOpenEmergency = { navController.navigate(RideFlowRoutes.EMERGENCY_ASSISTANCE) }
            )
        }

        composable(RideFlowRoutes.TRIP_COMPLETED) {
            TripCompletedScreen(
                onLeaveReview = { navController.navigate(RideFlowRoutes.WRITE_REVIEW) },
                onDone = {
                    navController.navigate(RideFlowRoutes.DRIVER_DASHBOARD) {
                        popUpTo(RideFlowRoutes.DRIVER_DASHBOARD) { inclusive = true }
                    }
                }
            )
        }

        // --- 50–53: COMMUNICATION ---
        composable(RideFlowRoutes.CHAT_LIST) {
            ChatListScreen(
                viewModel = commVm,
                onOpenThread = { tid -> navController.navigate(RideFlowRoutes.chatConversation(tid)) },
                onNavigateTab = ::navigateBottomTab
            )
        }

        composable(RideFlowRoutes.CHAT_CONVERSATION) { entry ->
            val threadId = entry.arguments?.getString("threadId") ?: "th_1"
            ChatConversationScreen(
                threadId = threadId,
                viewModel = commVm,
                onBack = { navController.popBackStack() }
            )
        }

        composable(RideFlowRoutes.NOTIFICATIONS) {
            PushNotificationsScreen(viewModel = commVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.RIDE_ALERTS) {
            RideAlertsSetupScreen(viewModel = commVm, onBack = { navController.popBackStack() })
        }

        // --- 54–64: PROFILE, SAFETY, REVIEWS & SETTINGS ---
        composable(RideFlowRoutes.USER_PROFILE) {
            UserProfileScreen(
                viewModel = profileVm,
                onOpenEditProfile = { navController.navigate(RideFlowRoutes.EDIT_PROFILE) },
                onOpenVerificationCentre = { navController.navigate(RideFlowRoutes.VERIFICATION_CENTRE) },
                onOpenVehicleManagement = { navController.navigate(RideFlowRoutes.VEHICLE_MANAGEMENT) },
                onOpenTransactions = { navController.navigate(RideFlowRoutes.TRANSACTION_HISTORY) },
                onOpenReviews = { navController.navigate(RideFlowRoutes.RATINGS_REVIEWS) },
                onOpenRideAlerts = { navController.navigate(RideFlowRoutes.RIDE_ALERTS) },
                onOpenSafetyCentre = { navController.navigate(RideFlowRoutes.SAFETY_CENTRE) },
                onOpenHelpCentre = { navController.navigate(RideFlowRoutes.HELP_CENTRE) },
                onOpenSettings = { navController.navigate(RideFlowRoutes.SETTINGS) },
                onOpenDriverDashboard = { navController.navigate(RideFlowRoutes.DRIVER_DASHBOARD) },
                onNavigateTab = ::navigateBottomTab
            )
        }

        composable(RideFlowRoutes.EDIT_PROFILE) {
            EditProfileScreen(viewModel = profileVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.VERIFICATION_CENTRE) {
            VerificationCentreScreen(
                viewModel = profileVm,
                onBack = { navController.popBackStack() },
                onOpenIdVerification = { navController.navigate(RideFlowRoutes.ID_VERIFICATION) },
                onOpenPhoneEmailVerification = { navController.navigate(RideFlowRoutes.PHONE_EMAIL_VERIFICATION) }
            )
        }

        composable(RideFlowRoutes.VEHICLE_MANAGEMENT) {
            VehicleManagementScreen(viewModel = profileVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.RATINGS_REVIEWS) {
            RatingsReviewsListScreen(
                viewModel = profileVm,
                onBack = { navController.popBackStack() },
                onWriteReview = { navController.navigate(RideFlowRoutes.WRITE_REVIEW) }
            )
        }

        composable(RideFlowRoutes.WRITE_REVIEW) {
            WriteReviewScreen(viewModel = profileVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.SAFETY_CENTRE) {
            SafetyCentreScreen(
                viewModel = profileVm,
                onBack = { navController.popBackStack() },
                onOpenEmergencyAssistance = { navController.navigate(RideFlowRoutes.EMERGENCY_ASSISTANCE) },
                onOpenReportUser = { navController.navigate(RideFlowRoutes.REPORT_USER_RIDE) }
            )
        }

        composable(RideFlowRoutes.EMERGENCY_ASSISTANCE) {
            EmergencyAssistanceScreen(viewModel = profileVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.REPORT_USER_RIDE) {
            ReportUserRideScreen(viewModel = profileVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.HELP_CENTRE) {
            HelpCentreFaqScreen(viewModel = profileVm, onBack = { navController.popBackStack() })
        }

        composable(RideFlowRoutes.SETTINGS) {
            SettingsScreen(
                viewModel = profileVm,
                onBack = { navController.popBackStack() },
                onLoggedOut = {
                    navController.navigate(RideFlowRoutes.LOGIN) {
                        popUpTo(0) { inclusive = true }
                    }
                }
            )
        }
    }
}
