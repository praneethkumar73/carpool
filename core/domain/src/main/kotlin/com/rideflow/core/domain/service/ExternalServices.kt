package com.rideflow.core.domain.service

import com.rideflow.core.model.LocationPoint
import com.rideflow.core.model.PaymentMethodType
import com.rideflow.core.model.PaymentResult

/**
 * Provider-agnostic external service contracts so Firebase, Google Maps,
 * and Payment gateways (Stripe/Razorpay/etc.) can be swapped without touching domain or UI.
 */
interface PaymentGateway {
    val providerName: String
    suspend fun charge(
        bookingId: String,
        amount: Double,
        currency: String = "INR",
        method: PaymentMethodType,
        simulateFailure: Boolean = false
    ): Result<PaymentResult>

    suspend fun refund(
        transactionId: String,
        amount: Double,
        reason: String
    ): Result<String>
}

data class DirectionsResult(
    val distanceKm: Int,
    val durationText: String,
    val polylinePoints: List<Pair<Double, Double>>
)

interface LocationPlacesService {
    suspend fun searchPlaces(query: String): List<LocationPoint>
    suspend fun reverseGeocode(latitude: Double, longitude: Double): LocationPoint
    suspend fun getDirections(origin: LocationPoint, destination: LocationPoint): DirectionsResult
    fun getRecentLocations(): List<LocationPoint>
}

interface MediaStorageService {
    suspend fun uploadImage(remoteFolder: String, localUri: String): Result<String>
}

interface PushNotificationService {
    suspend fun registerDeviceToken(userId: String, fcmToken: String)
    suspend fun notifyBookingUpdate(userId: String, title: String, body: String)
}
