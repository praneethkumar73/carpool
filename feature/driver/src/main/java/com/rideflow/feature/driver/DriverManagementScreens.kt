package com.rideflow.feature.driver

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
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.BookingStatus

/**
 * Screen 36: Driver Dashboard
 * Deep navy header, elevated Earnings card with +14.5% pill & area chart, Active Rides metric cards, Upcoming Rides & management shortcuts.
 */
@Composable
fun DriverDashboardScreen(
    viewModel: DriverViewModel,
    onSwitchToPassenger: () -> Unit,
    onOpenNotifications: () -> Unit,
    onOpenBookingRequests: () -> Unit,
    onOpenPassengerList: () -> Unit,
    onOpenEditRide: (String) -> Unit,
    onOpenCancelRide: (String) -> Unit,
    onOpenActiveTrip: (String) -> Unit,
    onNavigateTab: (BottomNavTab) -> Unit
) {
    val earnings by viewModel.earnings.collectAsStateWithLifecycle()
    val rides by viewModel.rides.collectAsStateWithLifecycle()
    val myRide = rides.firstOrNull()

    Scaffold(
        containerColor = RideFlowColors.Background,
        bottomBar = {
            RideFlowBottomBar(
                selectedTab = BottomNavTab.HOME,
                onSelectTab = onNavigateTab,
                useNavyFab = true
            )
        }
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding),
            contentPadding = PaddingValues(bottom = 24.dp)
        ) {
            // Deep navy header + elevated Earnings Chart card matching Screen 36
            item {
                Box(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(bottomStart = 24.dp, bottomEnd = 24.dp))
                            .background(RideFlowColors.MidnightNavy)
                            .statusBarsPadding()
                            .padding(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 92.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text("Earnings", color = Color.White, style = MaterialTheme.typography.headlineSmall)
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Surface(
                                    onClick = onSwitchToPassenger,
                                    shape = RoundedCornerShape(50),
                                    color = Color.White.copy(alpha = 0.14f)
                                ) {
                                    Text(
                                        "Passenger Mode",
                                        color = Color.White,
                                        style = MaterialTheme.typography.labelSmall,
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp)
                                    )
                                }
                                IconButton(onClick = onOpenNotifications) {
                                    Icon(Icons.Default.NotificationsNone, contentDescription = "Notifications", tint = Color.White)
                                }
                            }
                        }
                    }

                    // Elevated Earnings chart card overlapping header
                    RideFlowCard(
                        modifier = Modifier
                            .padding(horizontal = 20.dp)
                            .padding(top = 84.dp),
                        contentPadding = PaddingValues(18.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column {
                                Text("Total Earnings", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
                                Text(
                                    String.format("₹%,.2f", earnings.totalEarnings),
                                    style = MaterialTheme.typography.displaySmall,
                                    color = RideFlowColors.TextPrimary
                                )
                            }
                            StatusPill(
                                text = "+${earnings.growthPercent}%",
                                backgroundColor = RideFlowColors.EmeraldTint,
                                contentColor = RideFlowColors.Emerald
                            )
                        }
                        Spacer(Modifier.height(16.dp))
                        EarningsAreaChart(points = earnings.chartPoints)
                    }
                }
                Spacer(Modifier.height(18.dp))
            }

            // Active Rides 2-column metric cards matching Screen 36
            item {
                Text(
                    "Active Rides",
                    style = MaterialTheme.typography.titleLarge,
                    modifier = Modifier.padding(horizontal = 20.dp)
                )
                Spacer(Modifier.height(10.dp))
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    RideFlowCard(modifier = Modifier.weight(1f), onClick = onOpenBookingRequests) {
                        Text("Requests", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
                        Spacer(Modifier.height(4.dp))
                        Text("${earnings.pendingRequestsCount} Pending", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.RoyalBlue)
                        Spacer(Modifier.height(10.dp))
                        LinearProgressIndicator(
                            progress = { 0.72f },
                            modifier = Modifier.fillMaxWidth().height(6.dp).clip(CircleShape),
                            color = RideFlowColors.RoyalBlue,
                            trackColor = RideFlowColors.SoftBlueTint
                        )
                    }
                    RideFlowCard(modifier = Modifier.weight(1f), onClick = onOpenPassengerList) {
                        Text("Booked Seats", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
                        Spacer(Modifier.height(4.dp))
                        Text("${earnings.activeRidesCount} Active", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.Emerald)
                        Spacer(Modifier.height(10.dp))
                        LinearProgressIndicator(
                            progress = { 0.85f },
                            modifier = Modifier.fillMaxWidth().height(6.dp).clip(CircleShape),
                            color = RideFlowColors.Emerald,
                            trackColor = RideFlowColors.EmeraldTint
                        )
                    }
                }
                Spacer(Modifier.height(18.dp))
            }

            // Upcoming Ride & Quick Management Actions
            item {
                Text(
                    "Upcoming Rides & Rating",
                    style = MaterialTheme.typography.titleLarge,
                    modifier = Modifier.padding(horizontal = 20.dp)
                )
                Spacer(Modifier.height(10.dp))

                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    RideFlowCard(modifier = Modifier.weight(1f)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Default.Star, contentDescription = null, tint = RideFlowColors.Amber)
                            Spacer(Modifier.width(6.dp))
                            Text("${earnings.averageRating}", style = MaterialTheme.typography.headlineSmall)
                        }
                        Text("Driver Rating", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    RideFlowCard(modifier = Modifier.weight(1f)) {
                        Text("${earnings.upcomingRidesCount}", style = MaterialTheme.typography.headlineSmall, color = RideFlowColors.DeepNavy)
                        Text("Upcoming Trips", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                }
                Spacer(Modifier.height(16.dp))
            }

            // Current Manageable Ride Card
            if (myRide != null) {
                item {
                    Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                        RideFlowCard {
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text("${myRide.origin.city} → ${myRide.destination.city}", style = MaterialTheme.typography.titleMedium)
                                StatusPill("Live", RideFlowColors.EmeraldTint, RideFlowColors.Emerald)
                            }
                            Spacer(Modifier.height(4.dp))
                            Text("${myRide.departureDate} • ${myRide.departureTime} • ₹${myRide.pricePerSeat.toInt()}/seat", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                            Spacer(Modifier.height(14.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                RideFlowPrimaryButton(
                                    text = "Start Live Trip",
                                    style = ButtonStyle.ROYAL_BLUE,
                                    onClick = { onOpenActiveTrip(myRide.id) },
                                    modifier = Modifier.weight(1f)
                                )
                            }
                            Spacer(Modifier.height(10.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                RideFlowOutlinedButton("Edit Ride", { onOpenEditRide(myRide.id) }, modifier = Modifier.weight(1f))
                                RideFlowOutlinedButton("Cancel", { onOpenCancelRide(myRide.id) }, contentColor = RideFlowColors.DangerRed, modifier = Modifier.weight(1f))
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * Screen 44: Booking Requests Management
 */
@Composable
fun BookingRequestsScreen(
    viewModel: DriverViewModel,
    onBack: () -> Unit
) {
    val bookings by viewModel.bookings.collectAsStateWithLifecycle()
    val firstPending = bookings.firstOrNull { it.status == BookingStatus.PENDING }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Booking Requests", onBack = onBack)

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Text("Incoming Requests", style = MaterialTheme.typography.titleMedium)
            }
            items(bookings) { bk ->
                val (pillBg, pillFg) = when (bk.status) {
                    BookingStatus.CONFIRMED, BookingStatus.PAID -> RideFlowColors.EmeraldTint to RideFlowColors.Emerald
                    BookingStatus.DECLINED, BookingStatus.CANCELLED -> RideFlowColors.DangerRedTint to RideFlowColors.DangerRed
                    else -> RideFlowColors.AmberTint to RideFlowColors.Amber
                }
                RideFlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        UserAvatarBadge(initials = bk.passengerName.take(2), size = 44.dp, isVerified = true)
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text(bk.passengerName, style = MaterialTheme.typography.titleMedium)
                            Text("Seats: ${bk.seatIds.joinToString()} • ${bk.pickupNote}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                        StatusPill(bk.status.label, pillBg, pillFg)
                    }
                    if (bk.status == BookingStatus.PENDING) {
                        Spacer(Modifier.height(12.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            RideFlowPrimaryButton("Accept", { viewModel.approveBooking(bk.id) }, style = ButtonStyle.EMERALD, modifier = Modifier.weight(1f))
                            RideFlowPrimaryButton("Decline", { viewModel.declineBooking(bk.id) }, style = ButtonStyle.DANGER_RED, modifier = Modifier.weight(1f))
                        }
                    }
                }
            }
        }

        if (firstPending != null) {
            Row(
                modifier = Modifier.fillMaxWidth().background(RideFlowColors.Surface).padding(horizontal = 20.dp, vertical = 14.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                RideFlowPrimaryButton("Accept", { viewModel.approveBooking(firstPending.id) }, style = ButtonStyle.EMERALD, modifier = Modifier.weight(1f))
                RideFlowPrimaryButton("Decline", { viewModel.declineBooking(firstPending.id) }, style = ButtonStyle.DANGER_RED, modifier = Modifier.weight(1f))
            }
        }
    }
}

/**
 * Screen 45: Passenger List
 */
@Composable
fun PassengerListScreen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onOpenChat: (String) -> Unit
) {
    val bookings by viewModel.bookings.collectAsStateWithLifecycle()
    val activePassengers = bookings.filter { it.status == BookingStatus.CONFIRMED || it.status == BookingStatus.PAID || it.status == BookingStatus.PENDING }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Passenger List", onBack = onBack)

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item { Text("Active Riders", style = MaterialTheme.typography.titleMedium) }
            items(activePassengers) { bk ->
                RideFlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        UserAvatarBadge(initials = bk.passengerName.take(2), size = 44.dp, isVerified = true)
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text(bk.passengerName, style = MaterialTheme.typography.titleMedium)
                            Text("Seat ${bk.seatIds.joinToString()} • ${bk.pickupNote}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                        IconButton(onClick = { viewModel.contactPassenger(bk.passengerId, bk.passengerName, onOpenChat) }) {
                            Icon(Icons.Default.ChatBubbleOutline, contentDescription = "Message", tint = RideFlowColors.RoyalBlue)
                        }
                        IconButton(onClick = {}) {
                            Icon(Icons.Default.Phone, contentDescription = "Call", tint = RideFlowColors.RoyalBlue)
                        }
                    }
                }
            }
        }

        Row(
            modifier = Modifier.fillMaxWidth().background(RideFlowColors.Surface).padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            RideFlowOutlinedButton("Call", onClick = {}, icon = Icons.Default.Phone, modifier = Modifier.weight(1f))
            RideFlowPrimaryButton(
                text = "Contact",
                style = ButtonStyle.ROYAL_BLUE,
                icon = Icons.Default.Chat,
                onClick = {
                    val first = activePassengers.firstOrNull()
                    if (first != null) viewModel.contactPassenger(first.passengerId, first.passengerName, onOpenChat)
                },
                modifier = Modifier.weight(1f)
            )
        }
    }
}

/**
 * Screen 46: Edit Ride Details
 */
@Composable
fun EditRideDetailsScreen(
    rideId: String,
    viewModel: DriverViewModel,
    onBack: () -> Unit
) {
    val rides by viewModel.rides.collectAsStateWithLifecycle()
    val ride = rides.find { it.id == rideId } ?: rides.first()
    var date by remember { mutableStateOf(ride.departureDate) }
    var time by remember { mutableStateOf(ride.departureTime) }
    var price by remember { mutableStateOf(ride.pricePerSeat.toInt().toString()) }
    var instant by remember { mutableStateOf(ride.bookingMode == com.rideflow.core.model.BookingMode.INSTANT) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Edit Ride Details", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            RideFlowTextField(date, { date = it }, "Departure Date", leadingIcon = Icons.Default.CalendarToday)
            RideFlowTextField(time, { time = it }, "Departure Time", leadingIcon = Icons.Default.Schedule)
            RideFlowTextField(price, { price = it }, "Price per Seat (₹)", leadingIcon = Icons.Default.CurrencyRupee)
            RideFlowTextField("${ride.origin.city} → ${ride.destination.city}", {}, "Route", readOnly = true, leadingIcon = Icons.Default.Route)

            RideFlowCard {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Available Seats (${ride.availableSeats})", style = MaterialTheme.typography.titleSmall)
                        Text("Instant Booking enabled", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Switch(checked = instant, onCheckedChange = { instant = it })
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Save",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateRideDetails(
                        ride.copy(
                            departureDate = date,
                            departureTime = time,
                            pricePerSeat = price.toDoubleOrNull() ?: ride.pricePerSeat,
                            bookingMode = if (instant) com.rideflow.core.model.BookingMode.INSTANT else com.rideflow.core.model.BookingMode.MANUAL
                        ),
                        onSaved = onBack
                    )
                }
            )
        }
    }
}

/**
 * Screen 47: Cancel Ride Form
 */
@Composable
fun CancelRideFormScreen(
    rideId: String,
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onCancelled: () -> Unit
) {
    val reasons = listOf("Vehicle mechanical issue", "Unexpected schedule change", "Weather / road conditions", "Personal emergency")
    var selectedReason by remember { mutableStateOf(reasons.first()) }
    var message by remember { mutableStateOf("Sorry for the inconvenience. All booked seats will be refunded automatically.") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Cancel Ride", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            RideFlowCard(containerColor = RideFlowColors.DangerRedTint, borderColor = RideFlowColors.DangerRed.copy(alpha = 0.3f)) {
                Text(
                    "Cancelling this ride immediately notifies all confirmed passengers and issues 100% automatic refunds.",
                    style = MaterialTheme.typography.bodySmall,
                    color = RideFlowColors.DangerRed
                )
            }

            Text("Reason for Cancellation", style = MaterialTheme.typography.titleMedium)
            reasons.forEach { r ->
                SelectableOptionCard(title = r, selected = selectedReason == r, onClick = { selectedReason = r })
            }

            RideFlowTextField(
                value = message,
                onValueChange = { message = it },
                label = "Passenger Notification Message",
                singleLine = false,
                minLines = 3
            )
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Cancel Ride",
                style = ButtonStyle.DANGER_RED,
                onClick = { viewModel.cancelRide(rideId, selectedReason, message, onCancelled) }
            )
        }
    }
}

/**
 * Screen 48: Active Trip Map View
 */
@Composable
fun ActiveTripMapScreen(
    rideId: String,
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onCompleteTrip: () -> Unit,
    onOpenEmergency: () -> Unit
) {
    val rides by viewModel.rides.collectAsStateWithLifecycle()
    val activeRide = rides.find { it.id == rideId } ?: rides.firstOrNull()

    Box(modifier = Modifier.fillMaxSize()) {
        InteractiveRideMapCanvas(
            originLat = activeRide?.origin?.latitude ?: 37.7749,
            originLng = activeRide?.origin?.longitude ?: -122.4194,
            destLat = activeRide?.destination?.latitude ?: 34.0562,
            destLng = activeRide?.destination?.longitude ?: -118.2365,
            showRouteLine = true,
            showLiveNavMarker = true
        )

        // Top live ETA banner matching Screen 48
        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(16.dp),
            shape = RoundedCornerShape(14.dp),
            color = RideFlowColors.Surface,
            shadowElevation = 6.dp
        ) {
            Row(
                modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", modifier = Modifier.clickable(onClick = onBack))
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text("Los Angeles • Union Station", style = MaterialTheme.typography.titleMedium)
                    Text("24 min remaining • 18.4 km", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.Emerald)
                }
                Icon(Icons.Default.Navigation, contentDescription = null, tint = RideFlowColors.RoyalBlue)
            }
        }

        // Bottom Passenger Stops sheet + red circular emergency SOS button matching Screen 48
        Surface(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth(),
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
            color = RideFlowColors.Surface,
            shadowElevation = 12.dp
        ) {
            Column(modifier = Modifier.navigationBarsPadding().padding(20.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Passenger Stops", style = MaterialTheme.typography.titleLarge)
                        Text("Next Drop-off: Olivia Chen • Union Station", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Surface(
                        onClick = onOpenEmergency,
                        modifier = Modifier.size(48.dp),
                        shape = CircleShape,
                        color = RideFlowColors.DangerRed
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Icon(Icons.Default.Call, contentDescription = "SOS", tint = Color.White)
                        }
                    }
                }
                Spacer(Modifier.height(16.dp))
                RideFlowPrimaryButton(
                    text = "Arrive & Complete Trip",
                    style = ButtonStyle.DEEP_NAVY,
                    onClick = { viewModel.completeActiveTrip(rideId, onCompleteTrip) }
                )
            }
        }
    }
}

/**
 * Screen 49: Trip Completed
 */
@Composable
fun TripCompletedScreen(
    onLeaveReview: () -> Unit,
    onDone: () -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        // Top hero banner with car arrival graphic matching Screen 49
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(210.dp)
                .background(RideFlowColors.SoftBlueTint)
                .statusBarsPadding(),
            contentAlignment = Alignment.Center
        ) {
            VehicleShowcaseGraphic(modifier = Modifier.size(width = 230.dp, height = 130.dp))
        }

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier.size(28.dp).clip(CircleShape).background(RideFlowColors.Emerald),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Default.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                }
                Spacer(Modifier.width(10.dp))
                Column {
                    Text("Arrived", style = MaterialTheme.typography.labelLarge, color = RideFlowColors.Emerald)
                    Text("Union Station, Los Angeles", style = MaterialTheme.typography.headlineSmall)
                }
            }

            RideFlowCard {
                SummaryPair("Arrival Time", "02:32 PM")
                Spacer(Modifier.height(8.dp))
                SummaryPair("Total Distance", "615 km")
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                SummaryPair("Trip Earnings", "₹2,250.00", bold = true)
            }

            // Soft blue feedback banner matching Screen 49
            RideFlowCard(
                onClick = onLeaveReview,
                containerColor = RideFlowColors.SoftBlueTint,
                borderColor = RideFlowColors.SoftBlueBorder
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.RateReview, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text("Rate Your Co-Travelers", style = MaterialTheme.typography.titleSmall, color = RideFlowColors.RoyalBlueDark)
                        Text("Share feedback to help keep the RideFlow community trusted", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Icon(Icons.Default.ChevronRight, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(text = "Completed", style = ButtonStyle.DEEP_NAVY, onClick = onDone)
        }
    }
}

@Composable
private fun SummaryPair(label: String, value: String, bold: Boolean = false) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextSecondary)
        Text(
            value,
            style = if (bold) MaterialTheme.typography.titleLarge else MaterialTheme.typography.titleSmall,
            fontWeight = if (bold) FontWeight.Bold else FontWeight.SemiBold,
            color = RideFlowColors.TextPrimary
        )
    }
}
