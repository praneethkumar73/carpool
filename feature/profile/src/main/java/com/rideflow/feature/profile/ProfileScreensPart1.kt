package com.rideflow.feature.profile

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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.CarType
import com.rideflow.core.model.VerificationStatus

/**
 * Screen 54: User Profile
 */
@Composable
fun UserProfileScreen(
    viewModel: ProfileViewModel,
    onOpenEditProfile: () -> Unit,
    onOpenVerificationCentre: () -> Unit,
    onOpenVehicleManagement: () -> Unit,
    onOpenTransactions: () -> Unit,
    onOpenReviews: () -> Unit,
    onOpenRideAlerts: () -> Unit,
    onOpenSafetyCentre: () -> Unit,
    onOpenHelpCentre: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenDriverDashboard: () -> Unit,
    onNavigateTab: (BottomNavTab) -> Unit
) {
    val user by viewModel.currentUser.collectAsStateWithLifecycle()

    Scaffold(
        containerColor = RideFlowColors.Background,
        bottomBar = {
            RideFlowBottomBar(
                selectedTab = BottomNavTab.PROFILE,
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
            // Soft blue header + centered avatar matching Screen 54
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(RideFlowColors.Surface),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(110.dp)
                            .background(RideFlowColors.SoftBlueTint)
                            .statusBarsPadding()
                    )
                    UserAvatarBadge(
                        initials = user?.initials ?: "DC",
                        size = 86.dp,
                        isVerified = user?.verification?.isFullyVerified ?: true,
                        modifier = Modifier.offset(y = (-42).dp)
                    )
                    Column(
                        modifier = Modifier.offset(y = (-30).dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text(user?.fullName ?: "Daniel Carter", style = MaterialTheme.typography.headlineSmall)
                        Spacer(Modifier.height(4.dp))
                        StatusPill("Verified Member", RideFlowColors.SoftBlueTint, RideFlowColors.RoyalBlue)
                        Spacer(Modifier.height(16.dp))
                        // 3-column stats bar
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp),
                            horizontalArrangement = Arrangement.SpaceEvenly
                        ) {
                            ProfileStat("${user?.ridesTaken ?: 34}", "Rides Taken")
                            ProfileStat("${user?.ridesPublished ?: 18}", "Published")
                            ProfileStat("${user?.rating ?: 4.9} ★", "Rating")
                        }
                    }
                }
                Spacer(Modifier.height(14.dp))
            }

            item {
                Column(
                    modifier = Modifier.padding(horizontal = 16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    ProfileMenuRow(Icons.Default.Edit, "Edit Profile", "Photo, bio & preferences", onOpenEditProfile)
                    ProfileMenuRow(Icons.Default.VerifiedUser, "Verification Centre", "ID, license, phone & email", onOpenVerificationCentre)
                    ProfileMenuRow(Icons.Default.DirectionsCar, "Vehicle Management", "Add or manage your cars", onOpenVehicleManagement)
                    ProfileMenuRow(Icons.Default.Analytics, "Driver Dashboard & Earnings", "Manage published rides & payouts", onOpenDriverDashboard)
                    ProfileMenuRow(Icons.Default.ReceiptLong, "Transaction History", "Payments & refund receipts", onOpenTransactions)
                    ProfileMenuRow(Icons.Default.StarOutline, "Ratings & Reviews", "Feedback from co-travelers", onOpenReviews)
                    ProfileMenuRow(Icons.Default.NotificationsActive, "Ride Alerts", "Saved route & price alerts", onOpenRideAlerts)
                    ProfileMenuRow(Icons.Default.Shield, "Safety Centre", "Emergency contacts, SOS & reports", onOpenSafetyCentre)
                    ProfileMenuRow(Icons.Default.HelpOutline, "Help Centre & FAQ", "Guides & customer support", onOpenHelpCentre)
                    ProfileMenuRow(Icons.Default.Settings, "Settings", "Notifications, privacy & account", onOpenSettings)
                }
            }
        }
    }
}

@Composable
private fun ProfileStat(value: String, label: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold, color = RideFlowColors.TextPrimary)
        Text(label, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
    }
}

@Composable
private fun ProfileMenuRow(icon: ImageVector, title: String, subtitle: String, onClick: () -> Unit) {
    RideFlowCard(onClick = onClick, contentPadding = PaddingValues(horizontal = 14.dp, vertical = 12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(38.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(RideFlowColors.SoftBlueTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = RideFlowColors.RoyalBlue, modifier = Modifier.size(20.dp))
            }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleSmall)
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }
            Icon(Icons.Default.ChevronRight, contentDescription = null, tint = RideFlowColors.TextMuted)
        }
    }
}

/**
 * Screen 55: Edit Profile
 */
@Composable
fun EditProfileScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit
) {
    val user by viewModel.currentUser.collectAsStateWithLifecycle()
    val base = user ?: return

    var firstName by remember(base) { mutableStateOf(base.firstName) }
    var lastName by remember(base) { mutableStateOf(base.lastName) }
    var bio by remember(base) { mutableStateOf(base.bio) }
    var email by remember(base) { mutableStateOf(base.email) }
    var phone by remember(base) { mutableStateOf(base.phone) }
    var city by remember(base) { mutableStateOf(base.city) }
    var music by remember(base) { mutableStateOf(base.preferences.music) }
    var pets by remember(base) { mutableStateOf(base.preferences.petsAllowed) }
    var photoUpdated by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Edit Profile", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Box(contentAlignment = Alignment.BottomEnd) {
                        UserAvatarBadge(initials = base.initials, size = 82.dp)
                        Surface(
                            onClick = {
                                viewModel.uploadAvatar("local://avatar_new.jpg")
                                photoUpdated = true
                            },
                            modifier = Modifier.size(30.dp),
                            shape = CircleShape,
                            color = RideFlowColors.RoyalBlue
                        ) {
                            Box(contentAlignment = Alignment.Center) {
                                Icon(Icons.Default.CameraAlt, contentDescription = "Upload photo", tint = Color.White, modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                    if (photoUpdated) {
                        Spacer(Modifier.height(6.dp))
                        Text("Profile photo uploaded", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.Emerald)
                    }
                }
            }

            RideFlowTextField(firstName, { firstName = it }, "First Name")
            RideFlowTextField(lastName, { lastName = it }, "Last Name")
            RideFlowTextField(bio, { bio = it }, "Bio", singleLine = false, minLines = 3)
            RideFlowTextField(email, { email = it }, "Email")
            RideFlowTextField(phone, { phone = it }, "Phone Number")
            RideFlowTextField(city, { city = it }, "City")

            Text("Travel Preferences", style = MaterialTheme.typography.titleMedium)
            RideFlowCard {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("Music Onboard", style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                    Switch(checked = music, onCheckedChange = { music = it })
                }
                HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp), color = RideFlowColors.Border)
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("Pets Welcome", style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                    Switch(checked = pets, onCheckedChange = { pets = it })
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Save Changes",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.saveProfile(
                        base.copy(
                            firstName = firstName,
                            lastName = lastName,
                            bio = bio,
                            email = email,
                            phone = phone,
                            city = city,
                            preferences = base.preferences.copy(music = music, petsAllowed = pets)
                        ),
                        onSaved = onBack
                    )
                }
            )
        }
    }
}

/**
 * Screen 56: Verification Centre
 */
@Composable
fun VerificationCentreScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit,
    onOpenIdVerification: () -> Unit,
    onOpenPhoneEmailVerification: () -> Unit
) {
    val user by viewModel.currentUser.collectAsStateWithLifecycle()
    val ver = user?.verification

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Verification Centre", onBack = onBack)

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            VerificationCentreRow(
                icon = Icons.Default.Badge,
                title = "Government ID",
                subtitle = "Passport or national identity card",
                verified = ver?.governmentIdStatus == VerificationStatus.VERIFIED,
                onClick = onOpenIdVerification
            )
            VerificationCentreRow(
                icon = Icons.Default.DriveEta,
                title = "Driver's License",
                subtitle = "Required to publish intercity rides",
                verified = ver?.driverLicenseStatus == VerificationStatus.VERIFIED,
                onClick = onOpenIdVerification
            )
            VerificationCentreRow(
                icon = Icons.Default.PhoneAndroid,
                title = "Phone Number",
                subtitle = user?.phone ?: "+1 (415) 890-4421",
                verified = ver?.phoneVerified ?: true,
                onClick = onOpenPhoneEmailVerification
            )
            VerificationCentreRow(
                icon = Icons.Default.Email,
                title = "Email Address",
                subtitle = user?.email ?: "daniel.carter@rideflow.app",
                verified = ver?.emailVerified ?: true,
                onClick = onOpenPhoneEmailVerification
            )
            VerificationCentreRow(
                icon = Icons.Default.Face,
                title = "Selfie Liveness Check",
                subtitle = "Quick facial match with your ID",
                verified = ver?.selfieStatus == VerificationStatus.VERIFIED,
                onClick = onOpenIdVerification
            )
        }
    }
}

@Composable
private fun VerificationCentreRow(
    icon: ImageVector,
    title: String,
    subtitle: String,
    verified: Boolean,
    onClick: () -> Unit
) {
    RideFlowCard(onClick = onClick) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier.size(42.dp).clip(RoundedCornerShape(12.dp)).background(RideFlowColors.SoftBlueTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = RideFlowColors.RoyalBlue)
            }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleSmall)
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }
            StatusPill(
                text = if (verified) "Verified" else "Verify",
                backgroundColor = if (verified) RideFlowColors.EmeraldTint else RideFlowColors.AmberTint,
                contentColor = if (verified) RideFlowColors.Emerald else RideFlowColors.Amber
            )
        }
    }
}

/**
 * Screen 57: Vehicle Management
 */
@Composable
fun VehicleManagementScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit
) {
    val vehicles by viewModel.vehicles.collectAsStateWithLifecycle()
    var showAddForm by remember { mutableStateOf(false) }
    var make by remember { mutableStateOf("") }
    var model by remember { mutableStateOf("") }
    var plate by remember { mutableStateOf("") }
    var color by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Vehicles", onBack = onBack)

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item { Text("Your Saved Cars", style = MaterialTheme.typography.titleMedium) }
            items(vehicles) { v ->
                RideFlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        VehicleShowcaseGraphic(modifier = Modifier.size(width = 76.dp, height = 46.dp))
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text("${v.displayName} (${v.year})", style = MaterialTheme.typography.titleMedium)
                            Text("${v.color} • ${v.licensePlate}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                        if (v.isDefault) {
                            StatusPill("Default", RideFlowColors.SoftBlueTint, RideFlowColors.RoyalBlue)
                        } else {
                            TextButton(onClick = { viewModel.setDefaultVehicle(v.id) }) {
                                Text("Set Default", style = MaterialTheme.typography.labelSmall)
                            }
                        }
                    }
                }
            }

            if (showAddForm) {
                item {
                    RideFlowCard {
                        Text("Add New Vehicle", style = MaterialTheme.typography.titleMedium)
                        Spacer(Modifier.height(10.dp))
                        RideFlowTextField(make, { make = it }, "Make", "Honda")
                        Spacer(Modifier.height(8.dp))
                        RideFlowTextField(model, { model = it }, "Model", "Accord")
                        Spacer(Modifier.height(8.dp))
                        RideFlowTextField(color, { color = it }, "Color", "Pearl White")
                        Spacer(Modifier.height(8.dp))
                        RideFlowTextField(plate, { plate = it }, "License Plate", "9RFL880")
                        Spacer(Modifier.height(12.dp))
                        RideFlowPrimaryButton(
                            text = "Save Vehicle",
                            style = ButtonStyle.ROYAL_BLUE,
                            onClick = {
                                viewModel.addVehicle(make, model, 2025, color, plate, CarType.SEDAN)
                                make = ""; model = ""; plate = ""; color = ""
                                showAddForm = false
                            }
                        )
                    }
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = if (showAddForm) "Close Form" else "Add New Vehicle",
                style = ButtonStyle.DEEP_NAVY,
                icon = Icons.Default.Add,
                onClick = { showAddForm = !showAddForm }
            )
        }
    }
}

/**
 * Screen 58: Ratings & Reviews List
 */
@Composable
fun RatingsReviewsListScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit,
    onWriteReview: () -> Unit
) {
    val reviews by viewModel.reviews.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(
            title = "Ratings",
            onBack = onBack,
            trailing = {
                TextButton(onClick = onWriteReview) {
                    Text("Write", color = RideFlowColors.RoyalBlue)
                }
            }
        )

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            items(reviews) { rev ->
                RideFlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        UserAvatarBadge(initials = rev.reviewerInitials, size = 42.dp)
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text(rev.reviewerName, style = MaterialTheme.typography.titleSmall)
                            Row {
                                repeat(rev.rating) {
                                    Icon(Icons.Default.Star, contentDescription = null, tint = RideFlowColors.Amber, modifier = Modifier.size(14.dp))
                                }
                            }
                        }
                        Text(rev.dateLabel, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                    }
                    Spacer(Modifier.height(10.dp))
                    Text(rev.comment, style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextSecondary)
                    if (rev.tags.isNotEmpty()) {
                        Spacer(Modifier.height(10.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            rev.tags.take(3).forEach { tag ->
                                StatusPill(tag, RideFlowColors.SoftBlueTint, RideFlowColors.RoyalBlue)
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * Screen 59: Write a Review
 */
@Composable
fun WriteReviewScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit
) {
    var starRating by remember { mutableIntStateOf(5) }
    val availableTags = listOf("Punctual", "Safe Driver", "Clean Car", "Friendly", "Comfortable")
    var selectedTags by remember { mutableStateOf(setOf("Punctual", "Clean Car")) }
    var feedback by remember { mutableStateOf("") }
    var privateNote by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Write a Review", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                Text("Rate your trip experience", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(12.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    (1..5).forEach { star ->
                        Icon(
                            imageVector = Icons.Default.Star,
                            contentDescription = "$star stars",
                            tint = if (star <= starRating) RideFlowColors.Amber else RideFlowColors.Border,
                            modifier = Modifier
                                .size(42.dp)
                                .clickable { starRating = star }
                        )
                    }
                }
            }

            Column {
                Text("Tags", style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    availableTags.take(3).forEach { tag ->
                        val active = tag in selectedTags
                        FilterChip(
                            selected = active,
                            onClick = { selectedTags = if (active) selectedTags - tag else selectedTags + tag },
                            label = { Text(tag) }
                        )
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    availableTags.drop(3).forEach { tag ->
                        val active = tag in selectedTags
                        FilterChip(
                            selected = active,
                            onClick = { selectedTags = if (active) selectedTags - tag else selectedTags + tag },
                            label = { Text(tag) }
                        )
                    }
                }
            }

            RideFlowTextField(
                value = feedback,
                onValueChange = { feedback = it },
                label = "Your Feedback",
                placeholder = "Share how the ride went...",
                singleLine = false,
                minLines = 3
            )

            RideFlowTextField(
                value = privateNote,
                onValueChange = { privateNote = it },
                label = "Private Note (Optional)",
                placeholder = "Only visible to the driver",
                singleLine = false,
                minLines = 2
            )
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Submit",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.submitReview(starRating, selectedTags.toList(), feedback, privateNote, onBack)
                }
            )
        }
    }
}
