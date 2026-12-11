package com.rideflow.feature.search

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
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
import com.rideflow.core.domain.usecase.CalculateFareUseCase
import com.rideflow.core.model.*

/**
 * Screen 18: Search Filters
 */
@Composable
fun SearchFiltersScreen(
    viewModel: SearchViewModel,
    onClose: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    var priceRange by remember { mutableStateOf(query.filter.minPrice.toFloat()..query.filter.maxPrice.toFloat()) }
    var verifiedOnly by remember { mutableStateOf(query.filter.verifiedDriversOnly) }
    var selectedLuggage by remember { mutableStateOf(query.filter.luggageSize) }
    var selectedCarTypes by remember { mutableStateOf(query.filter.carTypes) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Search Filters", isCloseIcon = true, onBack = onClose)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            Column {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Price Range", style = MaterialTheme.typography.titleMedium)
                    Text("₹${priceRange.start.toInt()} – ₹${priceRange.endInclusive.toInt()}", color = RideFlowColors.RoyalBlue, fontWeight = FontWeight.Bold)
                }
                RangeSlider(
                    value = priceRange,
                    onValueChange = { priceRange = it },
                    valueRange = 0f..2500f,
                    colors = SliderDefaults.colors(thumbColor = RideFlowColors.RoyalBlue, activeTrackColor = RideFlowColors.RoyalBlue)
                )
            }

            Column {
                Text("Departure Time", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Surface(
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(1.dp, RideFlowColors.Border)
                    ) {
                        Text("06:00 AM", modifier = Modifier.padding(12.dp), style = MaterialTheme.typography.bodyMedium)
                    }
                    Surface(
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(1.dp, RideFlowColors.Border)
                    ) {
                        Text("10:00 PM", modifier = Modifier.padding(12.dp), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth().clickable { verifiedOnly = !verifiedOnly },
                verticalAlignment = Alignment.CenterVertically
            ) {
                Checkbox(
                    checked = verifiedOnly,
                    onCheckedChange = { verifiedOnly = it },
                    colors = CheckboxDefaults.colors(checkedColor = RideFlowColors.RoyalBlue)
                )
                Column {
                    Text("Verified Drivers Only", style = MaterialTheme.typography.titleMedium)
                    Text("Government ID & phone verified", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                }
            }

            Column {
                Text("Luggage Size", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    LuggageSize.entries.forEach { size ->
                        FilterChip(
                            selected = selectedLuggage == size,
                            onClick = { selectedLuggage = if (selectedLuggage == size) null else size },
                            label = { Text(size.label) }
                        )
                    }
                }
            }

            Column {
                Text("Car Type", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    CarType.entries.forEach { type ->
                        val active = type in selectedCarTypes
                        FilterChip(
                            selected = active,
                            onClick = {
                                selectedCarTypes = if (active) selectedCarTypes - type else selectedCarTypes + type
                            },
                            label = { Text(type.label) }
                        )
                    }
                }
            }
        }

        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            RideFlowOutlinedButton(
                text = "Reset",
                onClick = {
                    viewModel.updateFilter(SearchFilter())
                    onClose()
                },
                modifier = Modifier.weight(1f)
            )
            RideFlowPrimaryButton(
                text = "Apply",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = {
                    viewModel.updateFilter(
                        SearchFilter(
                            minPrice = priceRange.start.toDouble(),
                            maxPrice = priceRange.endInclusive.toDouble(),
                            verifiedDriversOnly = verifiedOnly,
                            luggageSize = selectedLuggage,
                            carTypes = selectedCarTypes
                        )
                    )
                    onClose()
                },
                modifier = Modifier.weight(1f)
            )
        }
    }
}

/**
 * Screen 19: Sort Options
 */
@Composable
fun SortOptionsScreen(
    viewModel: SearchViewModel,
    onClose: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Sort Options", isCloseIcon = true, onBack = onClose)

        Column(
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 18.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            val icons = mapOf(
                SortOption.CHEAPEST to Icons.Default.CurrencyRupee,
                SortOption.EARLIEST to Icons.Default.Schedule,
                SortOption.HIGHEST_RATING to Icons.Default.Star,
                SortOption.SHORTEST_ROUTE to Icons.Default.NearMe
            )
            SortOption.entries.forEach { option ->
                SelectableOptionCard(
                    title = option.label,
                    subtitle = option.description,
                    selected = query.sortOption == option,
                    leadingIcon = icons[option],
                    onClick = {
                        viewModel.updateSort(option)
                        onClose()
                    }
                )
            }
        }
    }
}

/**
 * Screen 20: Map-Based Search
 */
@Composable
fun MapBasedSearchScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onOpenRideDetails: (String) -> Unit
) {
    val results by viewModel.searchResults.collectAsStateWithLifecycle()
    val rides = results.ifEmpty { viewModel.allRides.value }
    var selectedIdx by remember { mutableIntStateOf(0) }
    val selectedRide = rides.getOrNull(selectedIdx) ?: rides.first()

    Box(modifier = Modifier.fillMaxSize()) {
        InteractiveRideMapCanvas(
            originLat = selectedRide.origin.latitude,
            originLng = selectedRide.origin.longitude,
            destLat = selectedRide.destination.latitude,
            destLng = selectedRide.destination.longitude,
            showRouteLine = true,
            showCarPins = true,
            carPrices = rides.take(3).map { "₹${it.pricePerSeat.toInt()}" },
            selectedCarIndex = selectedIdx,
            onCarPinClick = { selectedIdx = it }
        )

        // Top floating search + list toggle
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
                modifier = Modifier.padding(horizontal = 12.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", modifier = Modifier.clickable(onClick = onBack))
                Spacer(Modifier.width(12.dp))
                Text(
                    "${selectedRide.origin.city} → ${selectedRide.destination.city}",
                    style = MaterialTheme.typography.titleMedium,
                    modifier = Modifier.weight(1f)
                )
                Icon(Icons.Default.FormatListBulleted, contentDescription = "List", tint = RideFlowColors.RoyalBlue, modifier = Modifier.clickable(onClick = onBack))
            }
        }

        // Bottom ride preview card matching Screen 20
        Box(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .navigationBarsPadding()
                .padding(16.dp)
        ) {
            RideSummaryCard(
                ride = selectedRide,
                onClick = { onOpenRideDetails(selectedRide.id) }
            )
        }
    }
}

/**
 * Screen 21: Ride Details Page
 */
@Composable
fun RideDetailsScreen(
    rideId: String,
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onOpenDriverProfile: (String) -> Unit,
    onOpenVehicleDetails: (String) -> Unit,
    onOpenSeatSelection: (String) -> Unit,
    onOpenChat: (String) -> Unit
) {
    val ride = remember(rideId) { viewModel.getRide(rideId) }

    Scaffold(
        containerColor = RideFlowColors.Background,
        topBar = { RideFlowTopBar(title = "Ride Details", onBack = onBack) },
        bottomBar = {
            Surface(color = RideFlowColors.Surface, shadowElevation = 10.dp) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .navigationBarsPadding()
                        .padding(horizontal = 20.dp, vertical = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Column {
                        Text(String.format("₹%.2f", ride.pricePerSeat), style = MaterialTheme.typography.headlineSmall, color = RideFlowColors.TextPrimary)
                        Text("per seat • ${ride.availableSeats} available", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    RideFlowPrimaryButton(
                        text = "Select Seat",
                        style = ButtonStyle.ROYAL_BLUE,
                        onClick = {
                            viewModel.resetSelectedSeats(ride)
                            onOpenSeatSelection(ride.id)
                        },
                        modifier = Modifier.width(170.dp)
                    )
                }
            }
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // Route timeline card matching Screen 21
            RideFlowCard {
                Text(ride.departureDate, style = MaterialTheme.typography.labelLarge, color = RideFlowColors.RoyalBlue)
                Spacer(Modifier.height(12.dp))
                Row {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Box(Modifier.size(12.dp).clip(CircleShape).background(RideFlowColors.RoyalBlue))
                        Box(Modifier.width(2.dp).height(44.dp).background(RideFlowColors.Border))
                        if (ride.intermediateStops.isNotEmpty()) {
                            Box(Modifier.size(8.dp).clip(CircleShape).background(RideFlowColors.TextMuted))
                            Box(Modifier.width(2.dp).height(34.dp).background(RideFlowColors.Border))
                        }
                        Box(Modifier.size(12.dp).clip(CircleShape).background(RideFlowColors.DeepNavy))
                    }
                    Spacer(Modifier.width(14.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        Column {
                            Text("${ride.departureTime}  •  ${ride.origin.city}", style = MaterialTheme.typography.titleMedium)
                            Text(ride.origin.address, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                        ride.intermediateStops.firstOrNull()?.let { stop ->
                            Text("Stopover: ${stop.name}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextMuted)
                        }
                        Column {
                            Text("${ride.arrivalTime}  •  ${ride.destination.city}", style = MaterialTheme.typography.titleMedium)
                            Text(ride.destination.address, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                    }
                }
            }

            // Driver card -> Driver Public Profile
            RideFlowCard(onClick = { onOpenDriverProfile(ride.id) }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    UserAvatarBadge(initials = ride.driver.initials, size = 50.dp, isVerified = true)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(ride.driver.fullName, style = MaterialTheme.typography.titleMedium)
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Default.Star, contentDescription = null, tint = RideFlowColors.Amber, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("${ride.driver.rating} (${ride.driver.reviewCount} reviews)", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                    }
                    IconButton(onClick = {
                        viewModel.startChatWithDriver(ride.driver, "${ride.origin.city} → ${ride.destination.city}") { threadId ->
                            onOpenChat(threadId)
                        }
                    }) {
                        Icon(Icons.Default.ChatBubbleOutline, contentDescription = "Chat", tint = RideFlowColors.RoyalBlue)
                    }
                    Icon(Icons.Default.ChevronRight, contentDescription = null, tint = RideFlowColors.TextMuted)
                }
                if (ride.tripNote.isNotBlank()) {
                    Spacer(Modifier.height(10.dp))
                    Text(ride.tripNote, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                }
            }

            // Vehicle Details card -> Screen 23
            RideFlowCard(onClick = { onOpenVehicleDetails(ride.id) }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    VehicleShowcaseGraphic(modifier = Modifier.size(width = 76.dp, height = 48.dp))
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Vehicle Details", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
                        Text("${ride.vehicle.displayName} (${ride.vehicle.year})", style = MaterialTheme.typography.titleMedium)
                        Text("${ride.vehicle.color} • ${ride.vehicle.licensePlate}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Icon(Icons.Default.ChevronRight, contentDescription = null, tint = RideFlowColors.TextMuted)
                }
            }

            // Co-travelers section
            RideFlowCard {
                Text("Co-travelers", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    ride.coTravelers.forEach { name ->
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            UserAvatarBadge(initials = name.take(2), size = 38.dp)
                            Spacer(Modifier.height(4.dp))
                            Text(name, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextSecondary)
                        }
                    }
                    if (ride.coTravelers.isEmpty()) {
                        Text("Be the first passenger to book this ride!", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                }
            }
        }
    }
}

/**
 * Screen 22: Driver Public Profile
 */
@Composable
fun DriverPublicProfileScreen(
    rideId: String,
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onOpenFullReviews: () -> Unit,
    onMessageDriver: (String) -> Unit
) {
    val ride = remember(rideId) { viewModel.getRide(rideId) }
    val driver = ride.driver
    val reviews by viewModel.getDriverReviews(driver.id).collectAsStateWithLifecycle(emptyList())

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        // Light map-tinted header banner + overlapping avatar matching Screen 22
        Box(modifier = Modifier.fillMaxWidth().height(165.dp)) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(120.dp)
                    .background(RideFlowColors.SoftBlueTint)
                    .statusBarsPadding()
            ) {
                IconButton(onClick = onBack, modifier = Modifier.padding(8.dp)) {
                    Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", tint = RideFlowColors.TextPrimary)
                }
            }
            UserAvatarBadge(
                initials = driver.initials,
                size = 86.dp,
                isVerified = true,
                modifier = Modifier.align(Alignment.BottomCenter)
            )
        }

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Spacer(Modifier.height(10.dp))
            Text(driver.fullName, style = MaterialTheme.typography.headlineSmall)
            Spacer(Modifier.height(6.dp))
            StatusPill("Verified Driver", RideFlowColors.SoftBlueTint, RideFlowColors.RoyalBlue)
            Spacer(Modifier.height(18.dp))

            RideFlowCard {
                VerificationRow(Icons.Default.VerifiedUser, "Government ID Verified")
                Spacer(Modifier.height(10.dp))
                VerificationRow(Icons.Default.MarkEmailRead, "Phone & Email Verified")
                Spacer(Modifier.height(10.dp))
                VerificationRow(Icons.Default.DirectionsCar, "${driver.ridesPublished} Completed Trips • Member since ${driver.memberSince}")
            }

            Spacer(Modifier.height(16.dp))

            RideFlowCard(onClick = onOpenFullReviews) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Reviews", style = MaterialTheme.typography.titleMedium)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        repeat(5) {
                            Icon(Icons.Default.Star, contentDescription = null, tint = RideFlowColors.Amber, modifier = Modifier.size(16.dp))
                        }
                        Spacer(Modifier.width(6.dp))
                        Text("${driver.rating}", fontWeight = FontWeight.Bold)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Text(
                    reviews.firstOrNull()?.comment ?: driver.bio,
                    style = MaterialTheme.typography.bodyMedium,
                    color = RideFlowColors.TextSecondary
                )
                Spacer(Modifier.height(12.dp))
                Text(
                    "Full Reviews (${driver.reviewCount}) →",
                    style = MaterialTheme.typography.labelLarge,
                    color = RideFlowColors.RoyalBlue
                )
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Message Driver",
                style = ButtonStyle.ROYAL_BLUE,
                icon = Icons.Default.ChatBubbleOutline,
                onClick = {
                    viewModel.startChatWithDriver(driver, "${ride.origin.city} → ${ride.destination.city}") { threadId ->
                        onMessageDriver(threadId)
                    }
                }
            )
        }
    }
}

@Composable
private fun VerificationRow(icon: androidx.compose.ui.graphics.vector.ImageVector, text: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, contentDescription = null, tint = RideFlowColors.RoyalBlue, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(10.dp))
        Text(text, style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextPrimary)
    }
}

/**
 * Screen 23: Vehicle Details
 */
@Composable
fun VehicleDetailsScreen(
    rideId: String,
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onContinueToSeats: () -> Unit
) {
    val ride = remember(rideId) { viewModel.getRide(rideId) }
    val vehicle = ride.vehicle

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Vehicle Details", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(170.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(RideFlowColors.SurfaceVariant),
                contentAlignment = Alignment.Center
            ) {
                VehicleShowcaseGraphic(modifier = Modifier.size(width = 240.dp, height = 140.dp))
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(vehicle.displayName, style = MaterialTheme.typography.headlineSmall)
                    Text("${vehicle.color} • ${vehicle.carType.label}", style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextSecondary)
                }
                StatusPill("Verified", RideFlowColors.EmeraldTint, RideFlowColors.Emerald)
            }

            // 3-column spec cards matching Screen 23
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                SpecMiniCard("Make", vehicle.make, Modifier.weight(1f))
                SpecMiniCard("Year", vehicle.year.toString(), Modifier.weight(1f))
                SpecMiniCard("Plate", vehicle.licensePlate, Modifier.weight(1f))
            }

            // Trunk space & interior highlight cards
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                RideFlowCard(modifier = Modifier.weight(1f), contentPadding = PaddingValues(14.dp)) {
                    Icon(Icons.Default.Luggage, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.height(8.dp))
                    Text("Trunk Space", style = MaterialTheme.typography.titleSmall)
                    Text("${vehicle.luggageCapacity.label} capacity", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                }
                RideFlowCard(modifier = Modifier.weight(1f), contentPadding = PaddingValues(14.dp)) {
                    Icon(Icons.Default.AirlineSeatReclineNormal, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.height(8.dp))
                    Text("Interior", style = MaterialTheme.typography.titleSmall)
                    Text("${vehicle.totalPassengerSeats} comfy seats", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                }
            }

            Text("Amenities", style = MaterialTheme.typography.titleMedium)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                vehicle.amenities.take(3).forEach { tag ->
                    StatusPill(tag, RideFlowColors.SoftBlueTint, RideFlowColors.RoyalBlue)
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Select Your Seat",
                style = ButtonStyle.DEEP_NAVY,
                onClick = onContinueToSeats
            )
        }
    }
}

@Composable
private fun SpecMiniCard(label: String, value: String, modifier: Modifier) {
    RideFlowCard(modifier = modifier, contentPadding = PaddingValues(12.dp)) {
        Text(label, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
        Spacer(Modifier.height(4.dp))
        Text(value, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
    }
}

/**
 * Screen 24: Seat Selection (Top-down car diagram + Fare Summary + Cancel / Continue)
 */
@Composable
fun SeatSelectionScreen(
    rideId: String,
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onProceedToBooking: (String, List<String>) -> Unit
) {
    val ride = remember(rideId) { viewModel.getRide(rideId) }
    val selectedSeats by viewModel.selectedSeatIds.collectAsStateWithLifecycle()
    val fare = CalculateFareUseCase(ride.pricePerSeat, selectedSeats.size.coerceAtLeast(1))

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Seat Selection", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                SeatLegendDot(Color.White, "Available", bordered = true)
                SeatLegendDot(RideFlowColors.RoyalBlue, "Selected")
                SeatLegendDot(Color(0xFF94A3B8), "Booked")
            }

            Spacer(Modifier.height(16.dp))

            TopDownSeatSelector(
                seats = ride.seats,
                selectedSeatIds = selectedSeats,
                onToggleSeat = viewModel::toggleSeat
            )

            Spacer(Modifier.height(16.dp))

            RideFlowCard {
                FareRow("Seat Price (${selectedSeats.size}x)", String.format("₹%.2f", fare.seatSubtotal))
                Spacer(Modifier.height(8.dp))
                FareRow("Platform Fee", String.format("₹%.2f", fare.platformFee))
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                FareRow("Total Price", String.format("₹%.2f", fare.totalAmount), bold = true)
            }
        }

        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            RideFlowOutlinedButton(text = "Cancel", onClick = onBack, modifier = Modifier.weight(1f))
            RideFlowPrimaryButton(
                text = "Continue",
                style = ButtonStyle.ROYAL_BLUE,
                enabled = selectedSeats.isNotEmpty(),
                onClick = { onProceedToBooking(ride.id, selectedSeats.toList()) },
                modifier = Modifier.weight(1f)
            )
        }
    }
}

@Composable
private fun SeatLegendDot(color: Color, label: String, bordered: Boolean = false) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            modifier = Modifier
                .size(14.dp)
                .clip(RoundedCornerShape(4.dp))
                .background(color)
                .then(if (bordered) Modifier.background(Color.White) else Modifier)
        )
        Spacer(Modifier.width(6.dp))
        Text(label, style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextSecondary)
    }
}

@Composable
private fun FareRow(label: String, amount: String, bold: Boolean = false) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(
            label,
            style = if (bold) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyMedium,
            color = if (bold) RideFlowColors.TextPrimary else RideFlowColors.TextSecondary
        )
        Text(
            amount,
            style = if (bold) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyMedium,
            fontWeight = if (bold) FontWeight.Bold else FontWeight.Medium,
            color = RideFlowColors.TextPrimary
        )
    }
}
