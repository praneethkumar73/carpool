package com.rideflow.feature.driver

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.rideflow.core.domain.repository.*
import com.rideflow.core.model.*
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class DriverViewModel @Inject constructor(
    private val rideRepository: RideRepository,
    private val bookingRepository: BookingRepository,
    private val vehicleRepository: VehicleRepository,
    private val communicationRepository: CommunicationRepository
) : ViewModel() {

    val earnings: StateFlow<DriverEarningsSummary> = rideRepository.driverEarnings
    val rides: StateFlow<List<Ride>> = rideRepository.rides
    val publishDraft: StateFlow<PublishRideDraft> = rideRepository.publishDraft
    val bookings: StateFlow<List<Booking>> = bookingRepository.bookings
    val vehicles: StateFlow<List<Vehicle>> = vehicleRepository.vehicles

    fun updateDraft(transform: (PublishRideDraft) -> PublishRideDraft) {
        rideRepository.updatePublishDraft(transform)
    }

    fun publishCurrentDraft(onPublished: (Ride) -> Unit) {
        viewModelScope.launch {
            rideRepository.publishRide(publishDraft.value).onSuccess { onPublished(it) }
        }
    }

    fun approveBooking(bookingId: String) {
        viewModelScope.launch { bookingRepository.approveBooking(bookingId) }
    }

    fun declineBooking(bookingId: String) {
        viewModelScope.launch { bookingRepository.declineBooking(bookingId) }
    }

    fun updateRideDetails(ride: Ride, onSaved: () -> Unit) {
        viewModelScope.launch {
            rideRepository.updateRide(ride)
            onSaved()
        }
    }

    fun cancelRide(rideId: String, reason: String, message: String, onCancelled: () -> Unit) {
        viewModelScope.launch {
            rideRepository.cancelRide(rideId, reason, message)
            onCancelled()
        }
    }

    fun completeActiveTrip(rideId: String, onCompleted: () -> Unit) {
        viewModelScope.launch {
            rideRepository.completeRide(rideId)
            onCompleted()
        }
    }

    fun contactPassenger(passengerId: String, passengerName: String, onOpenChat: (String) -> Unit) {
        viewModelScope.launch {
            val thread = communicationRepository.openOrCreateThread(passengerId, passengerName, "SF → LA • Active Ride")
            onOpenChat(thread.id)
        }
    }
}
