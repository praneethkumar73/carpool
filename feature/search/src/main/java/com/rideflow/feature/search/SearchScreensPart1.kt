package com.rideflow.feature.search

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.*

/**
 * Screen 11: Passenger Home
 * Deep navy header, floating "Search anywhere" pill, Popular Routes horizontal carousel, Recent Rides list, 5-tab bottom bar + blue FAB.
 */
@Composable
fun PassengerHomeScreen(
    viewModel: SearchViewModel,
    onOpenSearchLocations: () -> Unit,
    onOpenResults: () -> Unit,
    onOpenRideDetails: (String) -> Unit,
    onOpenNotifications: () -> Unit,
    onSwitchToDriver: () -> Unit,
    onNavigateTab: (BottomNavTab) -> Unit
) {
    val popularRoutes by viewModel.popularRoutes.collectAsStateWithLifecycle()
    val rides by viewModel.allRides.collectAsStateWithLifecycle()

    Scaffold(
        containerColor = RideFlowColors.Background,
        bottomBar = {
            RideFlowBottomBar(
                selectedTab = BottomNavTab.HOME,
                onSelectTab = onNavigateTab,
                useNavyFab = false
            )
        }
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding),
            contentPadding = PaddingValues(bottom = 24.dp)
        ) {
            // Deep navy rounded header with floating search pill matching Screen 11
            item {
                Box(modifier = Modifier.fillMaxWidth()) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(bottomStart = 24.dp, bottomEnd = 24.dp))
                            .background(RideFlowColors.MidnightNavy)
                            .statusBarsPadding()
                            .padding(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 46.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                RideFlowLogoMark(size = 28.dp)
                                Spacer(Modifier.width(10.dp))
                                Text(
                                    "RideFlow",
                                    color = Color.White,
                                    style = MaterialTheme.typography.headlineSmall,
                                    fontWeight = FontWeight.Bold
                                )
                            }
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Surface(
                                    onClick = onSwitchToDriver,
                                    shape = RoundedCornerShape(50),
                                    color = Color.White.copy(alpha = 0.14f)
                                ) {
                                    Row(
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Icon(Icons.Default.DirectionsCar, contentDescription = null, tint = RideFlowColors.SkyAccent, modifier = Modifier.size(16.dp))
                                        Spacer(Modifier.width(4.dp))
                                        Text("Driver", color = Color.White, style = MaterialTheme.typography.labelSmall)
                                    }
                                }
                                IconButton(onClick = onOpenNotifications) {
                                    Icon(Icons.Default.NotificationsNone, contentDescription = "Notifications", tint = Color.White)
                                }
                            }
                        }
                    }

                    // Overlapping white search bar
                    Surface(
                        onClick = onOpenSearchLocations,
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .padding(horizontal = 20.dp)
                            .offset(y = 22.dp)
                            .fillMaxWidth()
                            .height(54.dp),
                        shape = RoundedCornerShape(14.dp),
                        color = RideFlowColors.Surface,
                        shadowElevation = 6.dp,
                        border = BorderStroke(1.dp, RideFlowColors.Border)
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Default.Search, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                            Spacer(Modifier.width(12.dp))
                            Text(
                                "Search anywhere...",
                                style = MaterialTheme.typography.bodyLarge,
                                color = RideFlowColors.TextMuted,
                                modifier = Modifier.weight(1f)
                            )
                            Icon(Icons.Default.Tune, contentDescription = null, tint = RideFlowColors.TextSecondary, modifier = Modifier.size(20.dp))
                        }
                    }
                }
                Spacer(Modifier.height(38.dp))
            }

            // Popular Routes section
            item {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Popular Routes", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.TextPrimary)
                    Text(
                        "See all",
                        style = MaterialTheme.typography.labelLarge,
                        color = RideFlowColors.RoyalBlue,
                        modifier = Modifier.clickable(onClick = onOpenResults)
                    )
                }
                Spacer(Modifier.height(12.dp))
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    items(popularRoutes) { route ->
                        RideFlowCard(
                            modifier = Modifier.width(210.dp),
                            onClick = {
                                viewModel.selectPopularRoute(route)
                                onOpenResults()
                            },
                            contentPadding = PaddingValues(14.dp)
                        ) {
                            Text(
                                "${route.origin.city} → ${route.destination.city}",
                                style = MaterialTheme.typography.titleMedium,
                                color = RideFlowColors.TextPrimary,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Spacer(Modifier.height(6.dp))
                            Text(
                                "${route.activeRidesCount} rides • ${route.estimatedDuration}",
                                style = MaterialTheme.typography.bodySmall,
                                color = RideFlowColors.TextSecondary
                            )
                            Spacer(Modifier.height(10.dp))
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Box(Modifier.size(8.dp).clip(CircleShape).background(RideFlowColors.Emerald))
                                    Spacer(Modifier.width(6.dp))
                                    Text("Daily departures", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.Emerald)
                                }
                                Text(
                                    "₹${route.startingPrice.toInt()}",
                                    style = MaterialTheme.typography.titleMedium,
                                    color = RideFlowColors.RoyalBlue,
                                    fontWeight = FontWeight.Bold
                                )
                            }
                        }
                    }
                }
                Spacer(Modifier.height(22.dp))
            }

            // Recent Rides section
            item {
                Text(
                    "Recent Rides",
                    style = MaterialTheme.typography.titleLarge,
                    color = RideFlowColors.TextPrimary,
                    modifier = Modifier.padding(horizontal = 20.dp)
                )
                Spacer(Modifier.height(12.dp))
            }

            items(rides) { ride ->
                Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)) {
                    RideSummaryCard(ride = ride, onClick = { onOpenRideDetails(ride.id) })
                }
            }
        }
    }
}

@Composable
fun RideSummaryCard(
    ride: Ride,
    onClick: () -> Unit
) {
    RideFlowCard(onClick = onClick, contentPadding = PaddingValues(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            UserAvatarBadge(
                initials = ride.driver.initials,
                size = 44.dp,
                isVerified = ride.driver.verification.isFullyVerified
            )
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        ride.driver.fullName,
                        style = MaterialTheme.typography.titleMedium,
                        color = RideFlowColors.TextPrimary
                    )
                    Spacer(Modifier.width(6.dp))
                    Icon(Icons.Default.Star, contentDescription = null, tint = RideFlowColors.Amber, modifier = Modifier.size(14.dp))
                    Text(
                        String.format("%.1f", ride.driver.rating),
                        style = MaterialTheme.typography.labelMedium,
                        color = RideFlowColors.TextPrimary,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                Spacer(Modifier.height(3.dp))
                Text(
                    "${ride.origin.city} → ${ride.destination.city}",
                    style = MaterialTheme.typography.bodyMedium,
                    color = RideFlowColors.TextSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    "${ride.departureTime} • ${ride.durationText} • ${ride.availableSeats} seats left",
                    style = MaterialTheme.typography.bodySmall,
                    color = RideFlowColors.TextMuted
                )
            }
            Column(horizontalAlignment = Alignment.End) {
                Text(
                    String.format("₹%.2f", ride.pricePerSeat),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                    color = RideFlowColors.TextPrimary
                )
                Spacer(Modifier.height(4.dp))
                StatusPill(
                    text = if (ride.bookingMode == BookingMode.INSTANT) "Instant" else "Request",
                    backgroundColor = if (ride.bookingMode == BookingMode.INSTANT) RideFlowColors.SoftBlueTint else RideFlowColors.SurfaceVariant,
                    contentColor = if (ride.bookingMode == BookingMode.INSTANT) RideFlowColors.RoyalBlue else RideFlowColors.TextSecondary
                )
            }
        }
    }
}

/**
 * Screen 12: Search Locations
 */
@Composable
fun SearchLocationsScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onOpenPickupMap: () -> Unit,
    onOpenDestinationMap: () -> Unit,
    onProceedToDate: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    val suggestions by viewModel.placeSuggestions.collectAsStateWithLifecycle()
    var originText by remember { mutableStateOf(query.origin?.city ?: "Mumbai") }
    var destText by remember { mutableStateOf(query.destination?.city ?: "Pune") }
    var editingOrigin by remember { mutableStateOf(true) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Search Locations", onBack = onBack)

        Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowCard(contentPadding = PaddingValues(12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Search, contentDescription = null, tint = RideFlowColors.RoyalBlue, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(10.dp))
                    OutlinedTextField(
                        value = originText,
                        onValueChange = {
                            originText = it
                            editingOrigin = true
                            viewModel.searchPlaces(it)
                        },
                        placeholder = { Text("Pickup / Origin") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = Color.Transparent,
                            unfocusedBorderColor = Color.Transparent
                        )
                    )
                    IconButton(onClick = onOpenPickupMap) {
                        Icon(Icons.Default.Map, contentDescription = "Pick on map", tint = RideFlowColors.RoyalBlue)
                    }
                }
                HorizontalDivider(color = RideFlowColors.Border)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.LocationOn, contentDescription = null, tint = RideFlowColors.DangerRed, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(10.dp))
                    OutlinedTextField(
                        value = destText,
                        onValueChange = {
                            destText = it
                            editingOrigin = false
                            viewModel.searchPlaces(it)
                        },
                        placeholder = { Text("Drop-off / Destination") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = Color.Transparent,
                            unfocusedBorderColor = Color.Transparent
                        )
                    )
                    IconButton(onClick = onOpenDestinationMap) {
                        Icon(Icons.Default.Map, contentDescription = "Destination map", tint = RideFlowColors.DangerRed)
                    }
                }
            }
        }

        Text(
            "Recent Searches",
            style = MaterialTheme.typography.titleMedium,
            color = RideFlowColors.TextPrimary,
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)
        )

        LazyColumn(modifier = Modifier.weight(1f)) {
            items(suggestions) { place ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable {
                            if (editingOrigin) {
                                originText = place.city
                                viewModel.selectOrigin(place)
                                editingOrigin = false
                            } else {
                                destText = place.city
                                viewModel.selectDestination(place)
                            }
                        }
                        .padding(horizontal = 20.dp, vertical = 14.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(36.dp)
                            .clip(CircleShape)
                            .background(RideFlowColors.SurfaceVariant),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Default.History, contentDescription = null, tint = RideFlowColors.TextSecondary, modifier = Modifier.size(18.dp))
                    }
                    Spacer(Modifier.width(14.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(place.name, style = MaterialTheme.typography.titleSmall, color = RideFlowColors.TextPrimary)
                        Text(place.address, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Icon(Icons.Default.ChevronRight, contentDescription = null, tint = RideFlowColors.TextMuted)
                }
                HorizontalDivider(modifier = Modifier.padding(horizontal = 20.dp), color = RideFlowColors.Border.copy(alpha = 0.6f))
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Confirm Locations & Pick on Map",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = onOpenPickupMap
            )
        }
    }
}

/**
 * Screen 13: Pickup Selection (Interactive Map + Blue Radius Halo + Bottom Sheet)
 */
@Composable
fun PickupSelectionScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    val pickup = query.origin ?: viewModel.recentLocations.first()

    Box(modifier = Modifier.fillMaxSize()) {
        InteractiveRideMapCanvas(
            originLat = pickup.latitude,
            originLng = pickup.longitude,
            showPickupHalo = true,
            showRouteLine = false,
            onMapTap = { lat, lng -> viewModel.selectOriginByLatLng(lat, lng) }
        )

        // Floating top search pill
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
                Text(pickup.name, style = MaterialTheme.typography.bodyLarge, color = RideFlowColors.TextPrimary, modifier = Modifier.weight(1f))
                Icon(Icons.Default.MyLocation, contentDescription = null, tint = RideFlowColors.RoyalBlue)
            }
        }

        // Bottom white sheet matching Screen 13
        Surface(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth(),
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
            color = RideFlowColors.Surface,
            shadowElevation = 12.dp
        ) {
            Column(
                modifier = Modifier
                    .navigationBarsPadding()
                    .padding(20.dp)
            ) {
                Text("Pickup Selection", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.TextPrimary)
                Spacer(Modifier.height(10.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(12.dp).clip(CircleShape).background(RideFlowColors.RoyalBlue))
                    Spacer(Modifier.width(10.dp))
                    Column {
                        Text(pickup.name, style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
                        Text(pickup.address, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                }
                Spacer(Modifier.height(18.dp))
                RideFlowPrimaryButton(
                    text = "Next",
                    style = ButtonStyle.ROYAL_BLUE,
                    onClick = {
                        viewModel.selectOrigin(pickup)
                        onNext()
                    }
                )
            }
        }
    }
}

/**
 * Screen 14: Destination Selection (Route Polyline + Red Destination Pin + Bottom Sheet)
 */
@Composable
fun DestinationSelectionScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    val pickup = query.origin ?: viewModel.recentLocations.first()
    val destination = query.destination ?: viewModel.recentLocations[2]

    Box(modifier = Modifier.fillMaxSize()) {
        InteractiveRideMapCanvas(
            originLat = pickup.latitude,
            originLng = pickup.longitude,
            destLat = destination.latitude,
            destLng = destination.longitude,
            showPickupHalo = false,
            showRouteLine = true,
            onMapTap = { lat, lng -> viewModel.selectDestinationByLatLng(lat, lng) }
        )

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
                Text(destination.name, style = MaterialTheme.typography.bodyLarge, color = RideFlowColors.TextPrimary, modifier = Modifier.weight(1f))
                Icon(Icons.Default.Flag, contentDescription = null, tint = RideFlowColors.DangerRed)
            }
        }

        Surface(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth(),
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
            color = RideFlowColors.Surface,
            shadowElevation = 12.dp
        ) {
            Column(
                modifier = Modifier
                    .navigationBarsPadding()
                    .padding(20.dp)
            ) {
                Text("Destination Selection", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.TextPrimary)
                Spacer(Modifier.height(10.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(12.dp).clip(CircleShape).background(RideFlowColors.DangerRed))
                    Spacer(Modifier.width(10.dp))
                    Column {
                        Text(destination.name, style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
                        Text(destination.address, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                }
                Spacer(Modifier.height(18.dp))
                RideFlowPrimaryButton(
                    text = "Next",
                    style = ButtonStyle.ROYAL_BLUE,
                    onClick = {
                        viewModel.selectDestination(destination)
                        onNext()
                    }
                )
            }
        }
    }
}

/**
 * Screen 15: Date & Time Selection (Interactive Calendar Grid + Morning/Afternoon/Evening chips + Navy Next)
 */
@Composable
fun DateTimeSelectionScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onNext: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    var selectedDay by remember { mutableIntStateOf(15) }
    var selectedTime by remember { mutableStateOf(query.timePreference) }
    val daysOfWeek = listOf("Su", "Mo", "Tu", "We", "Th", "Fr", "Sa")

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Date & Time", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .padding(horizontal = 20.dp, vertical = 18.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(Icons.Default.ChevronLeft, contentDescription = "Prev month", tint = RideFlowColors.TextSecondary)
                Text("June 2026", style = MaterialTheme.typography.titleLarge, color = RideFlowColors.TextPrimary)
                Icon(Icons.Default.ChevronRight, contentDescription = "Next month", tint = RideFlowColors.TextSecondary)
            }

            Spacer(Modifier.height(16.dp))

            Row(modifier = Modifier.fillMaxWidth()) {
                daysOfWeek.forEach { d ->
                    Text(
                        text = d,
                        modifier = Modifier.weight(1f),
                        textAlign = TextAlign.Center,
                        style = MaterialTheme.typography.labelMedium,
                        color = RideFlowColors.TextMuted
                    )
                }
            }

            Spacer(Modifier.height(10.dp))

            // 5 weeks calendar grid
            val cells = (1..30).toList()
            cells.chunked(7).forEach { week ->
                Row(
                    modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    week.forEach { day ->
                        val isSelected = day == selectedDay
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .aspectRatio(1f)
                                .padding(3.dp)
                                .clip(CircleShape)
                                .background(if (isSelected) RideFlowColors.RoyalBlue else Color.Transparent)
                                .clickable { selectedDay = day },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = day.toString(),
                                color = if (isSelected) Color.White else RideFlowColors.TextPrimary,
                                fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal,
                                style = MaterialTheme.typography.bodyMedium
                            )
                        }
                    }
                    repeat(7 - week.size) { Spacer(Modifier.weight(1f)) }
                }
            }

            Spacer(Modifier.height(24.dp))
            Text("Preferences", style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
            Spacer(Modifier.height(12.dp))

            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                TimePreference.entries.forEach { pref ->
                    val active = pref == selectedTime
                    Surface(
                        onClick = { selectedTime = pref },
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(12.dp),
                        color = if (active) RideFlowColors.SoftBlueTint else RideFlowColors.Surface,
                        border = BorderStroke(if (active) 1.5.dp else 1.dp, if (active) RideFlowColors.RoyalBlue else RideFlowColors.Border)
                    ) {
                        Text(
                            text = pref.label,
                            modifier = Modifier.padding(vertical = 12.dp),
                            textAlign = TextAlign.Center,
                            style = MaterialTheme.typography.labelLarge,
                            color = if (active) RideFlowColors.RoyalBlue else RideFlowColors.TextSecondary
                        )
                    }
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 16.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updateDateAndTime("Jun $selectedDay, 2026", selectedTime)
                    onNext()
                }
            )
        }
    }
}

/**
 * Screen 16: Passenger Count Selection
 */
@Composable
fun PassengerCountScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onSearch: () -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    var count by remember { mutableIntStateOf(query.passengerCount) }
    var extraLuggage by remember { mutableStateOf(query.extraLuggage) }
    var quietRide by remember { mutableStateOf(query.quietRidePreferred) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Passenger Count Selection", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .padding(horizontal = 24.dp, vertical = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Spacer(Modifier.height(12.dp))
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(32.dp)
            ) {
                Surface(
                    onClick = { if (count > 1) count-- },
                    modifier = Modifier.size(48.dp),
                    shape = CircleShape,
                    color = RideFlowColors.SoftBlueTint
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(Icons.Default.Remove, contentDescription = "Decrease", tint = RideFlowColors.RoyalBlue)
                    }
                }
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(
                        text = count.toString(),
                        fontSize = 44.sp,
                        fontWeight = FontWeight.Bold,
                        color = RideFlowColors.TextPrimary
                    )
                    Text("Seats", style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextSecondary)
                }
                Surface(
                    onClick = { if (count < 4) count++ },
                    modifier = Modifier.size(48.dp),
                    shape = CircleShape,
                    color = RideFlowColors.SoftBlueTint
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(Icons.Default.Add, contentDescription = "Increase", tint = RideFlowColors.RoyalBlue)
                    }
                }
            }

            Spacer(Modifier.height(36.dp))

            RideFlowCard {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Default.Luggage, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Extra Luggage", style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
                        Text("Need trunk space for large suitcase", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Switch(checked = extraLuggage, onCheckedChange = { extraLuggage = it })
                }
                HorizontalDivider(modifier = Modifier.padding(vertical = 12.dp), color = RideFlowColors.Border)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(Icons.Default.VolumeOff, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Quiet Ride", style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
                        Text("Prefer peaceful, quiet travel", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Switch(checked = quietRide, onCheckedChange = { quietRide = it })
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) {
            RideFlowPrimaryButton(
                text = "Search",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.updatePassengerPreferences(count, extraLuggage, quietRide)
                    onSearch()
                }
            )
        }
    }
}

/**
 * Screen 17: Search Results List
 */
@Composable
fun SearchResultsListScreen(
    viewModel: SearchViewModel,
    onBack: () -> Unit,
    onOpenFilters: () -> Unit,
    onOpenSort: () -> Unit,
    onOpenMapSearch: () -> Unit,
    onOpenRideDetails: (String) -> Unit
) {
    val query by viewModel.searchQuery.collectAsStateWithLifecycle()
    val results by viewModel.searchResults.collectAsStateWithLifecycle()
    val routeTitle = if (query.origin != null && query.destination != null) {
        "${query.origin?.city} → ${query.destination?.city}"
    } else "Available Rides"

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(
            title = routeTitle,
            subtitle = "${query.date} • ${query.passengerCount} seat(s)",
            onBack = onBack,
            trailing = {
                IconButton(onClick = onOpenMapSearch) {
                    Icon(Icons.Default.Map, contentDescription = "Map View", tint = RideFlowColors.RoyalBlue)
                }
            }
        )

        // Filter & Sort chip bar matching Screen 17
        LazyRow(
            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            item {
                FilterChip(
                    selected = true,
                    onClick = onOpenFilters,
                    label = { Text("Filters") },
                    leadingIcon = { Icon(Icons.Default.Tune, contentDescription = null, modifier = Modifier.size(16.dp)) }
                )
            }
            item {
                FilterChip(
                    selected = false,
                    onClick = onOpenSort,
                    label = { Text("Sort: ${query.sortOption.label}") },
                    leadingIcon = { Icon(Icons.Default.SwapVert, contentDescription = null, modifier = Modifier.size(16.dp)) }
                )
            }
            item {
                FilterChip(
                    selected = query.filter.verifiedDriversOnly,
                    onClick = {
                        viewModel.updateFilter(query.filter.copy(verifiedDriversOnly = !query.filter.verifiedDriversOnly))
                    },
                    label = { Text("Verified Only") }
                )
            }
        }

        if (results.isEmpty()) {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(24.dp)) {
                    Icon(Icons.Default.SearchOff, contentDescription = null, tint = RideFlowColors.TextMuted, modifier = Modifier.size(48.dp))
                    Spacer(Modifier.height(12.dp))
                    Text("No rides matched your filters", style = MaterialTheme.typography.titleMedium)
                    Spacer(Modifier.height(8.dp))
                    TextButton(onClick = {
                        viewModel.updateFilter(SearchFilter())
                    }) {
                        Text("Reset Filters", color = RideFlowColors.RoyalBlue)
                    }
                }
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                items(results) { ride ->
                    RideSummaryCard(ride = ride, onClick = { onOpenRideDetails(ride.id) })
                }
            }
        }
    }
}
