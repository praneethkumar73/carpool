package com.rideflow.core.domain.repository

import com.rideflow.core.model.*
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow

interface AuthRepository {
    val session: StateFlow<AuthSession>
    val currentUser: StateFlow<UserProfile?>

    suspend fun completeOnboarding()
    suspend fun signInWithEmail(email: String, password: String): Result<UserProfile>
    suspend fun signInWithGoogle(idToken: String): Result<UserProfile>
    suspend fun requestPhoneOtp(phoneNumber: String): Result<String>
    suspend fun verifyOtp(verificationId: String, code: String): Result<Boolean>
    suspend fun registerUser(
        firstName: String,
        lastName: String,
        email: String,
        phone: String,
        city: String,
        password: String
    ): Result<UserProfile>
    suspend fun sendPasswordReset(email: String): Result<Unit>
    suspend fun submitIdVerification(documentType: String, imageUri: String): Result<VerificationStatus>
    suspend fun verifyEmailAndPhone(): Result<VerificationState>
    suspend fun updateProfile(profile: UserProfile): Result<UserProfile>
    suspend fun uploadProfilePhoto(localUri: String): Result<String>
    suspend fun signOut()
    suspend fun deleteAccount(): Result<Unit>
}

interface RideRepository {
    val rides: StateFlow<List<Ride>>
    val popularRoutes: StateFlow<List<PopularRoute>>
    val searchQuery: StateFlow<SearchQuery>
    val publishDraft: StateFlow<PublishRideDraft>
    val driverEarnings: StateFlow<DriverEarningsSummary>

    fun updateSearchQuery(transform: (SearchQuery) -> SearchQuery)
    fun updatePublishDraft(transform: (PublishRideDraft) -> PublishRideDraft)
    fun getRideById(rideId: String): Ride?
    fun searchRides(query: SearchQuery): Flow<List<Ride>>
    suspend fun publishRide(draft: PublishRideDraft): Result<Ride>
    suspend fun updateRide(ride: Ride): Result<Ride>
    suspend fun cancelRide(rideId: String, reason: String, passengerMessage: String): Result<Unit>
    suspend fun completeRide(rideId: String): Result<Ride>
}

interface BookingRepository {
    val bookings: StateFlow<List<Booking>>
    val activeBooking: StateFlow<Booking?>
    val transactions: StateFlow<List<PaymentTransaction>>
    val activeRefund: StateFlow<RefundDetail?>

    suspend fun createBookingRequest(
        rideId: String,
        seatIds: List<String>,
        pickupNote: String,
        messageToDriver: String
    ): Result<Booking>

    suspend fun approveBooking(bookingId: String): Result<Booking>
    suspend fun declineBooking(bookingId: String): Result<Booking>
    suspend fun processPayment(
        bookingId: String,
        method: PaymentMethodType,
        simulateFailure: Boolean = false
    ): Result<PaymentResult>

    suspend fun cancelBooking(
        bookingId: String,
        reason: CancellationReason
    ): Result<RefundDetail>

    fun getBookingById(bookingId: String): Booking?
    fun getRefundForTransaction(transactionId: String): RefundDetail
}

interface CommunicationRepository {
    val chatThreads: StateFlow<List<ChatThread>>
    val notifications: StateFlow<List<AppNotification>>
    val rideAlerts: StateFlow<List<RideAlert>>

    fun observeMessages(threadId: String): Flow<List<ChatMessage>>
    suspend fun sendMessage(threadId: String, content: String): Result<ChatMessage>
    suspend fun openOrCreateThread(participantId: String, participantName: String, rideSummary: String): ChatThread
    suspend fun markNotificationRead(notificationId: String)
    suspend fun markAllNotificationsRead()
    suspend fun createRideAlert(originCity: String, destinationCity: String, dateLabel: String, maxPrice: Double): Result<RideAlert>
    suspend fun toggleRideAlert(alertId: String, active: Boolean)
    suspend fun deleteRideAlert(alertId: String)
}

interface VehicleRepository {
    val vehicles: StateFlow<List<Vehicle>>
    suspend fun addVehicle(vehicle: Vehicle): Result<Vehicle>
    suspend fun deleteVehicle(vehicleId: String): Result<Unit>
    suspend fun setDefaultVehicle(vehicleId: String): Result<Unit>
    fun getVehicleById(vehicleId: String): Vehicle?
}

interface ReviewRepository {
    val reviews: StateFlow<List<Review>>
    fun getReviewsForUser(userId: String): Flow<List<Review>>
    suspend fun submitReview(
        targetUserId: String,
        rating: Int,
        tags: List<String>,
        comment: String,
        privateNote: String?
    ): Result<Review>
}

interface SafetyRepository {
    val emergencyContacts: StateFlow<List<EmergencyContact>>
    val reports: StateFlow<List<SafetyReport>>
    val faqArticles: StateFlow<List<FaqArticle>>
    val liveLocationShared: StateFlow<Boolean>

    suspend fun addEmergencyContact(name: String, relationship: String, phone: String): Result<EmergencyContact>
    suspend fun setLiveLocationShared(enabled: Boolean)
    suspend fun triggerSos(latitude: Double, longitude: Double): Result<Unit>
    suspend fun submitReport(
        issueType: ReportIssueType,
        rideReference: String,
        description: String,
        evidenceNote: String
    ): Result<SafetyReport>
}
