package com.rideflow.feature.booking

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.rideflow.core.domain.repository.BookingRepository
import com.rideflow.core.domain.repository.RideRepository
import com.rideflow.core.model.*
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class BookingViewModel @Inject constructor(
    private val bookingRepository: BookingRepository,
    private val rideRepository: RideRepository
) : ViewModel() {

    val bookings: StateFlow<List<Booking>> = bookingRepository.bookings
    val activeBooking: StateFlow<Booking?> = bookingRepository.activeBooking
    val transactions: StateFlow<List<PaymentTransaction>> = bookingRepository.transactions
    val activeRefund: StateFlow<RefundDetail?> = bookingRepository.activeRefund

    private val _selectedPaymentMethod = MutableStateFlow(PaymentMethodType.CREDIT_CARD)
    val selectedPaymentMethod: StateFlow<PaymentMethodType> = _selectedPaymentMethod.asStateFlow()

    private val _lastPaymentResult = MutableStateFlow<PaymentResult?>(null)
    val lastPaymentResult: StateFlow<PaymentResult?> = _lastPaymentResult.asStateFlow()

    private val _simulateFailureNext = MutableStateFlow(false)
    val simulateFailureNext: StateFlow<Boolean> = _simulateFailureNext.asStateFlow()

    fun getRide(rideId: String): Ride = rideRepository.getRideById(rideId) ?: rideRepository.rides.value.first()

    fun selectPaymentMethod(method: PaymentMethodType) {
        _selectedPaymentMethod.value = method
    }

    fun setSimulateFailure(enabled: Boolean) {
        _simulateFailureNext.value = enabled
    }

    fun submitBookingRequest(
        rideId: String,
        seatIds: List<String>,
        pickupNote: String,
        messageToDriver: String,
        onCreated: (Booking) -> Unit
    ) {
        viewModelScope.launch {
            bookingRepository.createBookingRequest(rideId, seatIds, pickupNote, messageToDriver)
                .onSuccess { onCreated(it) }
        }
    }

    fun approveActiveBooking(onApproved: () -> Unit) {
        val current = activeBooking.value ?: return
        viewModelScope.launch {
            bookingRepository.approveBooking(current.id)
            onApproved()
        }
    }

    fun executePayment(onResult: (Boolean) -> Unit) {
        val booking = activeBooking.value ?: bookings.value.firstOrNull() ?: return
        viewModelScope.launch {
            val res = bookingRepository.processPayment(
                bookingId = booking.id,
                method = _selectedPaymentMethod.value,
                simulateFailure = _simulateFailureNext.value
            )
            res.onSuccess { paymentResult ->
                _lastPaymentResult.value = paymentResult
                _simulateFailureNext.value = false
                onResult(paymentResult.isSuccess)
            }.onFailure {
                onResult(false)
            }
        }
    }

    fun cancelActiveBooking(reason: CancellationReason, onCancelled: (String) -> Unit) {
        val booking = activeBooking.value ?: bookings.value.firstOrNull() ?: return
        viewModelScope.launch {
            bookingRepository.cancelBooking(booking.id, reason).onSuccess { refund ->
                onCancelled(refund.transactionId)
            }
        }
    }

    fun getRefundDetail(transactionId: String): RefundDetail =
        bookingRepository.getRefundForTransaction(transactionId)
}
