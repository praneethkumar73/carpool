package com.rideflow.core.model

import kotlinx.serialization.Serializable

@Serializable
enum class BookingStatus(val label: String) {
    PENDING("Pending"),
    CONFIRMED("Confirmed"),
    PAID("Paid"),
    DECLINED("Declined"),
    CANCELLED("Cancelled"),
    COMPLETED("Completed")
}

@Serializable
data class Booking(
    val id: String,
    val rideId: String,
    val ride: Ride,
    val passengerId: String,
    val passengerName: String,
    val passengerPhone: String,
    val passengerRating: Double = 4.8,
    val seatIds: List<String>,
    val pickupNote: String = "",
    val messageToDriver: String = "",
    val seatPriceTotal: Double,
    val platformFee: Double,
    val discount: Double = 0.0,
    val taxAmount: Double = 0.0,
    val totalAmount: Double,
    val status: BookingStatus = BookingStatus.PENDING,
    val passCode: String = "RF-${id.takeLast(6).uppercase()}",
    val createdAt: String = "Jun 14, 2026 • 10:15 AM"
)

@Serializable
enum class PaymentMethodType(val label: String, val subtitle: String) {
    CREDIT_CARD("Credit / Debit Cards", "Visa •••• 4242"),
    APPLE_PAY("UPI / PhonePe", "Instant zero-fee UPI checkout"),
    GOOGLE_PAY("Google Pay", "Express pay with GPay UPI"),
    WALLET("RideFlow Wallet", "Balance: ₹2,500.00"),
    CASH("Cash on Pickup", "Pay driver directly at boarding")
}

@Serializable
enum class TransactionStatus(val label: String) {
    COMPLETED("Completed"),
    PENDING("Pending"),
    REFUNDED("Refunded"),
    FAILED("Failed")
}

@Serializable
enum class TransactionType {
    PAYMENT,
    REFUND,
    PAYOUT
}

@Serializable
data class PaymentTransaction(
    val id: String,
    val bookingId: String,
    val title: String,
    val subtitle: String,
    val date: String,
    val amount: Double,
    val paymentMethod: PaymentMethodType,
    val status: TransactionStatus,
    val type: TransactionType
)

@Serializable
data class RefundStep(
    val title: String,
    val subtitle: String,
    val timestamp: String,
    val isCompleted: Boolean
)

@Serializable
data class RefundDetail(
    val transactionId: String,
    val bookingId: String,
    val originalFare: Double,
    val cancellationFee: Double,
    val refundAmount: Double,
    val paymentMethodLabel: String,
    val timeline: List<RefundStep>
)

@Serializable
enum class CancellationReason(val label: String) {
    CHANGE_OF_PLANS("Change of travel plans"),
    DRIVER_DELAY("Driver schedule delay"),
    FOUND_ANOTHER_RIDE("Found an alternative ride"),
    EMERGENCY("Unexpected personal emergency")
}

@Serializable
data class PaymentResult(
    val isSuccess: Boolean,
    val transactionId: String,
    val amount: Double,
    val method: PaymentMethodType,
    val timestamp: String,
    val errorMessage: String? = null
)
