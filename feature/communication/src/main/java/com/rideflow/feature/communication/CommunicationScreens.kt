package com.rideflow.feature.communication

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.NotificationCategory

/**
 * Screen 50: Chat List / Inbox
 */
@Composable
fun ChatListScreen(
    viewModel: CommunicationViewModel,
    onOpenThread: (String) -> Unit,
    onNavigateTab: (BottomNavTab) -> Unit
) {
    val threads by viewModel.threads.collectAsStateWithLifecycle()
    var query by remember { mutableStateOf("") }
    val filtered = threads.filter {
        query.isBlank() || it.participantName.contains(query, ignoreCase = true) || it.lastMessage.contains(query, ignoreCase = true)
    }

    Scaffold(
        containerColor = RideFlowColors.Surface,
        topBar = { RideFlowTopBar(title = "Chat") },
        bottomBar = {
            RideFlowBottomBar(
                selectedTab = BottomNavTab.CHAT,
                onSelectTab = onNavigateTab,
                useNavyFab = false
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
        ) {
            Box(modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp)) {
                RideFlowTextField(
                    value = query,
                    onValueChange = { query = it },
                    label = "",
                    placeholder = "Search conversations...",
                    leadingIcon = Icons.Default.Search
                )
            }

            LazyColumn(modifier = Modifier.fillMaxSize()) {
                items(filtered) { thread ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { onOpenThread(thread.id) }
                            .padding(horizontal = 16.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        UserAvatarBadge(
                            initials = thread.participantInitials,
                            size = 48.dp,
                            isOnline = thread.isOnline
                        )
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(thread.participantName, style = MaterialTheme.typography.titleMedium)
                                Text(thread.lastTimestamp, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                            }
                            Spacer(Modifier.height(3.dp))
                            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    thread.lastMessage,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = RideFlowColors.TextSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                if (thread.unreadCount > 0) {
                                    Spacer(Modifier.width(8.dp))
                                    Box(
                                        modifier = Modifier
                                            .size(20.dp)
                                            .clip(CircleShape)
                                            .background(RideFlowColors.RoyalBlue),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Text(
                                            thread.unreadCount.toString(),
                                            style = MaterialTheme.typography.labelSmall,
                                            color = Color.White,
                                            fontWeight = FontWeight.Bold
                                        )
                                    }
                                }
                            }
                        }
                    }
                    HorizontalDivider(modifier = Modifier.padding(horizontal = 16.dp), color = RideFlowColors.Border.copy(alpha = 0.6f))
                }
            }
        }
    }
}

/**
 * Screen 51: Chat Conversation
 */
@Composable
fun ChatConversationScreen(
    threadId: String,
    viewModel: CommunicationViewModel,
    onBack: () -> Unit
) {
    val threads by viewModel.threads.collectAsStateWithLifecycle()
    val thread = threads.find { it.id == threadId } ?: threads.firstOrNull()
    val messages by viewModel.observeMessages(threadId).collectAsStateWithLifecycle(emptyList())
    var inputText by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        // Custom conversation top bar matching Screen 51
        Surface(color = RideFlowColors.Surface, shadowElevation = 1.dp) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .statusBarsPadding()
                    .padding(horizontal = 8.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(onClick = onBack) {
                    Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                }
                UserAvatarBadge(initials = thread?.participantInitials ?: "RF", size = 38.dp, isOnline = thread?.isOnline ?: true)
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text(thread?.participantName ?: "RideFlow Member", style = MaterialTheme.typography.titleMedium)
                    Text(thread?.rideSummary ?: "Active Ride", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                }
                IconButton(onClick = {}) {
                    Icon(Icons.Default.Phone, contentDescription = "Call", tint = RideFlowColors.RoyalBlue)
                }
            }
        }

        LazyColumn(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .background(RideFlowColors.Background),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item {
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                    Text("Today", style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                }
            }
            items(messages) { msg ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = if (msg.isFromCurrentUser) Arrangement.End else Arrangement.Start
                ) {
                    Column(horizontalAlignment = if (msg.isFromCurrentUser) Alignment.End else Alignment.Start) {
                        Surface(
                            shape = RoundedCornerShape(
                                topStart = 16.dp,
                                topEnd = 16.dp,
                                bottomStart = if (msg.isFromCurrentUser) 16.dp else 4.dp,
                                bottomEnd = if (msg.isFromCurrentUser) 4.dp else 16.dp
                            ),
                            color = if (msg.isFromCurrentUser) RideFlowColors.RoyalBlue else RideFlowColors.Surface,
                            shadowElevation = 1.dp,
                            modifier = Modifier.widthIn(max = 270.dp)
                        ) {
                            Text(
                                text = msg.content,
                                color = if (msg.isFromCurrentUser) Color.White else RideFlowColors.TextPrimary,
                                style = MaterialTheme.typography.bodyMedium,
                                modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp)
                            )
                        }
                        Spacer(Modifier.height(3.dp))
                        Text(msg.timestamp, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                    }
                }
            }
        }

        // Bottom composer matching Screen 51
        Surface(color = RideFlowColors.Surface, shadowElevation = 6.dp) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(onClick = {}) {
                    Icon(Icons.Default.AttachFile, contentDescription = "Attach", tint = RideFlowColors.TextSecondary)
                }
                OutlinedTextField(
                    value = inputText,
                    onValueChange = { inputText = it },
                    placeholder = { Text("Type a message...", style = MaterialTheme.typography.bodyMedium) },
                    singleLine = true,
                    shape = RoundedCornerShape(24.dp),
                    modifier = Modifier.weight(1f),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedContainerColor = RideFlowColors.Background,
                        unfocusedContainerColor = RideFlowColors.Background,
                        focusedBorderColor = RideFlowColors.RoyalBlue,
                        unfocusedBorderColor = RideFlowColors.Border
                    )
                )
                Spacer(Modifier.width(8.dp))
                Surface(
                    onClick = {
                        viewModel.sendMessage(threadId, inputText)
                        inputText = ""
                    },
                    modifier = Modifier.size(44.dp),
                    shape = CircleShape,
                    color = RideFlowColors.RoyalBlue
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(Icons.AutoMirrored.Filled.Send, contentDescription = "Send", tint = Color.White, modifier = Modifier.size(20.dp))
                    }
                }
            }
        }
    }
}

/**
 * Screen 52: Push Notifications Center
 */
@Composable
fun PushNotificationsScreen(
    viewModel: CommunicationViewModel,
    onBack: () -> Unit
) {
    val notifications by viewModel.notifications.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(
            title = "Notifications",
            onBack = onBack,
            trailing = {
                TextButton(onClick = viewModel::markAllNotificationsRead) {
                    Text("Read all", color = RideFlowColors.RoyalBlue, style = MaterialTheme.typography.labelMedium)
                }
            }
        )

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            items(notifications) { item ->
                val (icon, tint) = when (item.category) {
                    NotificationCategory.RIDE_UPDATE -> Icons.Default.DirectionsCar to RideFlowColors.RoyalBlue
                    NotificationCategory.BOOKING_ALERT -> Icons.Default.EventAvailable to RideFlowColors.Emerald
                    NotificationCategory.SYSTEM_NOTICE -> Icons.Default.NotificationsActive to RideFlowColors.DeepNavy
                }
                RideFlowCard(
                    onClick = { viewModel.markNotificationRead(item.id) },
                    containerColor = if (item.isRead) RideFlowColors.Surface else RideFlowColors.SoftBlueTint.copy(alpha = 0.55f)
                ) {
                    Row(verticalAlignment = Alignment.Top) {
                        Box(
                            modifier = Modifier
                                .size(40.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(tint.copy(alpha = 0.12f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(20.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(item.title, style = MaterialTheme.typography.titleSmall)
                                Text(item.timestamp, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
                            }
                            Spacer(Modifier.height(4.dp))
                            Text(item.body, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                    }
                }
            }
        }
    }
}

/**
 * Screen 53: Ride Alerts Setup
 */
@Composable
fun RideAlertsSetupScreen(
    viewModel: CommunicationViewModel,
    onBack: () -> Unit
) {
    val alerts by viewModel.rideAlerts.collectAsStateWithLifecycle()
    var origin by remember { mutableStateOf("San Francisco") }
    var dest by remember { mutableStateOf("San Diego") }
    var maxPrice by remember { mutableStateOf("800") }
    var priceDropGlobal by remember { mutableStateOf(true) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Ride Alerts", onBack = onBack)

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            item {
                RideFlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Default.NotificationsActive, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text("Price Drop Alerts", style = MaterialTheme.typography.titleMedium)
                            Text("Get notified instantly when fares drop on saved routes", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                        Switch(checked = priceDropGlobal, onCheckedChange = { priceDropGlobal = it })
                    }
                }
            }

            item {
                RideFlowCard {
                    Text("Create Route Alert", style = MaterialTheme.typography.titleMedium)
                    Spacer(Modifier.height(12.dp))
                    RideFlowTextField(origin, { origin = it }, "From City", "San Francisco")
                    Spacer(Modifier.height(10.dp))
                    RideFlowTextField(dest, { dest = it }, "To City", "Los Angeles")
                    Spacer(Modifier.height(10.dp))
                    RideFlowTextField(maxPrice, { maxPrice = it }, "Max Price (₹)", "800")
                    Spacer(Modifier.height(14.dp))
                    RideFlowPrimaryButton(
                        text = "Save Ride Alert",
                        style = ButtonStyle.ROYAL_BLUE,
                        onClick = {
                            viewModel.createRideAlert(origin, dest, "Flexible Dates", maxPrice.toDoubleOrNull() ?: 800.0)
                        }
                    )
                }
            }

            item {
                Text("Saved Route Notifications", style = MaterialTheme.typography.titleMedium)
            }

            items(alerts) { alert ->
                RideFlowCard {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("${alert.originCity} → ${alert.destinationCity}", style = MaterialTheme.typography.titleSmall)
                            Text("${alert.dateLabel} • Up to ₹${alert.maxPrice.toInt()}", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                        }
                        Switch(checked = alert.isActive, onCheckedChange = { viewModel.toggleRideAlert(alert.id, it) })
                        IconButton(onClick = { viewModel.deleteRideAlert(alert.id) }) {
                            Icon(Icons.Default.DeleteOutline, contentDescription = "Delete", tint = RideFlowColors.TextMuted)
                        }
                    }
                }
            }
        }
    }
}
