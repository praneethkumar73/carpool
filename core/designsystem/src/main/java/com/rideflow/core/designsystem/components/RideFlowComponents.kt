package com.rideflow.core.designsystem.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.rideflow.core.designsystem.theme.RideFlowColors

enum class ButtonStyle {
    ROYAL_BLUE,
    DEEP_NAVY,
    EMERALD,
    DANGER_RED
}

@Composable
fun RideFlowLogoMark(
    modifier: Modifier = Modifier,
    size: Dp = 64.dp
) {
    Canvas(modifier = modifier.size(size)) {
        val w = this.size.width
        val h = this.size.height
        val strokeWidth = w * 0.14f

        val topRibbon = Path().apply {
            moveTo(w * 0.18f, h * 0.42f)
            lineTo(w * 0.48f, h * 0.16f)
            lineTo(w * 0.82f, h * 0.48f)
            lineTo(w * 0.62f, h * 0.66f)
        }
        drawPath(
            path = topRibbon,
            brush = Brush.linearGradient(
                listOf(RideFlowColors.SkyAccent, RideFlowColors.RoyalBlue),
                start = Offset(0f, 0f),
                end = Offset(w, h)
            ),
            style = Stroke(width = strokeWidth, cap = StrokeCap.Round, join = StrokeJoin.Round)
        )

        val bottomRibbon = Path().apply {
            moveTo(w * 0.82f, h * 0.58f)
            lineTo(w * 0.52f, h * 0.84f)
            lineTo(w * 0.18f, h * 0.52f)
            lineTo(w * 0.38f, h * 0.34f)
        }
        drawPath(
            path = bottomRibbon,
            brush = Brush.linearGradient(
                listOf(RideFlowColors.RoyalBlue, RideFlowColors.SkyAccent),
                start = Offset(0f, h),
                end = Offset(w, 0f)
            ),
            style = Stroke(width = strokeWidth, cap = StrokeCap.Round, join = StrokeJoin.Round)
        )
    }
}

@Composable
fun RideFlowTopBar(
    title: String,
    onBack: (() -> Unit)? = null,
    isCloseIcon: Boolean = false,
    subtitle: String? = null,
    trailing: (@Composable () -> Unit)? = null,
    containerColor: Color = RideFlowColors.Surface
) {
    Surface(
        color = containerColor,
        modifier = Modifier.fillMaxWidth()
    ) {
        Column {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .statusBarsPadding()
                    .height(56.dp)
                    .padding(horizontal = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (onBack != null) {
                    IconButton(onClick = onBack) {
                        Icon(
                            imageVector = if (isCloseIcon) Icons.Default.Close else Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "Back",
                            tint = RideFlowColors.TextPrimary
                        )
                    }
                } else {
                    Spacer(Modifier.width(48.dp))
                }

                Column(
                    modifier = Modifier.weight(1f),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = title,
                        style = MaterialTheme.typography.titleLarge,
                        color = RideFlowColors.TextPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    if (!subtitle.isNullOrBlank()) {
                        Text(
                            text = subtitle,
                            style = MaterialTheme.typography.labelMedium,
                            color = RideFlowColors.RoyalBlue
                        )
                    }
                }

                if (trailing != null) {
                    Box(modifier = Modifier.widthIn(min = 48.dp), contentAlignment = Alignment.CenterEnd) {
                        trailing()
                    }
                } else {
                    Spacer(Modifier.width(48.dp))
                }
            }
            HorizontalDivider(color = RideFlowColors.Border.copy(alpha = 0.7f))
        }
    }
}

@Composable
fun RideFlowPrimaryButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    style: ButtonStyle = ButtonStyle.DEEP_NAVY,
    enabled: Boolean = true,
    icon: ImageVector? = null
) {
    val bgColor = when (style) {
        ButtonStyle.ROYAL_BLUE -> RideFlowColors.RoyalBlue
        ButtonStyle.DEEP_NAVY -> RideFlowColors.DeepNavy
        ButtonStyle.EMERALD -> RideFlowColors.Emerald
        ButtonStyle.DANGER_RED -> RideFlowColors.DangerRed
    }
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = modifier
            .fillMaxWidth()
            .height(52.dp),
        shape = RoundedCornerShape(12.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = bgColor,
            contentColor = Color.White,
            disabledContainerColor = RideFlowColors.Border,
            disabledContentColor = RideFlowColors.TextMuted
        )
    ) {
        if (icon != null) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(8.dp))
        }
        Text(text = text, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
fun RideFlowOutlinedButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    icon: ImageVector? = null,
    borderColor: Color = RideFlowColors.Border,
    contentColor: Color = RideFlowColors.TextPrimary
) {
    OutlinedButton(
        onClick = onClick,
        modifier = modifier
            .fillMaxWidth()
            .height(50.dp),
        shape = RoundedCornerShape(12.dp),
        border = BorderStroke(1.dp, borderColor),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = contentColor)
    ) {
        if (icon != null) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(8.dp))
        }
        Text(text = text, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
fun RideFlowTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    placeholder: String = "",
    modifier: Modifier = Modifier,
    leadingIcon: ImageVector? = null,
    trailingIcon: (@Composable () -> Unit)? = null,
    singleLine: Boolean = true,
    minLines: Int = 1,
    readOnly: Boolean = false,
    visualTransformation: VisualTransformation = VisualTransformation.None,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default
) {
    Column(modifier = modifier.fillMaxWidth()) {
        if (label.isNotBlank()) {
            Text(
                text = label,
                style = MaterialTheme.typography.titleSmall,
                color = RideFlowColors.TextPrimary,
                fontWeight = FontWeight.Medium
            )
            Spacer(Modifier.height(6.dp))
        }
        OutlinedTextField(
            value = value,
            onValueChange = onValueChange,
            modifier = Modifier.fillMaxWidth(),
            placeholder = {
                Text(placeholder, color = RideFlowColors.TextMuted, style = MaterialTheme.typography.bodyMedium)
            },
            leadingIcon = leadingIcon?.let { icon ->
                { Icon(icon, contentDescription = null, tint = RideFlowColors.TextSecondary, modifier = Modifier.size(20.dp)) }
            },
            trailingIcon = trailingIcon,
            singleLine = singleLine,
            minLines = minLines,
            readOnly = readOnly,
            visualTransformation = visualTransformation,
            keyboardOptions = keyboardOptions,
            shape = RoundedCornerShape(12.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedContainerColor = RideFlowColors.Surface,
                unfocusedContainerColor = RideFlowColors.Surface,
                focusedBorderColor = RideFlowColors.RoyalBlue,
                unfocusedBorderColor = RideFlowColors.Border,
                focusedTextColor = RideFlowColors.TextPrimary,
                unfocusedTextColor = RideFlowColors.TextPrimary
            )
        )
    }
}

@Composable
fun RideFlowCard(
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
    containerColor: Color = RideFlowColors.Surface,
    borderColor: Color = RideFlowColors.Border,
    contentPadding: PaddingValues = PaddingValues(16.dp),
    content: @Composable ColumnScope.() -> Unit
) {
    val cardModifier = if (onClick != null) modifier.clickable(onClick = onClick) else modifier
    Surface(
        modifier = cardModifier.fillMaxWidth(),
        shape = RoundedCornerShape(16.dp),
        color = containerColor,
        border = BorderStroke(1.dp, borderColor),
        shadowElevation = 1.dp
    ) {
        Column(modifier = Modifier.padding(contentPadding), content = content)
    }
}

@Composable
fun SelectableOptionCard(
    title: String,
    subtitle: String? = null,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    leadingIcon: ImageVector? = null,
    iconTint: Color = if (selected) RideFlowColors.RoyalBlue else RideFlowColors.TextSecondary,
    trailing: (@Composable () -> Unit)? = null
) {
    Surface(
        modifier = modifier
            .fillMaxWidth()
            .clickable(onClick = onClick),
        shape = RoundedCornerShape(14.dp),
        color = if (selected) RideFlowColors.SoftBlueTint else RideFlowColors.Surface,
        border = BorderStroke(
            width = if (selected) 1.5.dp else 1.dp,
            color = if (selected) RideFlowColors.RoyalBlue else RideFlowColors.Border
        )
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 14.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            if (leadingIcon != null) {
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (selected) RideFlowColors.RoyalBlue.copy(alpha = 0.12f) else RideFlowColors.SurfaceVariant),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(leadingIcon, contentDescription = null, tint = iconTint, modifier = Modifier.size(20.dp))
                }
                Spacer(Modifier.width(12.dp))
            }
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleMedium,
                    color = RideFlowColors.TextPrimary
                )
                if (!subtitle.isNullOrBlank()) {
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = subtitle,
                        style = MaterialTheme.typography.bodySmall,
                        color = RideFlowColors.TextSecondary
                    )
                }
            }
            if (trailing != null) {
                trailing()
            } else {
                RadioButton(
                    selected = selected,
                    onClick = onClick,
                    colors = RadioButtonDefaults.colors(selectedColor = RideFlowColors.RoyalBlue)
                )
            }
        }
    }
}

@Composable
fun UserAvatarBadge(
    initials: String,
    modifier: Modifier = Modifier,
    size: Dp = 46.dp,
    isVerified: Boolean = false,
    isOnline: Boolean = false,
    backgroundColor: Color = RideFlowColors.SoftBlueTint
) {
    Box(modifier = modifier.size(size)) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .clip(CircleShape)
                .background(backgroundColor)
                .border(1.5.dp, RideFlowColors.SoftBlueBorder, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = initials.take(2).uppercase(),
                fontWeight = FontWeight.Bold,
                fontSize = (size.value * 0.36f).sp,
                color = RideFlowColors.RoyalBlueDark
            )
        }
        if (isVerified) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .size(size * 0.34f)
                    .clip(CircleShape)
                    .background(RideFlowColors.RoyalBlue)
                    .border(1.5.dp, Color.White, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Check, contentDescription = "Verified", tint = Color.White, modifier = Modifier.size(size * 0.2f))
            }
        } else if (isOnline) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .size(size * 0.28f)
                    .clip(CircleShape)
                    .background(RideFlowColors.Emerald)
                    .border(1.5.dp, Color.White, CircleShape)
            )
        }
    }
}

@Composable
fun StatusPill(
    text: String,
    backgroundColor: Color,
    contentColor: Color,
    modifier: Modifier = Modifier
) {
    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(50),
        color = backgroundColor
    ) {
        Text(
            text = text,
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            style = MaterialTheme.typography.labelSmall,
            fontWeight = FontWeight.SemiBold,
            color = contentColor
        )
    }
}

enum class BottomNavTab {
    HOME,
    SEARCH,
    PUBLISH,
    CHAT,
    PROFILE
}

@Composable
fun RideFlowBottomBar(
    selectedTab: BottomNavTab,
    onSelectTab: (BottomNavTab) -> Unit,
    useNavyFab: Boolean = false
) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
    ) {
        Surface(
            modifier = Modifier
                .fillMaxWidth()
                .height(68.dp)
                .align(Alignment.BottomCenter),
            color = RideFlowColors.Surface,
            shadowElevation = 10.dp,
            border = BorderStroke(0.5.dp, RideFlowColors.Border)
        ) {
            Row(
                modifier = Modifier.fillMaxSize().padding(horizontal = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceAround
            ) {
                BottomBarItem(
                    icon = Icons.Default.Home,
                    label = "Home",
                    selected = selectedTab == BottomNavTab.HOME,
                    onClick = { onSelectTab(BottomNavTab.HOME) }
                )
                BottomBarItem(
                    icon = Icons.Default.Search,
                    label = "Rides",
                    selected = selectedTab == BottomNavTab.SEARCH,
                    onClick = { onSelectTab(BottomNavTab.SEARCH) }
                )
                Spacer(Modifier.width(56.dp))
                BottomBarItem(
                    icon = Icons.Default.ChatBubbleOutline,
                    label = "Inbox",
                    selected = selectedTab == BottomNavTab.CHAT,
                    onClick = { onSelectTab(BottomNavTab.CHAT) }
                )
                BottomBarItem(
                    icon = Icons.Default.PersonOutline,
                    label = "Profile",
                    selected = selectedTab == BottomNavTab.PROFILE,
                    onClick = { onSelectTab(BottomNavTab.PROFILE) }
                )
            }
        }

        // Elevated center circular "+" FAB matching Screens 11, 36, and 54
        Box(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .offset(y = (-14).dp)
                .size(56.dp)
                .shadow(8.dp, CircleShape)
                .clip(CircleShape)
                .background(if (useNavyFab) RideFlowColors.DeepNavy else RideFlowColors.RoyalBlue)
                .border(3.dp, Color.White, CircleShape)
                .clickable { onSelectTab(BottomNavTab.PUBLISH) },
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = Icons.Default.Add,
                contentDescription = "Publish Ride",
                tint = Color.White,
                modifier = Modifier.size(28.dp)
            )
        }
    }
}

@Composable
private fun BottomBarItem(
    icon: ImageVector,
    label: String,
    selected: Boolean,
    onClick: () -> Unit
) {
    val tint = if (selected) RideFlowColors.RoyalBlue else RideFlowColors.TextMuted
    Column(
        modifier = Modifier
            .clip(RoundedCornerShape(10.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Icon(icon, contentDescription = label, tint = tint, modifier = Modifier.size(22.dp))
        Spacer(Modifier.height(2.dp))
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = tint,
            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal
        )
    }
}
