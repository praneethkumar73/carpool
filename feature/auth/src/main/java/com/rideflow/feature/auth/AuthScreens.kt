package com.rideflow.feature.auth

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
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
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.rideflow.core.designsystem.components.*
import com.rideflow.core.designsystem.theme.RideFlowColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Screen 01: Splash Screen (Deep navy background, glowing RideFlow emblem, brand name, tagline)
 */
@Composable
fun SplashScreen(
    viewModel: AuthViewModel,
    onNavigateToOnboarding: () -> Unit,
    onNavigateToLogin: () -> Unit,
    onNavigateToHome: () -> Unit
) {
    val session by viewModel.session.collectAsStateWithLifecycle()

    LaunchedEffect(Unit) {
        delay(1400)
        when {
            session.isAuthenticated -> onNavigateToHome()
            session.hasCompletedOnboarding -> onNavigateToLogin()
            else -> onNavigateToOnboarding()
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
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            RideFlowLogoMark(size = 86.dp)
            Spacer(Modifier.height(20.dp))
            Text(
                text = "RIDEFLOW",
                color = Color.White,
                fontSize = 28.sp,
                fontWeight = FontWeight.Bold,
                letterSpacing = 3.sp
            )
        }
        Text(
            text = "Travel together, travel better",
            color = Color.White.copy(alpha = 0.65f),
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 36.dp)
        )
    }
}

/**
 * Screens 02, 03, 04: Onboarding 1 (Share Journeys), Onboarding 2 (Save Costs & Eco), Onboarding 3 (Verified Members)
 */
@Composable
fun OnboardingScreen(
    viewModel: AuthViewModel,
    initialPage: Int = 0,
    onFinish: () -> Unit
) {
    val pages = listOf(
        Triple(
            "Share Journeys",
            "Connect with trusted drivers and passengers heading your way for comfortable city-to-city travel.",
            0
        ),
        Triple(
            "Save Costs & Eco",
            "Split fuel and toll expenses effortlessly while cutting carbon emissions on every shared trip.",
            1
        ),
        Triple(
            "Verified Members",
            "Government ID checks, phone & email verification, and peer reviews keep every ride safe.",
            2
        )
    )
    val pagerState = rememberPagerState(initialPage = initialPage.coerceIn(0, 2), pageCount = { pages.size })
    val scope = rememberCoroutineScope()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp, vertical = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
            TextButton(onClick = { viewModel.completeOnboarding(onFinish) }) {
                Text("Skip", color = RideFlowColors.TextSecondary)
            }
        }

        HorizontalPager(
            state = pagerState,
            modifier = Modifier.weight(1f)
        ) { page ->
            val (title, body, idx) = pages[page]
            Column(
                modifier = Modifier.fillMaxSize(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center
            ) {
                OnboardingIllustration(pageIndex = idx)
                Spacer(Modifier.height(36.dp))
                Text(
                    text = title,
                    style = MaterialTheme.typography.headlineMedium,
                    color = RideFlowColors.TextPrimary,
                    textAlign = TextAlign.Center
                )
                Spacer(Modifier.height(12.dp))
                Text(
                    text = body,
                    style = MaterialTheme.typography.bodyLarge,
                    color = RideFlowColors.TextSecondary,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(horizontal = 8.dp)
                )
            }
        }

        // 3-dot page indicator matching Screens 02–04
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            repeat(pages.size) { idx ->
                val active = pagerState.currentPage == idx
                Box(
                    modifier = Modifier
                        .height(8.dp)
                        .width(if (active) 24.dp else 8.dp)
                        .clip(CircleShape)
                        .background(if (active) RideFlowColors.RoyalBlue else RideFlowColors.Border)
                )
            }
        }

        Spacer(Modifier.height(28.dp))

        RideFlowPrimaryButton(
            text = if (pagerState.currentPage == 2) "Get Started" else "Next",
            style = ButtonStyle.ROYAL_BLUE,
            onClick = {
                if (pagerState.currentPage < 2) {
                    scope.launch { pagerState.animateScrollToPage(pagerState.currentPage + 1) }
                } else {
                    viewModel.completeOnboarding(onFinish)
                }
            }
        )
        Spacer(Modifier.height(12.dp))
    }
}

/**
 * Screen 05: Login / Sign In
 */
@Composable
fun LoginScreen(
    viewModel: AuthViewModel,
    onLoginSuccess: () -> Unit,
    onNavigateToRegister: () -> Unit,
    onNavigateToForgotPassword: () -> Unit,
    onNavigateToOtp: () -> Unit
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    var email by remember { mutableStateOf("daniel.carter@rideflow.app") }
    var password by remember { mutableStateOf("password123") }
    var showPassword by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .statusBarsPadding()
            .navigationBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp, vertical = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Spacer(Modifier.height(20.dp))
        RideFlowLogoMark(size = 48.dp)
        Spacer(Modifier.height(16.dp))
        Text("Login / Sign In", style = MaterialTheme.typography.headlineMedium, color = RideFlowColors.TextPrimary)
        Spacer(Modifier.height(6.dp))
        Text("Welcome back to RideFlow", style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextSecondary)

        Spacer(Modifier.height(28.dp))

        RideFlowTextField(
            value = email,
            onValueChange = { email = it },
            label = "Email",
            placeholder = "you@example.com",
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email)
        )
        Spacer(Modifier.height(16.dp))

        RideFlowTextField(
            value = password,
            onValueChange = { password = it },
            label = "Password / Phone",
            placeholder = "Enter password",
            visualTransformation = if (showPassword) VisualTransformation.None else PasswordVisualTransformation(),
            trailingIcon = {
                IconButton(onClick = { showPassword = !showPassword }) {
                    Icon(
                        if (showPassword) Icons.Default.VisibilityOff else Icons.Default.Visibility,
                        contentDescription = "Toggle password",
                        tint = RideFlowColors.TextMuted
                    )
                }
            }
        )

        Spacer(Modifier.height(22.dp))

        RideFlowPrimaryButton(
            text = if (uiState.isLoading) "Signing In..." else "Sign In",
            style = ButtonStyle.ROYAL_BLUE,
            enabled = !uiState.isLoading,
            onClick = { viewModel.signInWithEmail(email, password, onLoginSuccess) }
        )

        Spacer(Modifier.height(14.dp))
        TextButton(onClick = onNavigateToForgotPassword) {
            Text("Forgot Password?", color = RideFlowColors.RoyalBlue, fontWeight = FontWeight.Medium)
        }

        Spacer(Modifier.height(12.dp))
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            HorizontalDivider(modifier = Modifier.weight(1f), color = RideFlowColors.Border)
            Text("  OR  ", style = MaterialTheme.typography.labelMedium, color = RideFlowColors.TextMuted)
            HorizontalDivider(modifier = Modifier.weight(1f), color = RideFlowColors.Border)
        }

        Spacer(Modifier.height(20.dp))
        // Social & Phone OTP circular buttons matching Screen 05
        Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            SocialCircleButton(
                label = "OTP",
                bg = RideFlowColors.RoyalBlue,
                contentColor = Color.White,
                onClick = { viewModel.requestOtp("+1 (415) 890-4421", onNavigateToOtp) }
            )
            SocialCircleButton(
                label = "G",
                bg = RideFlowColors.Surface,
                contentColor = RideFlowColors.TextPrimary,
                bordered = true,
                onClick = { viewModel.signInWithGoogle(onLoginSuccess) }
            )
            SocialCircleButton(
                label = "ID",
                bg = RideFlowColors.MidnightNavy,
                contentColor = Color.White,
                onClick = { viewModel.signInWithGoogle(onLoginSuccess) }
            )
        }

        uiState.errorMessage?.let { err ->
            Spacer(Modifier.height(14.dp))
            Text(err, color = RideFlowColors.DangerRed, style = MaterialTheme.typography.bodySmall)
        }

        Spacer(Modifier.height(32.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Don't have an account? ", style = MaterialTheme.typography.bodyMedium, color = RideFlowColors.TextSecondary)
            Text(
                text = "Register",
                style = MaterialTheme.typography.labelLarge,
                color = RideFlowColors.RoyalBlue,
                modifier = Modifier.clickable(onClick = onNavigateToRegister)
            )
        }
    }
}

@Composable
private fun SocialCircleButton(
    label: String,
    bg: Color,
    contentColor: Color,
    bordered: Boolean = false,
    onClick: () -> Unit
) {
    Surface(
        onClick = onClick,
        modifier = Modifier.size(50.dp),
        shape = CircleShape,
        color = bg,
        border = if (bordered) BorderStroke(1.dp, RideFlowColors.Border) else null,
        shadowElevation = 2.dp
    ) {
        Box(contentAlignment = Alignment.Center) {
            Text(label, color = contentColor, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        }
    }
}

/**
 * Screen 06: Registration / Sign Up
 */
@Composable
fun RegisterScreen(
    viewModel: AuthViewModel,
    onBack: () -> Unit,
    onRegistered: () -> Unit
) {
    var firstName by remember { mutableStateOf("") }
    var lastName by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var phone by remember { mutableStateOf("") }
    var city by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var acceptedTerms by remember { mutableStateOf(true) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Registration / Sign Up", subtitle = "Step 1", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            RideFlowTextField(firstName, { firstName = it }, "First Name", "Daniel")
            RideFlowTextField(lastName, { lastName = it }, "Last Name", "Carter")
            RideFlowTextField(email, { email = it }, "Email Address", "daniel@example.com", keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email))
            RideFlowTextField(phone, { phone = it }, "Mobile Number", "+1 (415) 890-4421", keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone))
            RideFlowTextField(city, { city = it }, "City", "San Francisco, CA")
            RideFlowTextField(password, { password = it }, "Password", "Minimum 8 characters", visualTransformation = PasswordVisualTransformation())

            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.clickable { acceptedTerms = !acceptedTerms }
            ) {
                Checkbox(
                    checked = acceptedTerms,
                    onCheckedChange = { acceptedTerms = it },
                    colors = CheckboxDefaults.colors(checkedColor = RideFlowColors.RoyalBlue)
                )
                Text(
                    "I agree to RideFlow Terms of Service & Privacy Policy",
                    style = MaterialTheme.typography.bodySmall,
                    color = RideFlowColors.TextSecondary
                )
            }
        }

        Box(modifier = Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) {
            RideFlowPrimaryButton(
                text = "Sign Up",
                style = ButtonStyle.ROYAL_BLUE,
                enabled = acceptedTerms,
                onClick = {
                    viewModel.register(firstName, lastName, email, phone, city, password, onRegistered)
                }
            )
        }
    }
}

/**
 * Screen 07: Forgot Password
 */
@Composable
fun ForgotPasswordScreen(
    viewModel: AuthViewModel,
    onBack: () -> Unit
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    var email by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Forgot Password", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .padding(horizontal = 24.dp, vertical = 24.dp)
        ) {
            Text(
                "Reset your password",
                style = MaterialTheme.typography.headlineSmall,
                color = RideFlowColors.TextPrimary
            )
            Spacer(Modifier.height(8.dp))
            Text(
                "Enter the email address associated with your RideFlow account and we'll send recovery instructions.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary
            )
            Spacer(Modifier.height(24.dp))
            RideFlowTextField(
                value = email,
                onValueChange = { email = it },
                label = "Email",
                placeholder = "you@example.com",
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email)
            )
            Spacer(Modifier.height(12.dp))
            TextButton(onClick = onBack, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                Text("Back to Login", color = RideFlowColors.RoyalBlue)
            }

            uiState.infoMessage?.let { msg ->
                Spacer(Modifier.height(16.dp))
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = RideFlowColors.EmeraldTint,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(
                        msg,
                        color = Color(0xFF065F46),
                        style = MaterialTheme.typography.bodyMedium,
                        modifier = Modifier.padding(14.dp)
                    )
                }
            }
        }

        Box(modifier = Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) {
            RideFlowPrimaryButton(
                text = "Send Link",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = { viewModel.sendPasswordReset(email) }
            )
        }
    }
}

/**
 * Screen 08: OTP Verification (6 rounded digit boxes, resend link, blue Next/Verify button)
 */
@Composable
fun OtpVerificationScreen(
    viewModel: AuthViewModel,
    onBack: () -> Unit,
    onVerified: () -> Unit
) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    var otpCode by remember { mutableStateOf("428291") }
    var countdown by remember { mutableIntStateOf(30) }

    LaunchedEffect(countdown) {
        if (countdown > 0) {
            delay(1000)
            countdown--
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "OTP Verification", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .padding(horizontal = 24.dp, vertical = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Text(
                "Enter Verification Code",
                style = MaterialTheme.typography.headlineSmall,
                color = RideFlowColors.TextPrimary
            )
            Spacer(Modifier.height(8.dp))
            Text(
                "We sent a 6-digit SMS code to ${uiState.phoneForOtp}",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(28.dp))

            BasicTextField(
                value = otpCode,
                onValueChange = { input -> if (input.length <= 6 && input.all { it.isDigit() }) otpCode = input },
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                decorationBox = {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        repeat(6) { idx ->
                            val char = otpCode.getOrNull(idx)?.toString() ?: ""
                            val focused = idx == otpCode.length.coerceAtMost(5)
                            Box(
                                modifier = Modifier
                                    .size(width = 46.dp, height = 54.dp)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (focused) RideFlowColors.SoftBlueTint else RideFlowColors.Surface)
                                    .border(
                                        width = if (focused) 2.dp else 1.dp,
                                        color = if (focused) RideFlowColors.RoyalBlue else RideFlowColors.Border,
                                        shape = RoundedCornerShape(12.dp)
                                    ),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(
                                    text = char,
                                    style = MaterialTheme.typography.headlineSmall,
                                    color = RideFlowColors.TextPrimary
                                )
                            }
                        }
                    }
                }
            )

            Spacer(Modifier.height(20.dp))
            TextButton(
                enabled = countdown == 0,
                onClick = { countdown = 30 }
            ) {
                Text(
                    if (countdown > 0) "Resend Code in ${countdown}s" else "Resend Code",
                    color = if (countdown == 0) RideFlowColors.RoyalBlue else RideFlowColors.TextMuted
                )
            }

            uiState.errorMessage?.let { err ->
                Spacer(Modifier.height(10.dp))
                Text(err, color = RideFlowColors.DangerRed, style = MaterialTheme.typography.bodySmall)
            }
        }

        Box(modifier = Modifier.padding(horizontal = 24.dp, vertical = 16.dp)) {
            RideFlowPrimaryButton(
                text = "Next",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = { viewModel.verifyOtp(otpCode, onVerified) }
            )
        }
    }
}

/**
 * Screen 09: ID Verification (Camera scanner overlay with framing brackets & circular shutter)
 */
@Composable
fun IdVerificationScreen(
    viewModel: AuthViewModel,
    onBack: () -> Unit,
    onCaptured: () -> Unit
) {
    var selectedDocType by remember { mutableStateOf("ID CARD") }
    var flashOn by remember { mutableStateOf(false) }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF1F242D))
            .statusBarsPadding()
            .navigationBarsPadding()
    ) {
        // Top camera bar
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            IconButton(onClick = onBack) {
                Icon(Icons.Default.Close, contentDescription = "Close", tint = Color.White)
            }
            Text("ID Verification", color = Color.White, style = MaterialTheme.typography.titleMedium)
            IconButton(onClick = { flashOn = !flashOn }) {
                Icon(
                    if (flashOn) Icons.Default.FlashOn else Icons.Default.FlashOff,
                    contentDescription = "Flash",
                    tint = if (flashOn) RideFlowColors.Amber else Color.White
                )
            }
        }

        // Center document alignment viewfinder matching Screen 09
        Column(
            modifier = Modifier.align(Alignment.Center).padding(horizontal = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(210.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(Color(0xFF94A3B8).copy(alpha = 0.25f))
                    .border(2.5.dp, Color.White, RoundedCornerShape(18.dp))
                    .padding(18.dp)
            ) {
                // Realistic ID card silhouette inside frame
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    shape = RoundedCornerShape(12.dp),
                    color = Color(0xFFE2E8F0)
                ) {
                    Row(
                        modifier = Modifier.padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            modifier = Modifier
                                .size(68.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(RideFlowColors.DeepNavy.copy(alpha = 0.16f)),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Default.Person, contentDescription = null, tint = RideFlowColors.DeepNavy, modifier = Modifier.size(40.dp))
                        }
                        Spacer(Modifier.width(14.dp))
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.weight(1f)) {
                            Text(selectedDocType, fontWeight = FontWeight.Bold, fontSize = 12.sp, color = RideFlowColors.RoyalBlue)
                            Box(Modifier.fillMaxWidth(0.85f).height(10.dp).clip(RoundedCornerShape(4.dp)).background(Color(0xFFCBD5E1)))
                            Box(Modifier.fillMaxWidth(0.65f).height(10.dp).clip(RoundedCornerShape(4.dp)).background(Color(0xFFCBD5E1)))
                            Box(Modifier.fillMaxWidth(0.50f).height(10.dp).clip(RoundedCornerShape(4.dp)).background(Color(0xFFCBD5E1)))
                        }
                    }
                }
            }
            Spacer(Modifier.height(16.dp))
            Text(
                "Position the front of your government ID inside the frame",
                color = Color.White.copy(alpha = 0.85f),
                style = MaterialTheme.typography.bodyMedium,
                textAlign = TextAlign.Center
            )
        }

        // Bottom camera controls matching Screen 09
        Column(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .background(Color(0xFF111827))
                .padding(vertical = 20.dp, horizontal = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                listOf("ID CARD", "PASSPORT", "LICENSE").forEach { mode ->
                    val active = selectedDocType == mode
                    Text(
                        text = mode,
                        color = if (active) RideFlowColors.Amber else Color.White.copy(alpha = 0.6f),
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                        modifier = Modifier.clickable { selectedDocType = mode }
                    )
                }
            }
            Spacer(Modifier.height(20.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceEvenly
            ) {
                IconButton(onClick = { viewModel.submitIdVerification(selectedDocType, onCaptured) }) {
                    Icon(Icons.Default.PhotoLibrary, contentDescription = "Gallery", tint = Color.White)
                }
                // Shutter button
                Box(
                    modifier = Modifier
                        .size(72.dp)
                        .clip(CircleShape)
                        .border(4.dp, Color.White, CircleShape)
                        .padding(6.dp)
                        .clip(CircleShape)
                        .background(Color.White)
                        .clickable { viewModel.submitIdVerification(selectedDocType, onCaptured) }
                )
                IconButton(onClick = {}) {
                    Icon(Icons.Default.Cameraswitch, contentDescription = "Flip Camera", tint = Color.White)
                }
            }
        }
    }
}

/**
 * Screen 10: Phone & Email Verification
 */
@Composable
fun PhoneEmailVerificationScreen(
    viewModel: AuthViewModel,
    onBack: () -> Unit,
    onContinue: () -> Unit
) {
    val user by viewModel.currentUser.collectAsStateWithLifecycle()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(RideFlowColors.Surface)
            .navigationBarsPadding()
    ) {
        RideFlowTopBar(title = "Phone & Email Verification", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .padding(horizontal = 20.dp, vertical = 24.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(
                "Verify your contact details to build trust with drivers and passengers.",
                style = MaterialTheme.typography.bodyMedium,
                color = RideFlowColors.TextSecondary
            )

            VerificationStatusCard(
                icon = Icons.Default.Phone,
                title = "Phone Verification",
                subtitle = user?.phone ?: "+1 (415) 890-4421",
                isVerified = user?.verification?.phoneVerified ?: true
            )

            VerificationStatusCard(
                icon = Icons.Default.Email,
                title = "Email Verification",
                subtitle = user?.email ?: "daniel.carter@rideflow.app",
                isVerified = user?.verification?.emailVerified ?: true
            )
        }

        Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 16.dp)) {
            RideFlowPrimaryButton(
                text = "Continue",
                style = ButtonStyle.ROYAL_BLUE,
                onClick = { viewModel.confirmPhoneAndEmailVerification(onContinue) }
            )
        }
    }
}

@Composable
private fun VerificationStatusCard(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    subtitle: String,
    isVerified: Boolean
) {
    RideFlowCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(RideFlowColors.SoftBlueTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(icon, contentDescription = null, tint = RideFlowColors.RoyalBlue)
            }
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleMedium, color = RideFlowColors.TextPrimary)
                Spacer(Modifier.height(2.dp))
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = RideFlowColors.TextSecondary)
            }
            Box(
                modifier = Modifier
                    .size(28.dp)
                    .clip(CircleShape)
                    .background(if (isVerified) RideFlowColors.Emerald else RideFlowColors.Border),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.Check, contentDescription = "Verified", tint = Color.White, modifier = Modifier.size(16.dp))
            }
        }
    }
}
