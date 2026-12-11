package com.rideflow.core.model

import kotlinx.serialization.Serializable

@Serializable
data class ChatThread(
    val id: String,
    val participantId: String,
    val participantName: String,
    val participantInitials: String,
    val rideSummary: String,
    val lastMessage: String,
    val lastTimestamp: String,
    val unreadCount: Int = 0,
    val isOnline: Boolean = true
)

@Serializable
data class ChatMessage(
    val id: String,
    val threadId: String,
    val senderId: String,
    val content: String,
    val timestamp: String,
    val isFromCurrentUser: Boolean,
    val isRead: Boolean = true
)

@Serializable
enum class NotificationCategory(val label: String) {
    RIDE_UPDATE("Ride Updates"),
    BOOKING_ALERT("Booking Alerts"),
    SYSTEM_NOTICE("System Notices")
}

@Serializable
data class AppNotification(
    val id: String,
    val title: String,
    val body: String,
    val timestamp: String,
    val category: NotificationCategory,
    val isRead: Boolean = false,
    val targetRoute: String? = null
)

@Serializable
data class RideAlert(
    val id: String,
    val originCity: String,
    val destinationCity: String,
    val dateLabel: String,
    val maxPrice: Double,
    val priceDropAlertsEnabled: Boolean = true,
    val isActive: Boolean = true
)
