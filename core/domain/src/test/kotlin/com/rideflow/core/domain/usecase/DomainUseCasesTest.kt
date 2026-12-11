package com.rideflow.core.domain.usecase

import com.rideflow.core.model.*
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DomainUseCasesTest {

    @Test
    fun `calculate fare computes subtotal fee tax and total accurately`() {
        val result = CalculateFareUseCase(pricePerSeat = 40.0, seatCount = 2, promoDiscount = 5.0)
        assertEquals(80.0, result.seatSubtotal, 0.01)
        assertEquals(7.90, result.platformFee, 0.01)
        assertEquals(4.00, result.taxAmount, 0.01)
        assertEquals(5.00, result.promoDiscount, 0.01)
        assertEquals(86.90, result.totalAmount, 0.01)
    }

    @Test
    fun `calculate refund applies full seat refund before 24h and 50 percent within 24h`() {
        val (feeEarly, refundEarly) = CalculateRefundUseCase(originalTotal = 100.0, platformFee = 8.0, hoursBeforeDeparture = 36)
        assertEquals(8.0, feeEarly, 0.01)
        assertEquals(92.0, refundEarly, 0.01)

        val (feeLate, refundLate) = CalculateRefundUseCase(originalTotal = 100.0, platformFee = 8.0, hoursBeforeDeparture = 6)
        assertEquals(50.0, feeLate, 0.01)
        assertEquals(50.0, refundLate, 0.01)
    }

    @Test
    fun `filter and sort rides respects price filter and sort order`() {
        val driver = UserProfile("u1", "Alex", "Morgan", "a@b.com", "+1", "SF", rating = 4.9)
        val vehicle = Vehicle("v1", "u1", "Toyota", "Camry", 2023, "Silver", "8XYZ123", CarType.SEDAN)
        val sf = LocationPoint("Downtown", "Market St", "San Francisco", 37.77, -122.41)
        val la = LocationPoint("Union", "Alameda St", "Los Angeles", 34.05, -118.24)
        val r1 = Ride("1", driver, vehicle, sf, la, emptyList(), "Jun 15", "09:00", "14:00", "5h", 610, 55.0, 4, 3)
        val r2 = Ride("2", driver, vehicle, sf, la, emptyList(), "Jun 15", "07:00", "12:00", "5h", 610, 32.0, 4, 2)

        val sorted = FilterAndSortRidesUseCase(
            listOf(r1, r2),
            SearchQuery(sortOption = SortOption.CHEAPEST, filter = SearchFilter(maxPrice = 60.0))
        )
        assertEquals(2, sorted.size)
        assertEquals("2", sorted.first().id)
        assertTrue(sorted.first().pricePerSeat < sorted.last().pricePerSeat)
    }
}
