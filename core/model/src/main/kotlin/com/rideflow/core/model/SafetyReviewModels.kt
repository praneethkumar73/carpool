package com.rideflow.core.model

import kotlinx.serialization.Serializable

@Serializable
data class Review(
    val id: String,
    val targetUserId: String,
    val reviewerName: String,
    val reviewerInitials: String,
    val rating: Int,
    val dateLabel: String,
    val tags: List<String>,
    val comment: String,
    val privateNote: String? = null
)

@Serializable
data class EmergencyContact(
    val id: String,
    val name: String,
    val relationship: String,
    val phone: String
)

@Serializable
enum class ReportIssueType(val label: String) {
    SAFETY_CONCERN("Safety Concern"),
    NO_SHOW("Driver or Passenger No-Show"),
    INAPPROPRIATE_BEHAVIOR("Inappropriate Behavior"),
    VEHICLE_MISMATCH("Vehicle Did Not Match Listing"),
    OVERCHARGING("Extra Charges / Payment Issue")
}

@Serializable
data class SafetyReport(
    val id: String,
    val issueType: ReportIssueType,
    val rideReference: String,
    val description: String,
    val evidenceNote: String = "",
    val createdAt: String
)

@Serializable
data class FaqArticle(
    val id: String,
    val category: String,
    val question: String,
    val answer: String
)

@Serializable
data class DailyEarningPoint(
    val label: String,
    val amount: Double
)

@Serializable
data class DriverEarningsSummary(
    val totalEarnings: Double,
    val growthPercent: Double,
    val activeRidesCount: Int,
    val pendingRequestsCount: Int,
    val upcomingRidesCount: Int,
    val averageRating: Double,
    val chartPoints: List<DailyEarningPoint>
)
