package com.rideflow.feature.profile

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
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
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.ReportIssueType

/**
 * Screen 60: Safety Centre
 */
@Composable
fun SafetyCentreScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit,
    onOpenEmergencyAssistance: () -> Unit,
    onOpenReportUser: () -> Unit
) {
    val liveShared by viewModel.liveLocationShared.collectAsStateWithLifecycle()
    val contacts by viewModel.emergencyContacts.collectAsStateWithLifecycle()
    var showAddContact by remember { mutableStateOf(false) }
    var name by remember { mutableStateOf("") }
    var phone by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Safety Centre", onBack = onBack)

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            SafetyCardRow(
                icon = Icons.Default.ContactPhone,
                tint = RideFlowColors.RoyalBlue,
                title = "Emergency Contacts (${contacts.size})",
                subtitle = contacts.joinToString { it.name }.ifBlank { "Add trusted family or friends" },
                onClick = { showAddContact = !showAddContact }
            )

            if (showAddContact) {
                RideFlowCard {
                    RideFlowTextField(name, { name = it }, "Contact Name", "Sarah Carter")
                    Spacer(Modifier.height(8.dp))
                    RideFlowTextField(phone, { phone = it }, "Phone Number", "+1 (415) 555-0199")
                    Spacer(Modifier.height(10.dp))
                    RideFlowPrimaryButton(
                        text = "Add Contact",
                        style = ButtonStyle.ROYAL_BLUE,
                        onClick = {
                            viewModel.addEmergencyContact(name, "Trusted Contact", phone)
                            name = ""; phone = ""; showAddContact = false
                        }
                    )
                }
            }

            SafetyCardRow(
                icon = Icons.Default.Sos,
                tint = RideFlowColors.DangerRed,
                title = "Emergency Assistance / SOS",
                subtitle = "Direct 911, ambulance & 24/7 RideFlow Safety Line",
                onClick = onOpenEmergencyAssistance
            )

            RideFlowCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier.size(42.dp).clip(RoundedCornerShape(12.dp)).background(RideFlowColors.SoftBlueTint),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Default.ShareLocation, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text("Share Live Location", style = MaterialTheme.typography.titleSmall)
                        Text("Automatically share active trip map with emergency contacts", style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                    Switch(checked = liveShared, onCheckedChange = viewModel::toggleLiveLocation)
                }
            }

            SafetyCardRow(
                icon = Icons.Default.Flag,
                tint = RideFlowColors.Amber,
                title = "Report a User or Ride",
                subtitle = "Confidential trust & safety review team",
                onClick = onOpenReportUser
            )

            SafetyCardRow(
                icon = Icons.Default.GppGood,
                tint = RideFlowColors.Emerald,
                title = "Community Safety Guidelines",
                subtitle = "Verified profiles, seatbelts & respectful conduct",
                onClick = {}
            )
        }
    }
}

@Composable
private fun SafetyCardRow(
    icon: ImageVector,
    tint: Color,
    title: String,
    subtitle: String,
    onClick: () -> Unit
) {
    RideFlowCard(onClick = onClick) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier.size(42.dp).clip(RoundedCornerShape(12.dp)).background(tint.copy(alpha = 0.12f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = tint)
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
 * Screen 61: Emergency Assistance
 */
@Composable
fun EmergencyAssistanceScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit
) {
    var sosTriggered by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Emergency Assistance", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(
                "In case of an immediate road or personal emergency, contact local authorities or activate RideFlow SOS below to share your live GPS coordinates.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary
            )

            EmergencyLineCard(Icons.Default.LocalPolice, RideFlowColors.RoyalBlue, "Police", "Emergency Dispatch • 911")
            EmergencyLineCard(Icons.Default.MedicalServices, RideFlowColors.DangerRed, "Ambulance", "Medical Response • 911")
            EmergencyLineCard(Icons.Default.SupportAgent, RideFlowColors.DeepNavy, "RideFlow 24/7 SOS", "Live Safety Response Team")

            if (sosTriggered) {
                RideFlowCard(containerColor = RideFlowColors.DangerRedTint, borderColor = RideFlowColors.DangerRed) {
                    Text(
                        "SOS Alert Dispatched! Your live location (37.7749, -122.4194) has been sent to your emergency contacts and RideFlow Safety Team.",
                        style = MaterialTheme.typography.bodySmall,
                        color = RideFlowColors.DangerRed
                    )
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = if (sosTriggered) "SOS Active — Help Notified" else "Activate SOS",
                style = ButtonStyle.DANGER_RED,
                icon = Icons.Default.Warning,
                onClick = { viewModel.activateSos { sosTriggered = true } }
            )
        }
    }
}

@Composable
private fun EmergencyLineCard(icon: ImageVector, tint: Color, title: String, subtitle: String) {
    RideFlowCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)).background(tint.copy(alpha = 0.12f)),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = tint)
            }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }
            Icon(Icons.Default.Call, contentDescription = "Call", tint = tint)
        }
    }
}

/**
 * Screen 62: Report User / Ride
 */
@Composable
fun ReportUserRideScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit
) {
    var selectedIssue by remember { mutableStateOf(ReportIssueType.SAFETY_CONCERN) }
    var rideRef by remember { mutableStateOf("SF → LA • Jun 15, 2026") }
    var details by remember { mutableStateOf("") }
    var evidence by remember { mutableStateOf("") }
    var submitted by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Report User / Ride", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text("Issue Type", style = MaterialTheme.typography.titleMedium)
            ReportIssueType.entries.forEach { issue ->
                SelectableOptionCard(
                    title = issue.label,
                    selected = selectedIssue == issue,
                    onClick = { selectedIssue = issue }
                )
            }

            RideFlowTextField(rideRef, { rideRef = it }, "Related Ride / Member", "Ride ID or member name")
            RideFlowTextField(evidence, { evidence = it }, "Evidence Note (Optional)", "Screenshot reference or plate number")
            RideFlowTextField(
                value = details,
                onValueChange = { details = it },
                label = "Submit Details",
                placeholder = "Describe what happened so our trust team can assist...",
                singleLine = false,
                minLines = 3
            )

            if (submitted) {
                RideFlowCard(containerColor = RideFlowColors.EmeraldTint) {
                    Text("Report received. Our Trust & Safety team will follow up within 2 hours.", color = Color(0xFF065F46), style = MaterialTheme.typography.bodySmall)
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Submit",
                style = ButtonStyle.DEEP_NAVY,
                onClick = {
                    viewModel.submitSafetyReport(selectedIssue, rideRef, details, evidence) { submitted = true }
                }
            )
        }
    }
}

/**
 * Screen 63: Help Centre & FAQ
 */
@Composable
fun HelpCentreFaqScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit
) {
    val articles by viewModel.faqArticles.collectAsStateWithLifecycle()
    var query by remember { mutableStateOf("") }
    var expandedId by remember { mutableStateOf<String?>(articles.firstOrNull()?.id) }

    val filtered = articles.filter {
        query.isBlank() || it.question.contains(query, ignoreCase = true) || it.answer.contains(query, ignoreCase = true)
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Help Centre", onBack = onBack)

        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                RideFlowTextField(
                    value = query,
                    onValueChange = { query = it },
                    label = "",
                    placeholder = "Search help articles...",
                    leadingIcon = Icons.Default.Search
                )
            }

            items(filtered) { faq ->
                val isExpanded = expandedId == faq.id
                RideFlowCard(onClick = { expandedId = if (isExpanded) null else faq.id }) {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(faq.category, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.RoyalBlue)
                            Spacer(Modifier.height(2.dp))
                            Text(faq.question, style = MaterialTheme.typography.titleSmall)
                        }
                        Icon(
                            if (isExpanded) Icons.Default.ExpandLess else Icons.Default.ExpandMore,
                            contentDescription = null,
                            tint = RideFlowColors.TextMuted
                        )
                    }
                    if (isExpanded) {
                        Spacer(Modifier.height(10.dp))
                        Text(faq.answer, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
                    }
                }
            }
        }
    }
}

/**
 * Screen 64: Settings & Account Deletion
 */
@Composable
fun SettingsScreen(
    viewModel: ProfileViewModel,
    onBack: () -> Unit,
    onLoggedOut: () -> Unit
) {
    var pushEnabled by remember { mutableStateOf(true) }
    var marketingEnabled by remember { mutableStateOf(false) }
    var showDeleteDialog by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Background)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Settings", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            RideFlowCard {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Notifications, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Text("Push Notifications", style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                    Switch(checked = pushEnabled, onCheckedChange = { pushEnabled = it })
                }
                HorizontalDivider(modifier = Modifier.padding(vertical = 10.dp), color = RideFlowColors.Border)
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Campaign, contentDescription = null, tint = RideFlowColors.RoyalBlue)
                    Spacer(Modifier.width(12.dp))
                    Text("Trip Offers & Updates", style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                    Switch(checked = marketingEnabled, onCheckedChange = { marketingEnabled = it })
                }
            }

            SettingsSimpleRow(Icons.Default.Lock, "Privacy & Data Controls", "Manage permissions & location data") {}
            SettingsSimpleRow(Icons.Default.Language, "Language", "English (US)") {}
            SettingsSimpleRow(Icons.Default.Description, "Terms & Legal Consent", "Version 2026.1") {}

            Spacer(Modifier.height(6.dp))

            RideFlowOutlinedButton(
                text = "Log Out",
                icon = Icons.Default.Logout,
                onClick = { viewModel.logout(onLoggedOut) }
            )
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 14.dp)) {
            RideFlowPrimaryButton(
                text = "Delete Account",
                style = ButtonStyle.DANGER_RED,
                icon = Icons.Default.DeleteForever,
                onClick = { showDeleteDialog = true }
            )
        }
    }

    if (showDeleteDialog) {
        AlertDialog(
            onDismissRequest = { showDeleteDialog = false },
            title = { Text("Delete Account?") },
            text = { Text("This permanently deletes your RideFlow profile, saved vehicles, and trip history. This action cannot be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    showDeleteDialog = false
                    viewModel.deleteAccount(onLoggedOut)
                }) {
                    Text("Delete", color = RideFlowColors.DangerRed)
                }
            },
            dismissButton = {
                TextButton(onClick = { showDeleteDialog = false }) { Text("Cancel") }
            }
        )
    }
}

@Composable
private fun SettingsSimpleRow(icon: ImageVector, title: String, subtitle: String, onClick: () -> Unit) {
    RideFlowCard(onClick = onClick) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, contentDescription = null, tint = RideFlowColors.DeepNavy)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleSmall)
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }
            Icon(Icons.Default.ChevronRight, contentDescription = null, tint = RideFlowColors.TextMuted)
        }
    }
}
