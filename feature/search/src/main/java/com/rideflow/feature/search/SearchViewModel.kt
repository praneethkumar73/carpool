package com.rideflow.feature.search

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.rideflow.core.domain.repository.AuthRepository
import com.rideflow.core.domain.repository.CommunicationRepository
import com.rideflow.core.domain.repository.ReviewRepository
import com.rideflow.core.domain.repository.RideRepository
import com.rideflow.core.domain.service.LocationPlacesService
import com.rideflow.core.model.*
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class SearchViewModel @Inject constructor(
    private val rideRepository: RideRepository,
    private val authRepository: AuthRepository,
    private val communicationRepository: CommunicationRepository,
    private val reviewRepository: ReviewRepository,
    private val locationService: LocationPlacesService
) : ViewModel() {

    val currentUser: StateFlow<UserProfile?> = authRepository.currentUser
    val popularRoutes: StateFlow<List<PopularRoute>> = rideRepository.popularRoutes
    val allRides: StateFlow<List<Ride>> = rideRepository.rides
    val searchQuery: StateFlow<SearchQuery> = rideRepository.searchQuery
    val recentLocations: List<LocationPoint> = locationService.getRecentLocations()

    @OptIn(ExperimentalCoroutinesApi::class)
    val searchResults: StateFlow<List<Ride>> = searchQuery
        .flatMapLatest { rideRepository.searchRides(it) }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), rideRepository.rides.value)

    private val _placeSuggestions = MutableStateFlow(recentLocations)
    val placeSuggestions: StateFlow<List<LocationPoint>> = _placeSuggestions.asStateFlow()

    private val _selectedSeatIds = MutableStateFlow<Set<String>>(setOf("P1"))
    val selectedSeatIds: StateFlow<Set<String>> = _selectedSeatIds.asStateFlow()

    fun searchPlaces(query: String) {
        viewModelScope.launch {
            _placeSuggestions.value = locationService.searchPlaces(query)
        }
    }

    fun selectOrigin(location: LocationPoint) {
        rideRepository.updateSearchQuery { it.copy(origin = location) }
    }

    fun selectOriginByLatLng(lat: Double, lng: Double) {
        viewModelScope.launch {
            val resolved = locationService.reverseGeocode(lat, lng)
            rideRepository.updateSearchQuery { it.copy(origin = resolved) }
        }
    }

    fun selectDestination(location: LocationPoint) {
        rideRepository.updateSearchQuery { it.copy(destination = location) }
    }

    fun selectDestinationByLatLng(lat: Double, lng: Double) {
        viewModelScope.launch {
            val resolved = locationService.reverseGeocode(lat, lng)
            rideRepository.updateSearchQuery { it.copy(destination = resolved) }
        }
    }

    fun selectPopularRoute(route: PopularRoute) {
        rideRepository.updateSearchQuery {
            it.copy(origin = route.origin, destination = route.destination)
        }
    }

    fun updateDateAndTime(date: String, timePreference: TimePreference) {
        rideRepository.updateSearchQuery { it.copy(date = date, timePreference = timePreference) }
    }

    fun updatePassengerPreferences(count: Int, extraLuggage: Boolean, quietRide: Boolean) {
        rideRepository.updateSearchQuery {
            it.copy(
                passengerCount = count.coerceIn(1, 4),
                extraLuggage = extraLuggage,
                quietRidePreferred = quietRide
            )
        }
    }

    fun updateFilter(filter: SearchFilter) {
        rideRepository.updateSearchQuery { it.copy(filter = filter) }
    }

    fun updateSort(sortOption: SortOption) {
        rideRepository.updateSearchQuery { it.copy(sortOption = sortOption) }
    }

    fun getRide(rideId: String): Ride = rideRepository.getRideById(rideId) ?: allRides.value.first()

    fun getDriverReviews(driverId: String): Flow<List<Review>> = reviewRepository.getReviewsForUser(driverId)

    fun resetSelectedSeats(ride: Ride) {
        val firstAvail = ride.seats.firstOrNull { it.status == SeatStatus.AVAILABLE }?.seatId
        _selectedSeatIds.value = if (firstAvail != null) setOf(firstAvail) else emptySet()
    }

    fun toggleSeat(seatId: String) {
        _selectedSeatIds.update { current ->
            if (seatId in current) {
                if (current.size > 1) current - seatId else current
            } else {
                current + seatId
            }
        }
    }

    fun startChatWithDriver(driver: UserProfile, rideSummary: String, onThreadReady: (String) -> Unit) {
        viewModelScope.launch {
            val thread = communicationRepository.openOrCreateThread(driver.id, driver.fullName, rideSummary)
            onThreadReady(thread.id)
        }
    }
}
