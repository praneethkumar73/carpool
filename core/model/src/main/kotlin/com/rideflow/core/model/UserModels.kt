package com.rideflow.core.model

import kotlinx.serialization.Serializable

@Serializable
enum class VerificationStatus {
    VERIFIED,
    PENDING,
    UNVERIFIED,
    REJECTED
}

@Serializable
data class VerificationState(
    val phoneVerified: Boolean = true,
    val emailVerified: Boolean = true,
    val governmentIdStatus: VerificationStatus = VerificationStatus.VERIFIED,
    val driverLicenseStatus: VerificationStatus = VerificationStatus.VERIFIED,
    val selfieStatus: VerificationStatus = VerificationStatus.PENDING
) {
    val isFullyVerified: Boolean
        get() = phoneVerified && emailVerified && governmentIdStatus == VerificationStatus.VERIFIED
}

@Serializable
data class TravelPreferences(
    val chatty: Boolean = true,
    val music: Boolean = true,
    val smokingAllowed: Boolean = false,
    val petsAllowed: Boolean = true,
    val luggageFriendly: Boolean = true
)

@Serializable
data class UserProfile(
    val id: String,
    val firstName: String,
    val lastName: String,
    val email: String,
    val phone: String,
    val city: String,
    val bio: String = "",
    val photoUrl: String? = null,
    val memberSince: String = "2023",
    val rating: Double = 4.9,
    val reviewCount: Int = 48,
    val ridesTaken: Int = 34,
    val ridesPublished: Int = 18,
    val verification: VerificationState = VerificationState(),
    val preferences: TravelPreferences = TravelPreferences(),
    val isDriverMode: Boolean = false
) {
    val fullName: String get() = "$firstName $lastName".trim()
    val initials: String
        get() = "${firstName.firstOrNull() ?: 'R'}${lastName.firstOrNull() ?: 'F'}".uppercase()
}

@Serializable
data class AuthSession(
    val userId: String? = null,
    val isAuthenticated: Boolean = false,
    val hasCompletedOnboarding: Boolean = false,
    val authProvider: String = "email"
)
