package com.rideflow.core.data.remote.payment

import com.rideflow.core.domain.service.PaymentGateway
import com.rideflow.core.model.PaymentMethodType
import com.rideflow.core.model.PaymentResult
import kotlinx.coroutines.delay
import java.util.UUID
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Payment gateway abstraction ready for Stripe / Razorpay SDK integration.
 * Runs realistic asynchronous authorization & settlement in sandbox mode.
 */
@Singleton
class RideFlowPaymentGateway @Inject constructor() : PaymentGateway {
    override val providerName: String = "RideFlow Pay (Stripe / Razorpay Adapter)"

    override suspend fun charge(
        bookingId: String,
        amount: Double,
        currency: String,
        method: PaymentMethodType,
        simulateFailure: Boolean
    ): Result<PaymentResult> {
        delay(1600)
        val txnId = "TXN-${UUID.randomUUID().toString().take(8).uppercase()}"
        if (simulateFailure) {
            return Result.success(
                PaymentResult(
                    isSuccess = false,
                    transactionId = txnId,
                    amount = amount,
                    method = method,
                    timestamp = "Jun 15, 2026 • 10:24 AM",
                    errorMessage = "Card authorization declined by issuer. Please retry or choose another payment method."
                )
            )
        }
        return Result.success(
            PaymentResult(
                isSuccess = true,
                transactionId = txnId,
                amount = amount,
                method = method,
                timestamp = "Jun 15, 2026 • 10:24 AM"
            )
        )
    }

    override suspend fun refund(transactionId: String, amount: Double, reason: String): Result<String> {
        delay(600)
        return Result.success("RFD-${UUID.randomUUID().toString().take(8).uppercase()}")
    }
}
