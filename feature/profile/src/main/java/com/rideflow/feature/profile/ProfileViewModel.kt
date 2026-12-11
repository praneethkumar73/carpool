package com.rideflow.feature.profile

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.rideflow.core.domain.repository.*
import com.rideflow.core.model.*
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class ProfileViewModel @Inject constructor(
    private val authRepository: AuthRepository,
    private val vehicleRepository: VehicleRepository,
    private val reviewRepository: ReviewRepository,
    private val safetyRepository: SafetyRepository
) : ViewModel() {

    val currentUser: StateFlow<UserProfile?> = authRepository.currentUser
    val vehicles: StateFlow<List<Vehicle>> = vehicleRepository.vehicles
    val reviews: StateFlow<List<Review>> = reviewRepository.reviews
    val emergencyContacts: StateFlow<List<EmergencyContact>> = safetyRepository.emergencyContacts
    val faqArticles: StateFlow<List<FaqArticle>> = safetyRepository.faqArticles
    val liveLocationShared: StateFlow<Boolean> = safetyRepository.liveLocationShared

    fun saveProfile(profile: UserProfile, onSaved: () -> Unit) {
        viewModelScope.launch {
            authRepository.updateProfile(profile)
            onSaved()
        }
    }

    fun uploadAvatar(uri: String) {
        viewModelScope.launch { authRepository.uploadProfilePhoto(uri) }
    }

    fun addVehicle(make: String, model: String, year: Int, color: String, plate: String, carType: CarType) {
        val ownerId = currentUser.value?.id ?: "user_current"
        viewModelScope.launch {
            vehicleRepository.addVehicle(
                Vehicle(
                    id = "",
                    ownerId = ownerId,
                    make = make.ifBlank { "Honda" },
                    model = model.ifBlank { "Civic" },
                    year = year,
                    color = color.ifBlank { "Silver" },
                    licensePlate = plate.ifBlank { "8NEW100" },
                    carType = carType
                )
            )
        }
    }

    fun deleteVehicle(vehicleId: String) {
        viewModelScope.launch { vehicleRepository.deleteVehicle(vehicleId) }
    }

    fun setDefaultVehicle(vehicleId: String) {
        viewModelScope.launch { vehicleRepository.setDefaultVehicle(vehicleId) }
    }

    fun submitReview(rating: Int, tags: List<String>, comment: String, privateNote: String, onSubmitted: () -> Unit) {
        viewModelScope.launch {
            reviewRepository.submitReview(
                targetUserId = "drv_elena",
                rating = rating,
                tags = tags,
                comment = comment.ifBlank { "Great ride experience!" },
                privateNote = privateNote.ifBlank { null }
            )
            onSubmitted()
        }
    }

    fun toggleLiveLocation(enabled: Boolean) {
        viewModelScope.launch { safetyRepository.setLiveLocationShared(enabled) }
    }

    fun addEmergencyContact(name: String, relation: String, phone: String) {
        if (name.isBlank() || phone.isBlank()) return
        viewModelScope.launch { safetyRepository.addEmergencyContact(name, relation.ifBlank { "Family" }, phone) }
    }

    fun activateSos(onActivated: () -> Unit) {
        viewModelScope.launch {
            safetyRepository.triggerSos(37.7749, -122.4194)
            onActivated()
        }
    }

    fun submitSafetyReport(issueType: ReportIssueType, rideRef: String, details: String, evidence: String, onDone: () -> Unit) {
        viewModelScope.launch {
            safetyRepository.submitReport(issueType, rideRef.ifBlank { "Ride #105" }, details, evidence)
            onDone()
        }
    }

    fun logout(onLoggedOut: () -> Unit) {
        viewModelScope.launch {
            authRepository.signOut()
            onLoggedOut()
        }
    }

    fun deleteAccount(onDeleted: () -> Unit) {
        viewModelScope.launch {
            authRepository.deleteAccount()
            onDeleted()
        }
    }
}
