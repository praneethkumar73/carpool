package com.rideflow.core.model

import kotlinx.serialization.Serializable

@Serializable
data class LocationPoint(
    val name: String,
    val address: String,
    val city: String,
    val latitude: Double,
    val longitude: Double
)

@Serializable
data class PopularRoute(
    val id: String,
    val origin: LocationPoint,
    val destination: LocationPoint,
    val startingPrice: Double,
    val activeRidesCount: Int,
    val estimatedDuration: String
)

@Serializable
enum class CarType(val label: String) {
    SEDAN("Sedan"),
    SUV("SUV"),
    HATCHBACK("Hatchback"),
    VAN("Van")
}

@Serializable
enum class LuggageSize(val label: String) {
    SMALL("Small"),
    MEDIUM("Medium"),
    LARGE("Large")
}

@Serializable
data class Vehicle(
    val id: String,
    val ownerId: String,
    val make: String,
    val model: String,
    val year: Int,
    val color: String,
    val licensePlate: String,
    val carType: CarType = CarType.SEDAN,
    val totalPassengerSeats: Int = 4,
    val luggageCapacity: LuggageSize = LuggageSize.LARGE,
    val isVerified: Boolean = true,
    val isDefault: Boolean = false,
    val amenities: List<String> = listOf("AC", "USB Charging", "Trunk Space")
) {
    val displayName: String get() = "$make $model"
}

@Serializable
enum class SeatStatus {
    DRIVER,
    AVAILABLE,
    SELECTED,
    BOOKED
}

@Serializable
data class SeatSlot(
    val seatId: String,
    val label: String,
    val row: Int,
    val column: Int,
    val status: SeatStatus
)

@Serializable
enum class BookingMode(val label: String, val subtitle: String) {
    INSTANT("Instant Confirmation", "Passengers book immediately without waiting"),
    MANUAL("Review Requests Manually", "Approve or decline each passenger request")
}

@Serializable
enum class RideStatus {
    SCHEDULED,
    IN_PROGRESS,
    COMPLETED,
    CANCELLED
}

@Serializable
data class Ride(
    val id: String,
    val driver: UserProfile,
    val vehicle: Vehicle,
    val origin: LocationPoint,
    val destination: LocationPoint,
    val intermediateStops: List<LocationPoint> = emptyList(),
    val departureDate: String,
    val departureTime: String,
    val arrivalTime: String,
    val durationText: String,
    val distanceKm: Int,
    val pricePerSeat: Double,
    val totalSeats: Int,
    val availableSeats: Int,
    val seats: List<SeatSlot> = defaultSeats(totalSeats, totalSeats - availableSeats),
    val bookingMode: BookingMode = BookingMode.INSTANT,
    val luggageSize: LuggageSize = LuggageSize.MEDIUM,
    val preferences: TravelPreferences = TravelPreferences(),
    val tripNote: String = "",
    val status: RideStatus = RideStatus.SCHEDULED,
    val coTravelers: List<String> = emptyList(),
    val isRecurring: Boolean = false,
    val returnTripAvailable: Boolean = false
)

fun defaultSeats(totalPassengerSeats: Int = 4, bookedCount: Int = 1): List<SeatSlot> {
    val slots = mutableListOf(
        SeatSlot("D1", "Driver", 0, 0, SeatStatus.DRIVER)
    )
    val passengerCoords = listOf(
        Triple("P1", "Front Right", Pair(0, 2)),
        Triple("P2", "Rear Left", Pair(1, 0)),
        Triple("P3", "Rear Center", Pair(1, 1)),
        Triple("P4", "Rear Right", Pair(1, 2))
    ).take(totalPassengerSeats.coerceIn(1, 4))

    passengerCoords.forEachIndexed { index, (id, label, pos) ->
        val status = if (index < bookedCount) SeatStatus.BOOKED else SeatStatus.AVAILABLE
        slots.add(SeatSlot(id, label, pos.first, pos.second, status))
    }
    return slots
}

@Serializable
enum class TimePreference(val label: String) {
    MORNING("Morning"),
    AFTERNOON("Afternoon"),
    EVENING("Evening")
}

@Serializable
enum class SortOption(val label: String, val description: String) {
    CHEAPEST("Cheapest", "Lowest price per seat first"),
    EARLIEST("Earliest departure", "Departing soonest first"),
    HIGHEST_RATING("Highest rating", "Top-rated drivers first"),
    SHORTEST_ROUTE("Shortest route", "Fastest travel duration first")
}

@Serializable
data class SearchFilter(
    val minPrice: Double = 0.0,
    val maxPrice: Double = 2500.0,
    val earliestHour: Int = 5,
    val latestHour: Int = 23,
    val verifiedDriversOnly: Boolean = false,
    val luggageSize: LuggageSize? = null,
    val carTypes: Set<CarType> = emptySet()
)

@Serializable
data class SearchQuery(
    val origin: LocationPoint? = null,
    val destination: LocationPoint? = null,
    val date: String = "Jun 15, 2026",
    val timePreference: TimePreference = TimePreference.MORNING,
    val passengerCount: Int = 1,
    val extraLuggage: Boolean = false,
    val quietRidePreferred: Boolean = false,
    val sortOption: SortOption = SortOption.CHEAPEST,
    val filter: SearchFilter = SearchFilter()
)

@Serializable
data class PublishRideDraft(
    val origin: LocationPoint = LocationPoint("Bandra Kurla Complex", "BKC Main Rd, Mumbai, MH", "Mumbai", 19.0653, 72.8687),
    val intermediateStop: String = "Lonavala Expressway Exit",
    val destination: LocationPoint = LocationPoint("Shivajinagar Hub", "JM Road, Pune, MH", "Pune", 18.5308, 73.8475),
    val date: String = "Jun 18, 2026",
    val departureTime: String = "08:30 AM",
    val isRecurring: Boolean = false,
    val returnTripAvailable: Boolean = true,
    val seatsAvailable: Int = 3,
    val pricePerSeat: Double = 750.0,
    val selectedVehicleId: String = "veh_1",
    val preferences: TravelPreferences = TravelPreferences(),
    val bookingMode: BookingMode = BookingMode.INSTANT,
    val tripNote: String = "Pickup near the main fountain entrance. 1 medium suitcase per passenger."
)
