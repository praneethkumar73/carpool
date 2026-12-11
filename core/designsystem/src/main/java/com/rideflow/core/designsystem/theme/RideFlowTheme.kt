package com.rideflow.core.designsystem.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

object RideFlowColors {
    val MidnightNavy = Color(0xFF0F172A)
    val DeepNavy = Color(0xFF141D33)
    val NavySurface = Color(0xFF1E293B)
    val RoyalBlue = Color(0xFF2563EB)
    val RoyalBlueDark = Color(0xFF1D4ED8)
    val SkyAccent = Color(0xFF38BDF8)
    val SoftBlueTint = Color(0xFFEFF6FF)
    val SoftBlueBorder = Color(0xFFBFDBFE)
    val Emerald = Color(0xFF22C55E)
    val EmeraldTint = Color(0xFFECFDF5)
    val DangerRed = Color(0xFFEF4444)
    val DangerRedTint = Color(0xFFFEF2F2)
    val Amber = Color(0xFFF59E0B)
    val AmberTint = Color(0xFFFFFBEB)
    val Background = Color(0xFFF8FAFC)
    val Surface = Color(0xFFFFFFFF)
    val SurfaceVariant = Color(0xFFF1F5F9)
    val TextPrimary = Color(0xFF0F172A)
    val TextSecondary = Color(0xFF64748B)
    val TextMuted = Color(0xFF94A3B8)
    val Border = Color(0xFFE2E8F0)
    val Divider = Color(0xFFE2E8F0)
}

private val RideFlowLightScheme = lightColorScheme(
    primary = RideFlowColors.RoyalBlue,
    onPrimary = Color.White,
    primaryContainer = RideFlowColors.SoftBlueTint,
    onPrimaryContainer = RideFlowColors.RoyalBlueDark,
    secondary = RideFlowColors.DeepNavy,
    onSecondary = Color.White,
    secondaryContainer = RideFlowColors.SurfaceVariant,
    onSecondaryContainer = RideFlowColors.TextPrimary,
    tertiary = RideFlowColors.Emerald,
    onTertiary = Color.White,
    background = RideFlowColors.Background,
    onBackground = RideFlowColors.TextPrimary,
    surface = RideFlowColors.Surface,
    onSurface = RideFlowColors.TextPrimary,
    surfaceVariant = RideFlowColors.SurfaceVariant,
    onSurfaceVariant = RideFlowColors.TextSecondary,
    outline = RideFlowColors.Border,
    error = RideFlowColors.DangerRed,
    onError = Color.White
)

private val RideFlowTypography = Typography(
    displaySmall = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 28.sp,
        lineHeight = 34.sp,
        letterSpacing = (-0.5).sp
    ),
    headlineMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 22.sp,
        lineHeight = 28.sp
    ),
    headlineSmall = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 19.sp,
        lineHeight = 25.sp
    ),
    titleLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 17.sp,
        lineHeight = 22.sp
    ),
    titleMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 15.sp,
        lineHeight = 20.sp
    ),
    titleSmall = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 13.sp,
        lineHeight = 18.sp
    ),
    bodyLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 15.sp,
        lineHeight = 22.sp
    ),
    bodyMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 13.sp,
        lineHeight = 19.sp
    ),
    bodySmall = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Normal,
        fontSize = 11.sp,
        lineHeight = 16.sp
    ),
    labelLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 14.sp,
        lineHeight = 20.sp
    ),
    labelMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 12.sp,
        lineHeight = 16.sp
    ),
    labelSmall = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 10.sp,
        lineHeight = 14.sp
    )
)

private val RideFlowShapes = Shapes(
    small = RoundedCornerShape(10.dp),
    medium = RoundedCornerShape(14.dp),
    large = RoundedCornerShape(18.dp),
    extraLarge = RoundedCornerShape(24.dp)
)

@Composable
fun RideFlowTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = RideFlowLightScheme,
        typography = RideFlowTypography,
        shapes = RideFlowShapes,
        content = content
    )
}
