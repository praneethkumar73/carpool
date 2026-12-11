package com.rideflow.feature.driver

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.*

/**
 * Screen 37: Publish Ride Step 1 (Departure, Intermediate Stop, Arrival)
 */
@Composable
fun PublishRideStep1Screen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val draft by viewModel.publishDraft.collectAsStateWithLifecycle()
    var departure by remember { mutableStateOf(draft.origin.city) }
    var stopover by remember { mutableStateOf(draft.intermediateStop) }
    var arrival by remember { mutableStateOf(draft.destination.city) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Publish Ride", subtitle = "Step 1 of 5 • Route", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            RideFlowTextField(
                value = departure,
                onValueChange = { departure = it },
                label = "Departure Location",
                placeholder = "City or pickup address",
                leadingIcon = Icons.Default.MyLocation
            )
            RideFlowTextField(
                value = stopover,
                onValueChange = { stopover = it },
                label = "Intermediate Stop (Optional)",
                placeholder = "Add a city along your route",
                leadingIcon = Icons.Default.AddLocationAlt
            )
            RideFlowTextField(
                value = arrival,
                onValueChange = { arrival = it },
                label = "Arrival Location",
                placeholder = "Destination city or station",
                leadingIcon = Icons.Default.LocationOn
            )

            RideFlowCard(containerColor = RideFlowColors.SoftBlueTint, borderColor = RideFlowColors.SoftBlueBorder) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Route, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(10.dp))
                    Text(
                        "Adding a stopover increases booking fill-rate by up to 40%.",
                        style = MaterialTheme.typography.bodySmall,
                        color = RideFlowColors.RoyalBlueDark
                    )
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateDraft {
                        it.copy(
                            origin = it.origin.copy(city = departure.ifBlank { "San Francisco" }),
                            intermediateStop = stopover,
                            destination = it.destination.copy(city = arrival.ifBlank { "Los Angeles" })
                        )
                    }
                    onNext()
                }
            )
        }
    }
}

/**
 * Screen 38: Publish Ride Step 2 (Date, Time, Recurring, Return Trip)
 */
@Composable
fun PublishRideStep2Screen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val draft by viewModel.publishDraft.collectAsStateWithLifecycle()
    var date by remember { mutableStateOf(draft.date) }
    var time by remember { mutableStateOf(draft.departureTime) }
    var recurring by remember { mutableStateOf(draft.isRecurring) }
    var returnTrip by remember { mutableStateOf(draft.returnTripAvailable) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Publish Ride", subtitle = "Step 2 of 5 • Schedule", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            RideFlowTextField(date, { date = it }, "Date", "Jun 18, 2026", leadingIcon = Icons.Default.CalendarToday)
            RideFlowTextField(time, { time = it }, "Departure Time", "08:30 AM", leadingIcon = Icons.Default.Schedule)

            Text("Recurring & Return Options", style = MaterialTheme.typography.titleMedium)

            RideFlowCard {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Repeat, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text("Recurring Trip", style = MaterialTheme.typography.titleSmall)
                        Text("Repeat weekly on the same day", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Switch(checked = recurring, onCheckedChange = { recurring = it })
                }
                HorizontalDivider(modifier = Modifier.padding(vertical = 12.dp), color = RideFlowColors.Border)
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.SwapHoriz, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text("Publish Return Trip", style = MaterialTheme.typography.titleSmall)
                        Text("Offer seats on your way back", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Switch(checked = returnTrip, onCheckedChange = { returnTrip = it })
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateDraft {
                        it.copy(date = date, departureTime = time, isRecurring = recurring, returnTripAvailable = returnTrip)
                    }
                    onNext()
                }
            )
        }
    }
}

/**
 * Screen 39: Publish Ride Step 3 (Seats Available + Pricing Suggestion Slider)
 */
@Composable
fun PublishRideStep3Screen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val draft by viewModel.publishDraft.collectAsStateWithLifecycle()
    var seats by remember { mutableIntStateOf(draft.seatsAvailable) }
    var price by remember { mutableFloatStateOf(draft.pricePerSeat.toFloat()) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Publish Ride", subtitle = "Step 3 of 5 • Seats & Price", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            Text("Seats Available", style = MaterialTheme.typography.titleMedium)

            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                (1..5).forEach { num ->
                    val active = num == seats
                    Surface(
                        onClick = { seats = num },
                        modifier = Modifier.weight(1f).height(54.dp),
                        shape = RoundedCornerShape(12.dp),
                        color = if (active) RideFlowColors.SoftBlueTint else RideFlowColors.Surface,
                        border = BorderStroke(if (active) 2.dp else 1.dp, if (active) RideFlowColors.RoyalBlue else RideFlowColors.Border)
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Text(
                                text = num.toString(),
                                style = MaterialTheme.typography.titleLarge,
                                color = if (active) RideFlowColors.RoyalBlue else RideFlowColors.TextPrimary
                            )
                        }
                    }
                }
            }

            Column {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Pricing Suggestion", style = MaterialTheme.typography.titleMedium)
                    Text("₹${price.toInt()} / seat", style = MaterialTheme.typography.headlineSmall, color = RideFlowColors.RoyalBlue)
                }
                Spacer(Modifier.height(10.dp))
                Slider(
                    value = price,
                    onValueChange = { price = it },
                    valueRange = 200f..2000f,
                    colors = SliderDefaults.colors(thumbColor = RideFlowColors.RoyalBlue, activeTrackColor = RideFlowColors.RoyalBlue)
                )
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Min ₹200", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                    Text("Recommended ₹650–₹850", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.Emerald, fontWeight = FontWeight.SemiBold)
                    Text("Max ₹2000", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                }
            }

            RideFlowCard(containerColor = RideFlowColors.SoftBlueTint, borderColor = RideFlowColors.SoftBlueBorder) {
                Text(
                    "Pricing within the recommended band helps fill seats 2.4× faster and covers fuel + tolls fairly.",
                    style = MaterialTheme.typography.bodySmall,
                    color = RideFlowColors.RoyalBlueDark
                )
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateDraft { it.copy(seatsAvailable = seats, pricePerSeat = price.toDouble()) }
                    onNext()
                }
            )
        }
    }
}

/**
 * Screen 40: Publish Ride Step 4 (Vehicle Selection & Passenger Preferences)
 */
@Composable
fun PublishRideStep4Screen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val draft by viewModel.publishDraft.collectAsStateWithLifecycle()
    val vehicles by viewModel.vehicles.collectAsStateWithLifecycle()
    var selectedVehicleId by remember { mutableStateOf(draft.selectedVehicleId) }
    var smoking by remember { mutableStateOf(draft.preferences.smokingAllowed) }
    var pets by remember { mutableStateOf(draft.preferences.petsAllowed) }
    var music by remember { mutableStateOf(draft.preferences.music) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Publish Ride", subtitle = "Step 4 of 5 • Vehicle & Preferences", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text("Vehicle Selection", style = MaterialTheme.typography.titleMedium)

            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(120.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(RideFlowColors.SurfaceVariant),
                contentAlignment = Alignment.Center
            ) {
                VehicleShowcaseGraphic(modifier = Modifier.size(width = 190.dp, height = 100.dp))
            }

            vehicles.forEach { vehicle ->
                SelectableOptionCard(
                    title = "${vehicle.displayName} (${vehicle.year})",
                    subtitle = "${vehicle.color} • ${vehicle.licensePlate}",
                    selected = selectedVehicleId == vehicle.id,
                    leadingIcon = Icons.Default.DirectionsCar,
                    onClick = { selectedVehicleId = vehicle.id }
                )
            }

            Spacer(Modifier.height(6.dp))
            Text("Passenger Preferences", style = MaterialTheme.typography.titleMedium)

            RideFlowCard {
                PreferenceToggleRow(Icons.Default.SmokingRooms, "Smoking Allowed", smoking) { smoking = it }
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                PreferenceToggleRow(Icons.Default.Pets, "Pets Allowed", pets) { pets = it }
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                PreferenceToggleRow(Icons.Default.MusicNote, "Music Onboard", music) { music = it }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateDraft {
                        it.copy(
                            selectedVehicleId = selectedVehicleId,
                            preferences = it.preferences.copy(smokingAllowed = smoking, petsAllowed = pets, music = music)
                        )
                    }
                    onNext()
                }
            )
        }
    }
}

@Composable
private fun PreferenceToggleRow(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, contentDescription = null, tint = RideFlowColors.RoyalBlue, modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(12.dp))
        Text(label, style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}

/**
 * Screen 41: Publish Ride Step 5 (Booking Preferences & Trip Note)
 */
@Composable
fun PublishRideStep5Screen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val draft by viewModel.publishDraft.collectAsStateWithLifecycle()
    var bookingMode by remember { mutableStateOf(draft.bookingMode) }
    var note by remember { mutableStateOf(draft.tripNote) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Publish Ride", subtitle = "Step 5 of 5 • Booking Rules", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text("Booking Preferences", style = MaterialTheme.typography.titleMedium)

            BookingMode.entries.forEach { mode ->
                SelectableOptionCard(
                    title = mode.label,
                    subtitle = mode.subtitle,
                    selected = bookingMode == mode,
                    leadingIcon = if (mode == BookingMode.INSTANT) Icons.Default.Bolt else Icons.Default.VerifiedUser,
                    onClick = { bookingMode = mode }
                )
            }

            Spacer(Modifier.height(6.dp))
            RideFlowTextField(
                value = note,
                onValueChange = { note = it },
                label = "Trip Note",
                placeholder = "Share pickup landmark, luggage notes, or rest stops...",
                singleLine = false,
                minLines = 4
            )
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateDraft { it.copy(bookingMode = bookingMode, tripNote = note) }
                    onNext()
                }
            )
        }
    }
}

/**
 * Screen 42: Ride Preview
 */
@Composable
fun RidePreviewScreen(
    viewModel: DriverViewModel,
    onBack: () -> Unit,
    onPublished: () -> Unit
) {
    val draft by viewModel.publishDraft.collectAsStateWithLifecycle()
    val vehicles by viewModel.vehicles.collectAsStateWithLifecycle()
    val selectedVehicle = vehicles.find { it.id == draft.selectedVehicleId } ?: vehicles.firstOrNull()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Ride Preview", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            RideFlowCard {
                Text("${draft.origin.city} → ${draft.destination.city}", style = MaterialTheme.typography.titleLarge)
                Spacer(Modifier.height(6.dp))
                Text("${draft.date} at ${draft.departureTime}", style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.RoyalBlue)
                if (draft.intermediateStop.isNotBlank()) {
                    Spacer(Modifier.height(4.dp))
                    Text("Stopover: ${draft.intermediateStop}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                }
            }

            RideFlowCard {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Column {
                        Text("Vehicle", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
                        Text(selectedVehicle?.displayName ?: "Toyota Camry Hybrid", style = MaterialTheme.typography.titleMedium)
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Text("Price / Seat", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
                        Text("₹${draft.pricePerSeat.toInt()}", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.RoyalBlue)
                    }
                }
                HorizontalDivider(modifier = Modifier.padding(vertical = 12.dp), color = RideFlowColors.Border)
                Text("Seats Offered: ${draft.seatsAvailable} • ${draft.bookingMode.label}", style = MaterialTheme.typography.bodyMedium)
                Spacer(Modifier.height(6.dp))
                Text(draft.tripNote, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }

            TextButton(onClick = onBack) {
                Text("Review & Edit Details", color = RideFlowColors.RoyalBlue)
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Publish",
                style = ButtonStyle.DEEP_NAVY,
                onClick = { viewModel.publishCurrentDraft { onPublished() } }
            )
        }
    }
}

/**
 * Screen 43: Ride Published Success
 */
@Composable
fun RidePublishedSuccessScreen(
    onGoToDashboard: () -> Unit
) {
    var linkCopied by remember { mutableStateOf(false) }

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

        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                modifier = Modifier
                    .size(104.dp)
                    .clip(CircleShape)
                    .background(RideFlowColors.AmberTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Celebration, contentDescription = null, tint = RideFlowColors.Amber, modifier = Modifier.size(56.dp))
            }
            Spacer(Modifier.height(24.dp))
            Text("Ride Published Success", style = MaterialTheme.typography.headlineMedium, color = RideFlowColors.TextPrimary)
            Spacer(Modifier.height(8.dp))
            Text(
                "Your trip is now live and passengers along your route can book seats right away.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(24.dp))
            RideFlowPrimaryButton(
                text = if (linkCopied) "Trip Link Shared!" else "Share Trip Link",
                style = ButtonStyle.ROYAL_BLUE,
                icon = Icons.Default.Share,
                onClick = { linkCopied = true },
                modifier = Modifier.width(220.dp)
            )
        }

        RideFlowPrimaryButton(
            text = "Open Driver Dashboard",
            style = ButtonStyle.DEEP_NAVY,
            onClick = onGoToDashboard
        )
    }
}
