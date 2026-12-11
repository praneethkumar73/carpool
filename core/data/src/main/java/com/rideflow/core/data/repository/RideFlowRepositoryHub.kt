package com.rideflow.core.data.repository

import com.rideflow.core.data.local.SessionPreferencesDataStore
import com.rideflow.core.data.remote.firebase.FirebaseBackendAdapter
import com.rideflow.core.domain.repository.*
import com.rideflow.core.domain.service.LocationPlacesService
import com.rideflow.core.domain.service.PaymentGateway
import com.rideflow.core.domain.usecase.CalculateFareUseCase
import com.rideflow.core.domain.usecase.CalculateRefundUseCase
import com.rideflow.core.domain.usecase.FilterAndSortRidesUseCase
import com.rideflow.core.model.*
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.launch
import java.util.UUID
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class RideFlowRepositoryHub @Inject constructor(
    private val sessionStore: SessionPreferencesDataStore,
    private val firebase: FirebaseBackendAdapter,
    private val paymentGateway: PaymentGateway,
    private val locationService: LocationPlacesService
) : AuthRepository,
    RideRepository,
    BookingRepository,
    CommunicationRepository,
    VehicleRepository,
    ReviewRepository,
    SafetyRepository {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private val defaultUser = UserProfile(
        id = "user_current",
        firstName = "Daniel",
        lastName = "Carter",
        email = "daniel.carter@rideflow.app",
        phone = "+1 (415) 890-4421",
        city = "San Francisco, CA",
        bio = "Regular weekend commuter between SF and LA. Clean car, great playlists, punctual departures.",
        memberSince = "2023",
        rating = 4.9,
        reviewCount = 48,
        ridesTaken = 34,
        ridesPublished = 18,
        verification = VerificationState(
            phoneVerified = true,
            emailVerified = true,
            governmentIdStatus = VerificationStatus.VERIFIED,
            driverLicenseStatus = VerificationStatus.VERIFIED,
            selfieStatus = VerificationStatus.VERIFIED
        )
    )

    private val driverElena = UserProfile(
        id = "drv_elena",
        firstName = "Elena",
        lastName = "Rostova",
        email = "elena.r@rideflow.app",
        phone = "+1 (415) 555-0194",
        city = "San Francisco, CA",
        bio = "Safe, smooth highway driver. Coffee stops welcome along I-5 and Highway 101.",
        memberSince = "2022",
        rating = 4.95,
        reviewCount = 86,
        ridesTaken = 12,
        ridesPublished = 142
    )

    private val driverMarcus = UserProfile(
        id = "drv_marcus",
        firstName = "Marcus",
        lastName = "Vance",
        email = "marcus.v@rideflow.app",
        phone = "+1 (310) 555-0148",
        city = "Los Angeles, CA",
        bio = "Tech consultant driving weekly to San Jose and SF. Quiet cabin with Wi-Fi hotspot.",
        memberSince = "2023",
        rating = 4.88,
        reviewCount = 54,
        ridesTaken = 19,
        ridesPublished = 79
    )

    private val driverPriya = UserProfile(
        id = "drv_priya",
        firstName = "Priya",
        lastName = "Nair",
        email = "priya.n@rideflow.app",
        phone = "+1 (650) 555-0182",
        city = "Palo Alto, CA",
        bio = "Eco-friendly EV driver. Spacious trunk for suitcases and backpacks.",
        memberSince = "2024",
        rating = 4.92,
        reviewCount = 39,
        ridesTaken = 8,
        ridesPublished = 61
    )

    private val driverLucas = UserProfile(
        id = "drv_lucas",
        firstName = "Lucas",
        lastName = "Meyer",
        email = "lucas.m@rideflow.app",
        phone = "+1 (619) 555-0166",
        city = "San Diego, CA",
        bio = "Coastal trips along Southern California. Surfboard rack available on request.",
        memberSince = "2023",
        rating = 4.82,
        reviewCount = 27,
        ridesTaken = 15,
        ridesPublished = 44
    )

    private val sf = LocationPoint("Bandra Kurla Complex", "BKC Main Rd, Bandra East, Mumbai, MH", "Mumbai", 19.0653, 72.8687)
    private val sj = LocationPoint("Lonavala Exit", "Mumbai–Pune Expy, Lonavala, MH", "Lonavala", 18.7557, 73.4091)
    private val la = LocationPoint("Shivajinagar Hub", "JM Road, Shivajinagar, Pune, MH", "Pune", 18.5308, 73.8475)
    private val sd = LocationPoint("Mysuru Palace Gate", "Sayyaji Rao Rd, Mysuru, KA", "Mysuru", 12.3052, 76.6552)
    private val sac = LocationPoint("Silk Board Junction", "Outer Ring Rd, Bengaluru, KA", "Bengaluru", 12.9177, 77.6238)
    private val sb = LocationPoint("Jaipur Sindhi Camp", "Station Rd, Jaipur, RJ", "Jaipur", 26.9221, 75.7995)

    private val seedVehicles = listOf(
        Vehicle("veh_1", "user_current", "Toyota", "Camry Hybrid", 2024, "Pearl White", "8RFL204", CarType.SEDAN, 4, LuggageSize.LARGE, true, true, listOf("AC", "USB-C", "Trunk Space", "Heated Seats")),
        Vehicle("veh_2", "user_current", "Tesla", "Model Y", 2025, "Midnight Silver", "9EVX881", CarType.SUV, 4, LuggageSize.LARGE, true, false, listOf("Autopilot", "Wi-Fi", "USB-C", "Panoramic Roof")),
        Vehicle("veh_3", "drv_elena", "Honda", "Accord Touring", 2024, "Sonic Gray", "8ELN412", CarType.SEDAN, 4, LuggageSize.MEDIUM, true, true, listOf("AC", "USB Charging", "Trunk Space")),
        Vehicle("veh_4", "drv_marcus", "Volkswagen", "ID.4 Pro", 2023, "Glacier White", "8MRC990", CarType.SUV, 4, LuggageSize.LARGE, true, true, listOf("EV Silent Cabin", "Wi-Fi", "Large Trunk")),
        Vehicle("veh_5", "drv_priya", "Hyundai", "Ioniq 5", 2024, "Cyber Gray", "9PRY510", CarType.HATCHBACK, 4, LuggageSize.MEDIUM, true, true, listOf("Fast USB-C", "AC", "Eco Ride"))
    )

    private val seedRides = listOf(
        Ride(
            id = "ride_101",
            driver = driverElena,
            vehicle = seedVehicles[2],
            origin = sf,
            destination = la,
            intermediateStops = listOf(sj),
            departureDate = "Jun 15, 2026",
            departureTime = "07:30 AM",
            arrivalTime = "01:45 PM",
            durationText = "6h 15m",
            distanceKm = 615,
            pricePerSeat = 650.0,
            totalSeats = 4,
            availableSeats = 3,
            bookingMode = BookingMode.INSTANT,
            luggageSize = LuggageSize.LARGE,
            tripNote = "Direct highway ride with one 15-minute coffee break near Kettleman City.",
            coTravelers = listOf("Maya K.", "Noah P.")
        ),
        Ride(
            id = "ride_102",
            driver = driverMarcus,
            vehicle = seedVehicles[3],
            origin = sf,
            destination = la,
            intermediateStops = listOf(sb),
            departureDate = "Jun 15, 2026",
            departureTime = "09:15 AM",
            arrivalTime = "03:45 PM",
            durationText = "6h 30m",
            distanceKm = 640,
            pricePerSeat = 850.0,
            totalSeats = 4,
            availableSeats = 2,
            bookingMode = BookingMode.MANUAL,
            luggageSize = LuggageSize.LARGE,
            tripNote = "Scenic Highway 101 route stopping briefly in Santa Barbara.",
            coTravelers = listOf("Sophia L.", "Liam R.")
        ),
        Ride(
            id = "ride_103",
            driver = driverPriya,
            vehicle = seedVehicles[4],
            origin = sf,
            destination = sac,
            intermediateStops = emptyList(),
            departureDate = "Jun 15, 2026",
            departureTime = "08:00 AM",
            arrivalTime = "09:40 AM",
            durationText = "1h 40m",
            distanceKm = 142,
            pricePerSeat = 350.0,
            totalSeats = 4,
            availableSeats = 3,
            bookingMode = BookingMode.INSTANT,
            luggageSize = LuggageSize.MEDIUM,
            tripNote = "Fast commuter express from Market St to Sacramento Valley Station.",
            coTravelers = listOf("Ethan D.")
        ),
        Ride(
            id = "ride_104",
            driver = driverLucas,
            vehicle = seedVehicles[0],
            origin = la,
            destination = sd,
            intermediateStops = emptyList(),
            departureDate = "Jun 15, 2026",
            departureTime = "02:00 PM",
            arrivalTime = "04:10 PM",
            durationText = "2h 10m",
            distanceKm = 195,
            pricePerSeat = 480.0,
            totalSeats = 4,
            availableSeats = 3,
            bookingMode = BookingMode.INSTANT,
            luggageSize = LuggageSize.LARGE,
            tripNote = "Pickup at Union Station East Portal. Smooth coastal drive to Gaslamp.",
            coTravelers = listOf("Chloe M.")
        ),
        Ride(
            id = "ride_105",
            driver = defaultUser,
            vehicle = seedVehicles[0],
            origin = sf,
            destination = la,
            intermediateStops = listOf(sj),
            departureDate = "Jun 18, 2026",
            departureTime = "08:30 AM",
            arrivalTime = "02:30 PM",
            durationText = "6h 00m",
            distanceKm = 615,
            pricePerSeat = 750.0,
            totalSeats = 4,
            availableSeats = 2,
            bookingMode = BookingMode.INSTANT,
            luggageSize = LuggageSize.LARGE,
            tripNote = "Pickup outside Market St Plaza. Clean hybrid sedan with plenty of legroom.",
            coTravelers = listOf("Olivia Chen", "James Wilson")
        )
    )

    private val seedPopularRoutes = listOf(
        PopularRoute("pop_1", sf, la, 650.0, 24, "6h 15m"),
        PopularRoute("pop_2", sf, sac, 350.0, 19, "1h 40m"),
        PopularRoute("pop_3", la, sd, 480.0, 31, "2h 10m"),
        PopularRoute("pop_4", sj, sb, 580.0, 11, "4h 10m")
    )

    private val _session = MutableStateFlow(AuthSession())
    override val session: StateFlow<AuthSession> = _session.asStateFlow()

    private val _currentUser = MutableStateFlow<UserProfile?>(defaultUser)
    override val currentUser: StateFlow<UserProfile?> = _currentUser.asStateFlow()

    private val _vehicles = MutableStateFlow(seedVehicles.filter { it.ownerId == "user_current" })
    override val vehicles: StateFlow<List<Vehicle>> = _vehicles.asStateFlow()

    private val _rides = MutableStateFlow(seedRides)
    override val rides: StateFlow<List<Ride>> = _rides.asStateFlow()

    override val popularRoutes: StateFlow<List<PopularRoute>> = MutableStateFlow(seedPopularRoutes)

    private val _searchQuery = MutableStateFlow(SearchQuery())
    override val searchQuery: StateFlow<SearchQuery> = _searchQuery.asStateFlow()

    private val _publishDraft = MutableStateFlow(PublishRideDraft())
    override val publishDraft: StateFlow<PublishRideDraft> = _publishDraft.asStateFlow()

    private val _driverEarnings = MutableStateFlow(
        DriverEarningsSummary(
            totalEarnings = 18450.00,
            growthPercent = 14.5,
            activeRidesCount = 3,
            pendingRequestsCount = 2,
            upcomingRidesCount = 4,
            averageRating = 4.9,
            chartPoints = listOf(
                DailyEarningPoint("Mon", 1450.0),
                DailyEarningPoint("Tue", 2100.0),
                DailyEarningPoint("Wed", 1800.0),
                DailyEarningPoint("Thu", 2750.0),
                DailyEarningPoint("Fri", 3600.0),
                DailyEarningPoint("Sat", 4150.0),
                DailyEarningPoint("Sun", 2600.0)
            )
        )
    )
    override val driverEarnings: StateFlow<DriverEarningsSummary> = _driverEarnings.asStateFlow()

    private val seedBookings = listOf(
        Booking(
            id = "bk_901",
            rideId = "ride_105",
            ride = seedRides[4],
            passengerId = "pas_olivia",
            passengerName = "Olivia Chen",
            passengerPhone = "+1 (415) 555-0131",
            passengerRating = 4.95,
            seatIds = listOf("P1"),
            pickupNote = "Wait near Market St entrance",
            messageToDriver = "Hi Daniel! I have 1 cabin trolley bag.",
            seatPriceTotal = 750.0,
            platformFee = 61.50,
            taxAmount = 37.50,
            totalAmount = 849.00,
            status = BookingStatus.CONFIRMED
        ),
        Booking(
            id = "bk_902",
            rideId = "ride_105",
            ride = seedRides[4],
            passengerId = "pas_james",
            passengerName = "James Wilson",
            passengerPhone = "+1 (408) 555-0174",
            passengerRating = 4.82,
            seatIds = listOf("P2"),
            pickupNote = "San Jose Diridon stop",
            messageToDriver = "Joining from San Jose Diridon!",
            seatPriceTotal = 750.0,
            platformFee = 61.50,
            taxAmount = 37.50,
            totalAmount = 849.00,
            status = BookingStatus.PENDING
        ),
        Booking(
            id = "bk_903",
            rideId = "ride_105",
            ride = seedRides[4],
            passengerId = "pas_sophia",
            passengerName = "Sophia Brooks",
            passengerPhone = "+1 (650) 555-0190",
            passengerRating = 4.90,
            seatIds = listOf("P3"),
            pickupNote = "Downtown SF",
            messageToDriver = "Looking forward to the trip!",
            seatPriceTotal = 750.0,
            platformFee = 61.50,
            taxAmount = 37.50,
            totalAmount = 849.00,
            status = BookingStatus.PENDING
        )
    )

    private val _bookings = MutableStateFlow(seedBookings)
    override val bookings: StateFlow<List<Booking>> = _bookings.asStateFlow()

    private val _activeBooking = MutableStateFlow<Booking?>(seedBookings.first())
    override val activeBooking: StateFlow<Booking?> = _activeBooking.asStateFlow()

    private val _transactions = MutableStateFlow(
        listOf(
            PaymentTransaction("TXN-884102", "bk_901", "San Francisco → Los Angeles", "Elena Rostova • 1 Seat", "Jun 12, 2026", 736.00, PaymentMethodType.CREDIT_CARD, TransactionStatus.COMPLETED, TransactionType.PAYMENT),
            PaymentTransaction("TXN-883920", "bk_880", "San Francisco → Sacramento", "Priya Nair • 2 Seats", "Jun 04, 2026", 792.50, PaymentMethodType.GOOGLE_PAY, TransactionStatus.COMPLETED, TransactionType.PAYMENT),
            PaymentTransaction("TXN-882415", "bk_862", "Los Angeles → San Diego", "Lucas Meyer • 1 Seat", "May 28, 2026", 544.00, PaymentMethodType.WALLET, TransactionStatus.COMPLETED, TransactionType.PAYMENT),
            PaymentTransaction("RFD-774109", "bk_841", "San Jose → Santa Barbara", "Cancelled >24h before trip", "May 19, 2026", 580.00, PaymentMethodType.CREDIT_CARD, TransactionStatus.REFUNDED, TransactionType.REFUND),
            PaymentTransaction("RFD-771204", "bk_812", "Oakland → Sacramento", "Driver rescheduled trip", "May 08, 2026", 350.00, PaymentMethodType.APPLE_PAY, TransactionStatus.REFUNDED, TransactionType.REFUND)
        )
    )
    override val transactions: StateFlow<List<PaymentTransaction>> = _transactions.asStateFlow()

    private val _activeRefund = MutableStateFlow<RefundDetail?>(null)
    override val activeRefund: StateFlow<RefundDetail?> = _activeRefund.asStateFlow()

    private val _chatThreads = MutableStateFlow(
        listOf(
            ChatThread("th_1", "drv_elena", "Elena Rostova", "ER", "SF → LA • Jun 15, 07:30 AM", "I'll pull up right by the Market St fountain at 7:25!", "10:18 AM", 2, true),
            ChatThread("th_2", "pas_olivia", "Olivia Chen", "OC", "SF → LA • Jun 18, 08:30 AM", "Thanks for confirming my seat, Daniel!", "9:40 AM", 1, true),
            ChatThread("th_3", "drv_marcus", "Marcus Vance", "MV", "SF → LA • Jun 15, 09:15 AM", "Plenty of space for a medium suitcase.", "Yesterday", 0, false),
            ChatThread("th_4", "drv_priya", "Priya Nair", "PN", "SF → Sacramento • Jun 15", "See you near Embarcadero exit B.", "Jun 12", 0, true),
            ChatThread("th_5", "pas_james", "James Wilson", "JW", "SF → LA • Jun 18", "Can we stop briefly at San Jose Diridon?", "Jun 11", 0, false)
        )
    )
    override val chatThreads: StateFlow<List<ChatThread>> = _chatThreads.asStateFlow()

    private val _messagesByThread = MutableStateFlow(
        mapOf(
            "th_1" to listOf(
                ChatMessage("m1", "th_1", "user_current", "Hi Elena! Is there room for one carry-on suitcase?", "10:12 AM", true),
                ChatMessage("m2", "th_1", "drv_elena", "Hi Daniel! Yes, plenty of trunk space in the Accord.", "10:14 AM", false),
                ChatMessage("m3", "th_1", "user_current", "Awesome, where exactly on Market St should I wait?", "10:16 AM", true),
                ChatMessage("m4", "th_1", "drv_elena", "I'll pull up right by the Market St fountain at 7:25!", "10:18 AM", false)
            ),
            "th_2" to listOf(
                ChatMessage("m5", "th_2", "pas_olivia", "Hi Daniel, thanks for confirming my seat!", "9:38 AM", false),
                ChatMessage("m6", "th_2", "user_current", "Welcome aboard Olivia! Let me know if you need anything.", "9:40 AM", true)
            )
        )
    )

    private val _notifications = MutableStateFlow(
        listOf(
            AppNotification("n1", "Ride Departure Reminder", "Your SF → LA trip with Elena Rostova departs tomorrow at 07:30 AM.", "12m ago", NotificationCategory.RIDE_UPDATE, false),
            AppNotification("n2", "New Booking Request", "James Wilson requested 1 seat on your Jun 18 SF → LA ride.", "1h ago", NotificationCategory.BOOKING_ALERT, false),
            AppNotification("n3", "Payment Receipt Ready", "Your ₹736.00 payment for SF → LA was successfully processed.", "Yesterday", NotificationCategory.SYSTEM_NOTICE, true),
            AppNotification("n4", "Price Drop on Saved Route", "New rides from San Francisco to Sacramento starting at ₹350.", "2d ago", NotificationCategory.RIDE_UPDATE, true)
        )
    )
    override val notifications: StateFlow<List<AppNotification>> = _notifications.asStateFlow()

    private val _rideAlerts = MutableStateFlow(
        listOf(
            RideAlert("al_1", "San Francisco", "Los Angeles", "Every Friday", 750.0, true, true),
            RideAlert("al_2", "San Francisco", "Sacramento", "Jun 20, 2026", 400.0, true, true)
        )
    )
    override val rideAlerts: StateFlow<List<RideAlert>> = _rideAlerts.asStateFlow()

    private val _reviews = MutableStateFlow(
        listOf(
            Review("rev_1", "drv_elena", "Maya Kapoor", "MK", 5, "2 days ago", listOf("Punctual", "Clean Car", "Safe Driver"), "Elena was right on time and drove super smoothly all the way down I-5. Highly recommend!"),
            Review("rev_2", "drv_elena", "Noah Patterson", "NP", 5, "1 week ago", listOf("Friendly", "Comfortable"), "Great conversation and very clean Accord. Felt completely safe the entire trip."),
            Review("rev_3", "user_current", "Olivia Chen", "OC", 5, "2 weeks ago", listOf("Punctual", "Great Chat", "Clean Car"), "Daniel is an awesome host and driver. Smooth hybrid ride and clear communication."),
            Review("rev_4", "user_current", "Liam Rivera", "LR", 4, "1 month ago", listOf("Safe Driver", "Luggage Friendly"), "Very reliable pickup and generous trunk space for luggage.")
        )
    )
    override val reviews: StateFlow<List<Review>> = _reviews.asStateFlow()

    private val _emergencyContacts = MutableStateFlow(
        listOf(
            EmergencyContact("ec_1", "Sarah Carter", "Sister", "+1 (415) 555-0119"),
            EmergencyContact("ec_2", "Michael Reid", "Close Friend", "+1 (650) 555-0155")
        )
    )
    override val emergencyContacts: StateFlow<List<EmergencyContact>> = _emergencyContacts.asStateFlow()

    private val _reports = MutableStateFlow<List<SafetyReport>>(emptyList())
    override val reports: StateFlow<List<SafetyReport>> = _reports.asStateFlow()

    private val _liveLocationShared = MutableStateFlow(true)
    override val liveLocationShared: StateFlow<Boolean> = _liveLocationShared.asStateFlow()

    override val faqArticles: StateFlow<List<FaqArticle>> = MutableStateFlow(
        listOf(
            FaqArticle("faq_1", "Bookings", "How does Instant Confirmation work?", "When a driver enables Instant Confirmation, your seat is reserved immediately upon booking without waiting for manual approval."),
            FaqArticle("faq_2", "Cancellations & Refunds", "What is the RideFlow cancellation & refund policy?", "Cancel 24+ hours before departure to receive a 100% refund of the seat fare. Cancellations under 24 hours receive a 50% refund. If a driver cancels, passengers always receive a 100% full refund."),
            FaqArticle("faq_3", "Payments", "When are driver payouts released?", "Driver earnings are automatically released to your RideFlow Wallet or linked bank account 24 hours after trip completion."),
            FaqArticle("faq_4", "Trust & Safety", "How does RideFlow verify drivers and passengers?", "Every verified member completes Phone OTP, Email confirmation, and Government ID verification. Drivers also verify their Driver's License and vehicle registration.")
        )
    )

    init {
        scope.launch {
            sessionStore.sessionFlow.collect { saved ->
                _session.value = saved
            }
        }
    }

    // --- AuthRepository ---

    override suspend fun completeOnboarding() {
        sessionStore.setOnboardingDone()
        _session.update { it.copy(hasCompletedOnboarding = true) }
    }

    override suspend fun signInWithEmail(email: String, password: String): Result<UserProfile> {
        var resolvedUid: String? = null
        if (firebase.isConfigured && email.isNotBlank() && password.length >= 6) {
            firebase.signInEmailRemote(email, password).onSuccess { resolvedUid = it }
        }
        val user = (_currentUser.value ?: defaultUser).copy(
            id = resolvedUid ?: (_currentUser.value?.id ?: defaultUser.id),
            email = email.ifBlank { defaultUser.email }
        )
        _currentUser.value = user
        val newSession = AuthSession(user.id, true, true, "email")
        _session.value = newSession
        sessionStore.saveSession(newSession)
        firebase.syncUserProfile(user)
        firebase.registerDeviceToken(user.id, "")
        return Result.success(user)
    }

    override suspend fun signInWithGoogle(idToken: String): Result<UserProfile> {
        if (firebase.isConfigured && idToken.isNotBlank()) {
            firebase.signInGoogleRemote(idToken)
        }
        val user = _currentUser.value ?: defaultUser
        val newSession = AuthSession(user.id, true, true, "google")
        _session.value = newSession
        sessionStore.saveSession(newSession)
        return Result.success(user)
    }

    override suspend fun requestPhoneOtp(phoneNumber: String): Result<String> {
        return Result.success("otp_verification_${phoneNumber.takeLast(4)}")
    }

    override suspend fun verifyOtp(verificationId: String, code: String): Result<Boolean> {
        val valid = code.length == 6 && code.all { it.isDigit() }
        if (valid) {
            val user = _currentUser.value ?: defaultUser
            _currentUser.value = user.copy(verification = user.verification.copy(phoneVerified = true))
            val newSession = AuthSession(user.id, true, true, "phone")
            _session.value = newSession
            sessionStore.saveSession(newSession)
        }
        return Result.success(valid)
    }

    override suspend fun registerUser(
        firstName: String,
        lastName: String,
        email: String,
        phone: String,
        city: String,
        password: String
    ): Result<UserProfile> {
        var resolvedUid: String? = null
        if (firebase.isConfigured && email.isNotBlank() && password.length >= 6) {
            firebase.signUpEmailRemote(email, password).onSuccess { resolvedUid = it }
        }
        val user = defaultUser.copy(
            id = resolvedUid ?: "user_${UUID.randomUUID().toString().take(6)}",
            firstName = firstName.ifBlank { "Daniel" },
            lastName = lastName.ifBlank { "Carter" },
            email = email.ifBlank { defaultUser.email },
            phone = phone.ifBlank { defaultUser.phone },
            city = city.ifBlank { "San Francisco, CA" }
        )
        _currentUser.value = user
        val newSession = AuthSession(user.id, true, true, "email")
        _session.value = newSession
        sessionStore.saveSession(newSession)
        firebase.syncUserProfile(user)
        firebase.registerDeviceToken(user.id, "")
        return Result.success(user)
    }

    override suspend fun sendPasswordReset(email: String): Result<Unit> {
        if (firebase.isConfigured) firebase.sendPasswordResetRemote(email)
        return Result.success(Unit)
    }

    override suspend fun submitIdVerification(documentType: String, imageUri: String): Result<VerificationStatus> {
        firebase.uploadImage("id_docs", imageUri)
        _currentUser.update { user ->
            user?.copy(verification = user.verification.copy(governmentIdStatus = VerificationStatus.VERIFIED))
        }
        return Result.success(VerificationStatus.VERIFIED)
    }

    override suspend fun verifyEmailAndPhone(): Result<VerificationState> {
        val updated = (_currentUser.value?.verification ?: VerificationState()).copy(
            phoneVerified = true,
            emailVerified = true
        )
        _currentUser.update { it?.copy(verification = updated) }
        return Result.success(updated)
    }

    override suspend fun updateProfile(profile: UserProfile): Result<UserProfile> {
        _currentUser.value = profile
        firebase.syncUserProfile(profile)
        return Result.success(profile)
    }

    override suspend fun uploadProfilePhoto(localUri: String): Result<String> {
        val uploaded = firebase.uploadImage("avatars", localUri)
        uploaded.onSuccess { url ->
            _currentUser.update { it?.copy(photoUrl = url) }
        }
        return uploaded
    }

    override suspend fun signOut() {
        firebase.signOutRemote()
        sessionStore.clearSession()
        _session.update { it.copy(isAuthenticated = false, userId = null) }
    }

    override suspend fun deleteAccount(): Result<Unit> {
        firebase.deleteRemoteAccount()
        sessionStore.clearSession()
        _session.value = AuthSession(isAuthenticated = false, hasCompletedOnboarding = false)
        return Result.success(Unit)
    }

    // --- RideRepository ---

    override fun updateSearchQuery(transform: (SearchQuery) -> SearchQuery) {
        _searchQuery.update(transform)
    }

    override fun updatePublishDraft(transform: (PublishRideDraft) -> PublishRideDraft) {
        _publishDraft.update(transform)
    }

    override fun getRideById(rideId: String): Ride? = _rides.value.find { it.id == rideId }

    override fun searchRides(query: SearchQuery): Flow<List<Ride>> =
        _rides.map { allRides -> FilterAndSortRidesUseCase(allRides, query) }

    override suspend fun publishRide(draft: PublishRideDraft): Result<Ride> {
        val driver = _currentUser.value ?: defaultUser
        val vehicle = _vehicles.value.find { it.id == draft.selectedVehicleId } ?: _vehicles.value.first()
        val directions = locationService.getDirections(draft.origin, draft.destination)
        val newRide = Ride(
            id = "ride_${UUID.randomUUID().toString().take(6)}",
            driver = driver,
            vehicle = vehicle,
            origin = draft.origin,
            destination = draft.destination,
            intermediateStops = if (draft.intermediateStop.isNotBlank()) {
                listOf(LocationPoint(draft.intermediateStop, draft.intermediateStop, draft.intermediateStop, 37.33, -121.90))
            } else emptyList(),
            departureDate = draft.date,
            departureTime = draft.departureTime,
            arrivalTime = "02:30 PM",
            durationText = directions.durationText,
            distanceKm = directions.distanceKm,
            pricePerSeat = draft.pricePerSeat,
            totalSeats = draft.seatsAvailable,
            availableSeats = draft.seatsAvailable,
            seats = defaultSeats(draft.seatsAvailable, 0),
            bookingMode = draft.bookingMode,
            preferences = draft.preferences,
            tripNote = draft.tripNote,
            isRecurring = draft.isRecurring,
            returnTripAvailable = draft.returnTripAvailable
        )
        _rides.update { listOf(newRide) + it }
        _driverEarnings.update { it.copy(activeRidesCount = it.activeRidesCount + 1, upcomingRidesCount = it.upcomingRidesCount + 1) }
        firebase.syncPublishedRide(newRide)
        return Result.success(newRide)
    }

    override suspend fun updateRide(ride: Ride): Result<Ride> {
        _rides.update { list -> list.map { if (it.id == ride.id) ride else it } }
        firebase.syncPublishedRide(ride)
        return Result.success(ride)
    }

    override suspend fun cancelRide(rideId: String, reason: String, passengerMessage: String): Result<Unit> {
        _rides.update { list -> list.map { if (it.id == rideId) it.copy(status = RideStatus.CANCELLED) else it } }
        _notifications.update {
            listOf(
                AppNotification(
                    id = "n_${UUID.randomUUID().toString().take(5)}",
                    title = "Ride Cancelled",
                    body = "Passengers have been notified ($reason) and automatic refunds initiated.",
                    timestamp = "Just now",
                    category = NotificationCategory.RIDE_UPDATE
                )
            ) + it
        }
        return Result.success(Unit)
    }

    override suspend fun completeRide(rideId: String): Result<Ride> {
        var completed: Ride? = null
        _rides.update { list ->
            list.map {
                if (it.id == rideId) {
                    val updated = it.copy(status = RideStatus.COMPLETED)
                    completed = updated
                    updated
                } else it
            }
        }
        val ride = completed ?: _rides.value.first()
        val earned = ride.pricePerSeat * (ride.totalSeats - ride.availableSeats).coerceAtLeast(1)
        _driverEarnings.update { it.copy(totalEarnings = it.totalEarnings + earned) }
        return Result.success(ride)
    }

    // --- BookingRepository ---

    override suspend fun createBookingRequest(
        rideId: String,
        seatIds: List<String>,
        pickupNote: String,
        messageToDriver: String
    ): Result<Booking> {
        val ride = getRideById(rideId) ?: _rides.value.first()
        val user = _currentUser.value ?: defaultUser
        val chosenSeats = seatIds.ifEmpty { listOf("P1") }
        val fare = CalculateFareUseCase(ride.pricePerSeat, chosenSeats.size)
        val initialStatus = if (ride.bookingMode == BookingMode.INSTANT) BookingStatus.CONFIRMED else BookingStatus.PENDING
        val booking = Booking(
            id = "bk_${UUID.randomUUID().toString().take(6)}",
            rideId = ride.id,
            ride = ride,
            passengerId = user.id,
            passengerName = user.fullName,
            passengerPhone = user.phone,
            passengerRating = user.rating,
            seatIds = chosenSeats,
            pickupNote = pickupNote,
            messageToDriver = messageToDriver,
            seatPriceTotal = fare.seatSubtotal,
            platformFee = fare.platformFee,
            discount = fare.promoDiscount,
            taxAmount = fare.taxAmount,
            totalAmount = fare.totalAmount,
            status = initialStatus
        )
        _bookings.update { listOf(booking) + it }
        _activeBooking.value = booking
        firebase.callBookingCloudFunction(booking)
        return Result.success(booking)
    }

    override suspend fun approveBooking(bookingId: String): Result<Booking> {
        var result: Booking? = null
        _bookings.update { list ->
            list.map {
                if (it.id == bookingId) {
                    val updated = it.copy(status = BookingStatus.CONFIRMED)
                    result = updated
                    updated
                } else it
            }
        }
        val booking = result ?: _bookings.value.first()
        if (_activeBooking.value?.id == bookingId) _activeBooking.value = booking
        return Result.success(booking)
    }

    override suspend fun declineBooking(bookingId: String): Result<Booking> {
        var result: Booking? = null
        _bookings.update { list ->
            list.map {
                if (it.id == bookingId) {
                    val updated = it.copy(status = BookingStatus.DECLINED)
                    result = updated
                    updated
                } else it
            }
        }
        val booking = result ?: _bookings.value.first()
        if (_activeBooking.value?.id == bookingId) _activeBooking.value = booking
        return Result.success(booking)
    }

    override suspend fun processPayment(
        bookingId: String,
        method: PaymentMethodType,
        simulateFailure: Boolean
    ): Result<PaymentResult> {
        val booking = getBookingById(bookingId) ?: _activeBooking.value ?: _bookings.value.first()
        val result = paymentGateway.charge(booking.id, booking.totalAmount, "INR", method, simulateFailure)
        result.onSuccess { pay ->
            if (pay.isSuccess) {
                _bookings.update { list ->
                    list.map { if (it.id == booking.id) it.copy(status = BookingStatus.PAID) else it }
                }
                _activeBooking.update { if (it?.id == booking.id) it.copy(status = BookingStatus.PAID) else it }
                _transactions.update {
                    listOf(
                        PaymentTransaction(
                            id = pay.transactionId,
                            bookingId = booking.id,
                            title = "${booking.ride.origin.city} → ${booking.ride.destination.city}",
                            subtitle = "${booking.ride.driver.fullName} • ${booking.seatIds.size} Seat(s)",
                            date = "Jun 15, 2026",
                            amount = pay.amount,
                            paymentMethod = method,
                            status = TransactionStatus.COMPLETED,
                            type = TransactionType.PAYMENT
                        )
                    ) + it
                }
            }
        }
        return result
    }

    override suspend fun cancelBooking(bookingId: String, reason: CancellationReason): Result<RefundDetail> {
        val booking = getBookingById(bookingId) ?: _activeBooking.value ?: _bookings.value.first()
        val (fee, refundAmt) = CalculateRefundUseCase(booking.totalAmount, booking.platformFee, 36)
        val refundId = paymentGateway.refund(booking.id, refundAmt, reason.label).getOrDefault("RFD-99012")
        _bookings.update { list ->
            list.map { if (it.id == booking.id) it.copy(status = BookingStatus.CANCELLED) else it }
        }
        val refundDetail = RefundDetail(
            transactionId = refundId,
            bookingId = booking.id,
            originalFare = booking.totalAmount,
            cancellationFee = fee,
            refundAmount = refundAmt,
            paymentMethodLabel = "Visa •••• 4242",
            timeline = listOf(
                RefundStep("Refund Requested", "Reason: ${reason.label}", "Just now", true),
                RefundStep("Approved by RideFlow", "Policy: >24h before departure", "Just now", true),
                RefundStep("Original Payment Method", "Credited to Visa •••• 4242 (2-3 business days)", "Processing", false)
            )
        )
        _activeRefund.value = refundDetail
        _transactions.update {
            listOf(
                PaymentTransaction(
                    id = refundId,
                    bookingId = booking.id,
                    title = "${booking.ride.origin.city} → ${booking.ride.destination.city}",
                    subtitle = reason.label,
                    date = "Jun 15, 2026",
                    amount = refundAmt,
                    paymentMethod = PaymentMethodType.CREDIT_CARD,
                    status = TransactionStatus.REFUNDED,
                    type = TransactionType.REFUND
                )
            ) + it
        }
        return Result.success(refundDetail)
    }

    override fun getBookingById(bookingId: String): Booking? = _bookings.value.find { it.id == bookingId }

    override fun getRefundForTransaction(transactionId: String): RefundDetail {
        _activeRefund.value?.let { if (it.transactionId == transactionId) return it }
        val txn = _transactions.value.find { it.id == transactionId }
        val amount = txn?.amount ?: 580.00
        return RefundDetail(
            transactionId = transactionId,
            bookingId = txn?.bookingId ?: "bk_841",
            originalFare = amount + 45.00,
            cancellationFee = 45.00,
            refundAmount = amount,
            paymentMethodLabel = txn?.paymentMethod?.subtitle ?: "Visa •••• 4242",
            timeline = listOf(
                RefundStep("Refund Requested", "Submitted via RideFlow app", txn?.date ?: "May 19, 2026", true),
                RefundStep("Processed by RideFlow", "Automatic policy verification passed", txn?.date ?: "May 19, 2026", true),
                RefundStep("Original Payment Method", "Credited back to original card", "Completed", true)
            )
        )
    }

    // --- CommunicationRepository ---

    override fun observeMessages(threadId: String): Flow<List<ChatMessage>> =
        _messagesByThread.map { it[threadId].orEmpty() }

    override suspend fun sendMessage(threadId: String, content: String): Result<ChatMessage> {
        val msg = ChatMessage(
            id = "m_${UUID.randomUUID().toString().take(6)}",
            threadId = threadId,
            senderId = _currentUser.value?.id ?: "user_current",
            content = content,
            timestamp = "Now",
            isFromCurrentUser = true
        )
        _messagesByThread.update { map ->
            val current = map[threadId].orEmpty()
            map + (threadId to (current + msg))
        }
        _chatThreads.update { list ->
            list.map { if (it.id == threadId) it.copy(lastMessage = content, lastTimestamp = "Now", unreadCount = 0) else it }
        }
        firebase.syncChatMessage(threadId, msg)
        return Result.success(msg)
    }

    override suspend fun openOrCreateThread(participantId: String, participantName: String, rideSummary: String): ChatThread {
        _chatThreads.value.find { it.participantId == participantId }?.let { return it }
        val initials = participantName.split(" ").mapNotNull { it.firstOrNull() }.joinToString("").take(2).uppercase()
        val created = ChatThread(
            id = "th_${UUID.randomUUID().toString().take(5)}",
            participantId = participantId,
            participantName = participantName,
            participantInitials = initials.ifBlank { "RF" },
            rideSummary = rideSummary,
            lastMessage = "Start your conversation",
            lastTimestamp = "Now",
            unreadCount = 0,
            isOnline = true
        )
        _chatThreads.update { listOf(created) + it }
        return created
    }

    override suspend fun markNotificationRead(notificationId: String) {
        _notifications.update { list -> list.map { if (it.id == notificationId) it.copy(isRead = true) else it } }
    }

    override suspend fun markAllNotificationsRead() {
        _notifications.update { list -> list.map { it.copy(isRead = true) } }
    }

    override suspend fun createRideAlert(originCity: String, destinationCity: String, dateLabel: String, maxPrice: Double): Result<RideAlert> {
        val alert = RideAlert(
            id = "al_${UUID.randomUUID().toString().take(5)}",
            originCity = originCity,
            destinationCity = destinationCity,
            dateLabel = dateLabel,
            maxPrice = maxPrice
        )
        _rideAlerts.update { listOf(alert) + it }
        return Result.success(alert)
    }

    override suspend fun toggleRideAlert(alertId: String, active: Boolean) {
        _rideAlerts.update { list -> list.map { if (it.id == alertId) it.copy(isActive = active) else it } }
    }

    override suspend fun deleteRideAlert(alertId: String) {
        _rideAlerts.update { list -> list.filterNot { it.id == alertId } }
    }

    // --- VehicleRepository ---

    override suspend fun addVehicle(vehicle: Vehicle): Result<Vehicle> {
        val added = vehicle.copy(id = "veh_${UUID.randomUUID().toString().take(5)}")
        _vehicles.update { it + added }
        firebase.syncVehicle(added)
        return Result.success(added)
    }

    override suspend fun deleteVehicle(vehicleId: String): Result<Unit> {
        _vehicles.update { list -> list.filterNot { it.id == vehicleId } }
        return Result.success(Unit)
    }

    override suspend fun setDefaultVehicle(vehicleId: String): Result<Unit> {
        _vehicles.update { list -> list.map { it.copy(isDefault = it.id == vehicleId) } }
        return Result.success(Unit)
    }

    override fun getVehicleById(vehicleId: String): Vehicle? =
        (_vehicles.value + seedVehicles).find { it.id == vehicleId }

    // --- ReviewRepository ---

    override fun getReviewsForUser(userId: String): Flow<List<Review>> =
        _reviews.map { list -> list.filter { it.targetUserId == userId }.ifEmpty { list } }

    override suspend fun submitReview(
        targetUserId: String,
        rating: Int,
        tags: List<String>,
        comment: String,
        privateNote: String?
    ): Result<Review> {
        val user = _currentUser.value ?: defaultUser
        val review = Review(
            id = "rev_${UUID.randomUUID().toString().take(5)}",
            targetUserId = targetUserId,
            reviewerName = user.fullName,
            reviewerInitials = user.initials,
            rating = rating.coerceIn(1, 5),
            dateLabel = "Just now",
            tags = tags,
            comment = comment,
            privateNote = privateNote
        )
        _reviews.update { listOf(review) + it }
        firebase.syncReview(review)
        return Result.success(review)
    }

    // --- SafetyRepository ---

    override suspend fun addEmergencyContact(name: String, relationship: String, phone: String): Result<EmergencyContact> {
        val contact = EmergencyContact("ec_${UUID.randomUUID().toString().take(5)}", name, relationship, phone)
        _emergencyContacts.update { it + contact }
        return Result.success(contact)
    }

    override suspend fun setLiveLocationShared(enabled: Boolean) {
        _liveLocationShared.value = enabled
    }

    override suspend fun triggerSos(latitude: Double, longitude: Double): Result<Unit> {
        _notifications.update {
            listOf(
                AppNotification(
                    id = "sos_${UUID.randomUUID().toString().take(4)}",
                    title = "SOS Alert Dispatched",
                    body = "Emergency contacts & RideFlow 24/7 Safety Team notified with your live GPS coordinates.",
                    timestamp = "Just now",
                    category = NotificationCategory.SYSTEM_NOTICE
                )
            ) + it
        }
        return Result.success(Unit)
    }

    override suspend fun submitReport(
        issueType: ReportIssueType,
        rideReference: String,
        description: String,
        evidenceNote: String
    ): Result<SafetyReport> {
        val report = SafetyReport(
            id = "rep_${UUID.randomUUID().toString().take(6)}",
            issueType = issueType,
            rideReference = rideReference,
            description = description,
            evidenceNote = evidenceNote,
            createdAt = "Jun 15, 2026"
        )
        _reports.update { listOf(report) + it }
        firebase.syncSafetyReport(report)
        return Result.success(report)
    }
}
