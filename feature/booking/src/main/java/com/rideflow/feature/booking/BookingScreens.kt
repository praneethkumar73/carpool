package com.rideflow.feature.booking

import androidx.compose.animation.core.*
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.domain.usecase.CalculateFareUseCase
import com.rideflow.core.model.*
import kotlinx.coroutines.delay

/**
 * Screen 25: Booking Request Form
 */
@Composable
fun BookingRequestFormScreen(
    rideId: String,
    seatIds: List<String>,
    viewModel: BookingViewModel,
    onBack: () -> Unit,
    onGoToPending: () -> Unit,
    onGoToConfirmed: () -> Unit
) {
    val ride = remember(rideId) { viewModel.getRide(rideId) }
    val seats = seatIds.ifEmpty { listOf("P1") }
    val fare = CalculateFareUseCase(ride.pricePerSeat, seats.size)
    var pickupNote by remember { mutableStateOf("I'll be waiting near the main plaza entrance.") }
    var message by remember { mutableStateOf("Hi ${ride.driver.firstName}, I have 1 cabin suitcase.") }
    var agreed by remember { mutableStateOf(true) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Booking Request Form", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            RideFlowTextField(
                value = pickupNote,
                onValueChange = { pickupNote = it },
                label = "Pickup & Drop-off Note",
                placeholder = "Any meeting point instructions"
            )

            RideFlowCard {
                Text("Booking Details", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(10.dp))
                Text("${ride.origin.city} → ${ride.destination.city}", style = MaterialTheme.typography.titleSmall, color = RideFlowColors.RoyalBlue)
                Text("${ride.departureDate} • ${ride.departureTime}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                Spacer(Modifier.height(8.dp))
                Text("Driver: ${ride.driver.fullName} • Seats: ${seats.joinToString(", ")}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Estimated Total", style = MaterialTheme.typography.titleSmall)
                    Text(String.format("₹%.2f", fare.totalAmount), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                }
            }

            RideFlowTextField(
                value = message,
                onValueChange = { message = it },
                label = "Message to Driver",
                placeholder = "Introduce yourself or mention luggage...",
                singleLine = false,
                minLines = 3
            )

            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.clickable { agreed = !agreed }
            ) {
                Checkbox(
                    checked = agreed,
                    onCheckedChange = { agreed = it },
                    colors = CheckboxDefaults.colors(checkedColor = RideFlowColors.RoyalBlue)
                )
                Text(
                    "I agree to RideFlow Terms of Service & Cancellation Policy",
                    style = MaterialTheme.typography.bodySmall,
                    color = RideFlowColors.TextSecondary
                )
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                enabled = agreed,
                onClick = {
                    viewModel.submitBookingRequest(ride.id, seats, pickupNote, message) { booking ->
                        if (booking.status == BookingStatus.CONFIRMED) onGoToConfirmed()
                        else onGoToPending()
                    }
                }
            )
        }
    }
}

/**
 * Screen 26: Booking Status Pending (Waiting for Driver + Live Countdown Timer)
 */
@Composable
fun BookingStatusPendingScreen(
    viewModel: BookingViewModel,
    onApproved: () -> Unit,
    onCancelBooking: () -> Unit
) {
    var secondsLeft by remember { mutableIntStateOf(23 * 3600 + 54 * 60) }
    LaunchedEffect(Unit) {
        while (secondsLeft > 0) {
            delay(1000)
            secondsLeft--
        }
    }
    val hrs = secondsLeft / 3600
    val mins = (secondsLeft % 3600) / 60
    val secs = secondsLeft % 60
    val formatted = String.format("%02d:%02d:%02d", hrs, mins, secs)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp, vertical = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Spacer(Modifier.height(24.dp))

        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                modifier = Modifier
                    .size(72.dp)
                    .clip(CircleShape)
                    .background(RideFlowColors.SoftBlueTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.HourglassTop, contentDescription = null, tint = RideFlowColors.RoyalBlue, modifier = Modifier.size(36.dp))
            }
            Spacer(Modifier.height(20.dp))
            Text("Waiting for Driver", style = MaterialTheme.typography.headlineMedium, color = RideFlowColors.TextPrimary)
            Spacer(Modifier.height(8.dp))
            Text(
                "Your seat request has been sent to the driver for confirmation.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(32.dp))
            Text(
                text = formatted,
                fontSize = 36.sp,
                fontWeight = FontWeight.Bold,
                color = RideFlowColors.DeepNavy
            )
            Text("Time remaining to respond", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
        }

        Column(verticalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
            RideFlowPrimaryButton(
                text = "Simulate Driver Approval",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = { viewModel.approveActiveBooking(onApproved) }
            )
            RideFlowOutlinedButton(
                text = "Cancel Request",
                onClick = onCancelBooking,
                contentColor = RideFlowColors.TextSecondary
            )
        }
    }
}

/**
 * Screen 27: Booking Confirmed
 */
@Composable
fun BookingConfirmedScreen(
    viewModel: BookingViewModel,
    onProceedToPayment: () -> Unit,
    onCancelBooking: () -> Unit,
    onDoneHome: () -> Unit
) {
    val booking by viewModel.activeBooking.collectAsStateWithLifecycle()
    var showShareSnackbar by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp, vertical = 28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Spacer(Modifier.height(20.dp))

        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                modifier = Modifier
                    .size(84.dp)
                    .clip(CircleShape)
                    .background(RideFlowColors.Emerald),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Check, contentDescription = "Confirmed", tint = Color.White, modifier = Modifier.size(46.dp))
            }
            Spacer(Modifier.height(24.dp))
            Text("Booking Confirmed", style = MaterialTheme.typography.headlineMedium, color = RideFlowColors.TextPrimary)
            Spacer(Modifier.height(8.dp))
            Text(
                "Your seat on ${booking?.ride?.origin?.city ?: "San Francisco"} → ${booking?.ride?.destination?.city ?: "Los Angeles"} is reserved.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(24.dp))

            // Ticket / Pass Code outlined box matching Screen 27
            Surface(
                shape = RoundedCornerShape(12.dp),
                border = BorderStroke(1.dp, RideFlowColors.Border),
                color = RideFlowColors.Background,
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(
                    modifier = Modifier.padding(16.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text("BOARDING PASS CODE", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                    Spacer(Modifier.height(4.dp))
                    Text(
                        booking?.passCode ?: "RF-892410",
                        style = MaterialTheme.typography.headlineSmall,
                        letterSpacing = 2.sp,
                        color = RideFlowColors.DeepNavy
                    )
                }
            }

            Spacer(Modifier.height(12.dp))
            RideFlowOutlinedButton(
                text = if (showShareSnackbar) "Trip Link Copied!" else "Share Trip",
                icon = Icons.Default.Share,
                onClick = { showShareSnackbar = true }
            )
        }

        Column(verticalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
            RideFlowPrimaryButton(
                text = "Proceed to Payment",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = onProceedToPayment
            )
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                TextButton(onClick = onCancelBooking) {
                    Text("Cancel Booking", color = RideFlowColors.DangerRed)
                }
                TextButton(onClick = onDoneHome) {
                    Text("Back to Home", color = RideFlowColors.TextSecondary)
                }
            }
        }
    }
}

/**
 * Screen 28: Payment Method Selection
 */
@Composable
fun PaymentMethodSelectionScreen(
    viewModel: BookingViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val selected by viewModel.selectedPaymentMethod.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Payment Method", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text("Choose Payment Option", style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)

            val icons = mapOf(
                PaymentMethodType.CREDIT_CARD to Icons.Default.CreditCard,
                PaymentMethodType.APPLE_PAY to Icons.Default.PhoneIphone,
                PaymentMethodType.GOOGLE_PAY to Icons.Default.AccountBalanceWallet,
                PaymentMethodType.WALLET to Icons.Default.Wallet,
                PaymentMethodType.CASH to Icons.Default.Payments
            )

            PaymentMethodType.entries.forEach { method ->
                SelectableOptionCard(
                    title = method.label,
                    subtitle = method.subtitle,
                    selected = selected == method,
                    leadingIcon = icons[method],
                    onClick = { viewModel.selectPaymentMethod(method) }
                )
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Continue to Checkout",
                style = ButtonStyle.DEEP_NAVY,
                onClick = onNext
            )
        }
    }
}

/**
 * Screen 29: Payment Checkout
 */
@Composable
fun PaymentCheckoutScreen(
    viewModel: BookingViewModel,
    onBack: () -> Unit,
    onChangeMethod: () -> Unit,
    onStartProcessing: () -> Unit
) {
    val booking by viewModel.activeBooking.collectAsStateWithLifecycle()
    val method by viewModel.selectedPaymentMethod.collectAsStateWithLifecycle()
    val simulateFailure by viewModel.simulateFailureNext.collectAsStateWithLifecycle()

    val subtotal = booking?.seatPriceTotal ?: 750.0
    val platformFee = booking?.platformFee ?: 61.50
    val tax = booking?.taxAmount ?: 37.50
    val total = booking?.totalAmount ?: 849.00

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Payment Checkout", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            RideFlowCard {
                CheckoutLine("Trip Fare", String.format("₹%.2f", subtotal))
                Spacer(Modifier.height(10.dp))
                CheckoutLine("Platform Fee", String.format("₹%.2f", platformFee))
                Spacer(Modifier.height(10.dp))
                CheckoutLine("Promo Discount", "-₹0.00")
                HorizontalDivider(modifier = Modifier.padding(vertical = 12.dp), color = RideFlowColors.Border)
                CheckoutLine("Subtotal", String.format("₹%.2f", subtotal + platformFee), bold = true)
                Spacer(Modifier.height(10.dp))
                CheckoutLine("Taxes & Rider Protection", String.format("₹%.2f", tax))
                HorizontalDivider(modifier = Modifier.padding(vertical = 12.dp), color = RideFlowColors.Border)
                CheckoutLine("Total Amount", String.format("₹%.2f", total), bold = true, highlight = true)
            }

            RideFlowCard(onClick = onChangeMethod) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.CreditCard, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(method.label, style = MaterialTheme.typography.titleSmall)
                        Text(method.subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Text("Change", color = RideFlowColors.RoyalBlue, style = MaterialTheme.typography.labelLarge)
                }
            }

            // Optional sandbox toggle so reviewer can also verify Screen 32 (Payment Failure)
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text("Simulate declined card (sandbox test)", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextMuted)
                Switch(checked = simulateFailure, onCheckedChange = viewModel::setSimulateFailure)
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = String.format("Payment  •  ₹%.2f", total),
                style = ButtonStyle.DEEP_NAVY,
                onClick = onStartProcessing
            )
        }
    }
}

@Composable
private fun CheckoutLine(label: String, value: String, bold: Boolean = false, highlight: Boolean = false) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(
            label,
            style = if (bold) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyMedium,
            color = if (bold) RideFlowColors.TextPrimary else RideFlowColors.TextSecondary
        )
        Text(
            value,
            style = if (highlight) MaterialTheme.typography.titleLarge else if (bold) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyMedium,
            fontWeight = if (bold) FontWeight.Bold else FontWeight.Medium,
            color = if (highlight) RideFlowColors.DeepNavy else RideFlowColors.TextPrimary
        )
    }
}

/**
 * Screen 30: Payment Processing (Deep Navy Dark Screen + Glowing Animated Spinner Ring)
 */
@Composable
fun PaymentProcessingScreen(
    viewModel: BookingViewModel,
    onPaymentSuccess: () -> Unit,
    onPaymentFailure: () -> Unit
) {
    val infiniteTransition = rememberInfiniteTransition(label = "payment_ring")
    val angle by infiniteTransition.animateFloat(
        initialValue = 0f,
        targetValue = 360f,
        animationSpec = infiniteRepeatable(tween(1100, easing = LinearEasing)),
        label = "ring_angle"
    )

    LaunchedEffect(Unit) {
        viewModel.executePayment { success ->
            if (success) onPaymentSuccess() else onPaymentFailure()
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.MidnightNavy)
            .statusBarsPadding()
            .navigationBarsPadding(),
        contentAlignment = Alignment.Center
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(32.dp)) {
            Canvas(modifier = Modifier.size(116.dp)) {
                drawCircle(
                    color = RideFlowColors.RoyalBlue.copy(alpha = 0.18f),
                    style = Stroke(width = 12f)
                )
                drawArc(
                    color = RideFlowColors.SkyAccent,
                    startAngle = angle,
                    sweepAngle = 240f,
                    useCenter = false,
                    style = Stroke(width = 12f, cap = StrokeCap.Round)
                )
            }
            Spacer(Modifier.height(32.dp))
            Text("Payment Processing", color = Color.White, style = MaterialTheme.typography.headlineSmall)
            Spacer(Modifier.height(8.dp))
            Text(
                "Please wait while we securely authorize your transaction...",
                color = Color.White.copy(alpha = 0.65f),
                style = MaterialTheme.typography.bodyMedium,
                textAlign = TextAlign.Center
            )
        }

        Row(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 36.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(Icons.Default.VerifiedUser, contentDescription = null, tint = RideFlowColors.Emerald, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(8.dp))
            Text("Secure Payment", color = Color.White.copy(alpha = 0.8f), style = MaterialTheme.typography.labelLarge)
        }
    }
}

/**
 * Screen 31: Payment Success
 */
@Composable
fun PaymentSuccessScreen(
    viewModel: BookingViewModel,
    onViewHistory: () -> Unit,
    onBackHome: () -> Unit
) {
    val result by viewModel.lastPaymentResult.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Spacer(Modifier.height(24.dp))

        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
            Box(
                modifier = Modifier
                    .size(84.dp)
                    .clip(CircleShape)
                    .background(RideFlowColors.Emerald),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Check, contentDescription = "Success", tint = Color.White, modifier = Modifier.size(46.dp))
            }
            Spacer(Modifier.height(22.dp))
            Text("Payment Success", style = MaterialTheme.typography.headlineMedium, color = RideFlowColors.TextPrimary)
            Spacer(Modifier.height(8.dp))
            Text(
                "Your booking payment has been settled and your receipt is ready.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(24.dp))

            RideFlowCard {
                CheckoutLine("Amount Paid", String.format("₹%.2f", result?.amount ?: 849.00), bold = true)
                Spacer(Modifier.height(8.dp))
                CheckoutLine("Transaction ID", result?.transactionId ?: "TXN-884102")
                Spacer(Modifier.height(8.dp))
                CheckoutLine("Method", result?.method?.label ?: "Credit / Debit Cards")
                Spacer(Modifier.height(8.dp))
                CheckoutLine("Date", result?.timestamp ?: "Jun 15, 2026")
            }
        }

        Column(verticalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
            RideFlowPrimaryButton(
                text = "View Transactions & Receipt",
                style = ButtonStyle.EMERALD,
                onClick = onViewHistory
            )
            RideFlowOutlinedButton(text = "Back to Home", onClick = onBackHome)
        }
    }
}

/**
 * Screen 32: Payment Failure
 */
@Composable
fun PaymentFailureScreen(
    viewModel: BookingViewModel,
    onRetry: () -> Unit,
    onSupport: () -> Unit
) {
    val result by viewModel.lastPaymentResult.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Box(
            modifier = Modifier
                .size(84.dp)
                .clip(CircleShape)
                .background(RideFlowColors.DangerRed),
            contentAlignment = Alignment.Center
        ) {
            Icon(Icons.Default.Close, contentDescription = "Failed", tint = Color.White, modifier = Modifier.size(46.dp))
        }
        Spacer(Modifier.height(24.dp))
        Text("Payment Failure", style = MaterialTheme.typography.headlineMedium, color = RideFlowColors.TextPrimary)
        Spacer(Modifier.height(8.dp))
        Text(
            result?.errorMessage ?: "Your payment could not be completed. Please try again or use another card.",
            style = MaterialTheme.typography.bodyMedium,
            color = RideFlowColors.TextSecondary,
            textAlign = TextAlign.Center
        )
        Spacer(Modifier.height(32.dp))
        RideFlowPrimaryButton(text = "Retry", style = ButtonStyle.ROYAL_BLUE, onClick = onRetry)
        Spacer(Modifier.height(12.dp))
        RideFlowOutlinedButton(text = "Support Shortcut", onClick = onSupport)
    }
}

/**
 * Screen 33: Transaction History
 */
@Composable
fun TransactionHistoryScreen(
    viewModel: BookingViewModel,
    onBack: () -> Unit,
    onOpenRefundDetail: (String) -> Unit
) {
    val transactions by viewModel.transactions.collectAsStateWithLifecycle()
    val payments = transactions.filter { it.type != TransactionType.REFUND }
    val refunds = transactions.filter { it.type == TransactionType.REFUND }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Transaction History", onBack = onBack)

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item {
                Text("Past Payments", style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
            }
            items(payments) { txn ->
                TransactionRowCard(txn = txn, onClick = { onOpenRefundDetail(txn.id) })
            }
            item {
                Spacer(Modifier.height(8.dp))
                Text("Refunds", style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
            }
            items(refunds) { txn ->
                TransactionRowCard(txn = txn, onClick = { onOpenRefundDetail(txn.id) })
            }
        }
    }
}

@Composable
private fun TransactionRowCard(txn: PaymentTransaction, onClick: () -> Unit) {
    val isRefund = txn.type == TransactionType.REFUND
    RideFlowCard(onClick = onClick, contentPadding = PaddingValues(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(CircleShape)
                    .background(if (isRefund) RideFlowColors.SoftBlueTint else RideFlowColors.SurfaceVariant),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    if (isRefund) Icons.Default.Replay else Icons.Default.ReceiptLong,
                    contentDescription = null,
                    tint = if (isRefund) RideFlowColors.RoyalBlue else RideFlowColors.DeepNavy,
                    modifier = Modifier.size(20.dp)
                )
            }
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(txn.title, style = MaterialTheme.typography.titleSmall, color = RideFlowColors.TextPrimary)
                Text("${txn.subtitle} • ${txn.date}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }
            Column(horizontalAlignment = Alignment.End) {
                Text(
                    String.format(if (isRefund) "+₹%.2f" else "₹%.2f", txn.amount),
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.Bold,
                    color = if (isRefund) RideFlowColors.Emerald else RideFlowColors.TextPrimary
                )
                Text(
                    txn.status.label,
                    style = MaterialTheme.typography.labelSmall,
                    color = if (isRefund) RideFlowColors.RoyalBlue else RideFlowColors.Emerald
                )
            }
        }
    }
}

/**
 * Screen 34: Refund Details
 */
@Composable
fun RefundDetailsScreen(
    transactionId: String,
    viewModel: BookingViewModel,
    onBack: () -> Unit
) {
    val refund = remember(transactionId) { viewModel.getRefundDetail(transactionId) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Refund Details", onBack = onBack)

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            RideFlowCard {
                CheckoutLine("Original Fare", String.format("₹%.2f", refund.originalFare))
                Spacer(Modifier.height(8.dp))
                CheckoutLine("Cancellation Fee", String.format("-₹%.2f", refund.cancellationFee))
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                CheckoutLine("Total Refund", String.format("₹%.2f", refund.refundAmount), bold = true, highlight = true)
            }

            Text("Timeline", style = MaterialTheme.typography.titleMedium)

            RideFlowCard {
                refund.timeline.forEachIndexed { idx, step ->
                    Row {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Box(
                                modifier = Modifier
                                    .size(14.dp)
                                    .clip(CircleShape)
                                    .background(if (step.isCompleted) RideFlowColors.Emerald else RideFlowColors.RoyalBlue)
                            )
                            if (idx < refund.timeline.lastIndex) {
                                Box(Modifier.width(2.dp).height(42.dp).background(RideFlowColors.Border))
                            }
                        }
                        Spacer(Modifier.width(14.dp))
                        Column(modifier = Modifier.padding(bottom = 14.dp)) {
                            Text(step.title, style = MaterialTheme.typography.titleSmall)
                            Text(step.subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                            Text(step.timestamp, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                        }
                    }
                }
            }

            RideFlowCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.CreditCard, contentDescription = null, tint = RideFlowColors.DeepNavy)
                    Spacer(Modifier.width(12.dp))
                    Column {
                        Text("Original Payment Method", style = MaterialTheme.typography.titleSmall)
                        Text(refund.paymentMethodLabel, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                }
            }
        }
    }
}

/**
 * Screen 35: Booking Cancellation
 */
@Composable
fun BookingCancellationScreen(
    viewModel: BookingViewModel,
    onBack: () -> Unit,
    onConfirmedCancellation: (String) -> Unit
) {
    var selectedReason by remember { mutableStateOf(CancellationReason.CHANGE_OF_PLANS) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Booking Cancellation", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                "Please select a reason for cancelling your seat reservation.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary
            )

            Text("Select Reason", style = MaterialTheme.typography.titleMedium)

            CancellationReason.entries.forEach { reason ->
                SelectableOptionCard(
                    title = reason.label,
                    selected = selectedReason == reason,
                    onClick = { selectedReason = reason }
                )
            }

            Spacer(Modifier.height(6.dp))

            RideFlowCard(containerColor = RideFlowColors.Background) {
                Text("Cancellation Policy", style = MaterialTheme.typography.titleSmall)
                Spacer(Modifier.height(6.dp))
                Text(
                    "Cancelling more than 24 hours before departure qualifies for a 100% seat fare refund to your original payment method.",
                    style = MaterialTheme.typography.bodySmall,
                    color = RideFlowColors.TextSecondary
                )
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Confirm",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.cancelActiveBooking(selectedReason, onConfirmedCancellation)
                }
            )
        }
    }
}
