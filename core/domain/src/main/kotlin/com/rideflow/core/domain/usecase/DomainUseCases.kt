package com.rideflow.core.domain.usecase

import com.rideflow.core.model.Ride
import com.rideflow.core.model.SearchQuery
import com.rideflow.core.model.SortOption
import kotlin.math.roundToInt

data class FareBreakdown(
    val seatSubtotal: Double,
    val platformFee: Double,
    val promoDiscount: Double,
    val taxAmount: Double,
    val totalAmount: Double
)

object CalculateFareUseCase {
    operator fun invoke(
        pricePerSeat: Double,
        seatCount: Int,
        promoDiscount: Double = 0.0
    ): FareBreakdown {
        val count = seatCount.coerceAtLeast(1)
        val subtotal = roundCurrency(pricePerSeat * count)
        val platformFee = roundCurrency(subtotal * 0.08 + 1.50)
        val tax = roundCurrency(subtotal * 0.05)
        val appliedDiscount = promoDiscount.coerceAtMost(subtotal)
        val total = roundCurrency((subtotal + platformFee + tax - appliedDiscount).coerceAtLeast(0.0))
        return FareBreakdown(
            seatSubtotal = subtotal,
            platformFee = platformFee,
            promoDiscount = roundCurrency(appliedDiscount),
            taxAmount = tax,
            totalAmount = total
        )
    }

    private fun roundCurrency(value: Double): Double = (value * 100.0).roundToInt() / 100.0
}

object CalculateRefundUseCase {
    /**
     * BlaBlaCar-inspired tiered refund policy:
     * - >= 24h before departure: 100% seat fare refunded (platform fee retained)
     * - < 24h before departure: 50% refund
     */
    operator fun invoke(
        originalTotal: Double,
        platformFee: Double,
        hoursBeforeDeparture: Int = 36
    ): Pair<Double, Double> {
        val cancellationFee = if (hoursBeforeDeparture >= 24) {
            platformFee
        } else {
            ((originalTotal * 0.5) * 100.0).roundToInt() / 100.0
        }
        val refund = ((originalTotal - cancellationFee).coerceAtLeast(0.0) * 100.0).roundToInt() / 100.0
        return Pair(cancellationFee, refund)
    }
}

object FilterAndSortRidesUseCase {
    operator fun invoke(rides: List<Ride>, query: SearchQuery): List<Ride> {
        val filter = query.filter
        val qOrigin = query.origin
        val qDest = query.destination
        val filtered = rides.filter { ride ->
            val matchesOrigin = qOrigin == null ||
                ride.origin.city.contains(qOrigin.city, ignoreCase = true) ||
                ride.origin.name.contains(qOrigin.name, ignoreCase = true)
            val matchesDest = qDest == null ||
                ride.destination.city.contains(qDest.city, ignoreCase = true) ||
                ride.destination.name.contains(qDest.name, ignoreCase = true)
            val matchesSeats = ride.availableSeats >= query.passengerCount
            val matchesPrice = ride.pricePerSeat in filter.minPrice..filter.maxPrice
            val matchesVerified = !filter.verifiedDriversOnly || ride.driver.verification.isFullyVerified
            val matchesLuggage = filter.luggageSize == null || ride.luggageSize == filter.luggageSize
            val matchesCarType = filter.carTypes.isEmpty() || ride.vehicle.carType in filter.carTypes

            matchesOrigin && matchesDest && matchesSeats && matchesPrice &&
                matchesVerified && matchesLuggage && matchesCarType
        }

        return when (query.sortOption) {
            SortOption.CHEAPEST -> filtered.sortedBy { it.pricePerSeat }
            SortOption.EARLIEST -> filtered.sortedBy { it.departureTime }
            SortOption.HIGHEST_RATING -> filtered.sortedByDescending { it.driver.rating }
            SortOption.SHORTEST_ROUTE -> filtered.sortedBy { it.distanceKm }
        }
    }
}
