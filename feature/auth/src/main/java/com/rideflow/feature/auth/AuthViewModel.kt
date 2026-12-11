package com.rideflow.feature.auth

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.rideflow.core.domain.repository.AuthRepository
import com.rideflow.core.model.AuthSession
import com.rideflow.core.model.UserProfile
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import javax.inject.Inject

data class AuthUiState(
    val isLoading: Boolean = false,
    val errorMessage: String? = null,
    val infoMessage: String? = null,
    val otpVerificationId: String = "demo_otp",
    val phoneForOtp: String = "+1 (415) 890-4421"
)

@HiltViewModel
class AuthViewModel @Inject constructor(
    private val authRepository: AuthRepository
) : ViewModel() {

    val session: StateFlow<AuthSession> = authRepository.session
    val currentUser: StateFlow<UserProfile?> = authRepository.currentUser

    private val _uiState = MutableStateFlow(AuthUiState())
    val uiState: StateFlow<AuthUiState> = _uiState.asStateFlow()

    fun completeOnboarding(onDone: () -> Unit) {
        viewModelScope.launch {
            authRepository.completeOnboarding()
            onDone()
        }
    }

    fun signInWithEmail(email: String, password: String, onSuccess: () -> Unit) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            val result = authRepository.signInWithEmail(email, password)
            _uiState.update { it.copy(isLoading = false) }
            if (result.isSuccess) onSuccess()
            else _uiState.update { it.copy(errorMessage = result.exceptionOrNull()?.message ?: "Sign in failed") }
        }
    }

    fun signInWithGoogle(onSuccess: () -> Unit) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            val result = authRepository.signInWithGoogle("google_oauth_token")
            _uiState.update { it.copy(isLoading = false) }
            if (result.isSuccess) onSuccess()
        }
    }

    fun requestOtp(phone: String, onSent: () -> Unit) {
        viewModelScope.launch {
            val clean = phone.ifBlank { "+1 (415) 890-4421" }
            val res = authRepository.requestPhoneOtp(clean)
            res.onSuccess { id ->
                _uiState.update { it.copy(otpVerificationId = id, phoneForOtp = clean) }
                onSent()
            }
        }
    }

    fun verifyOtp(code: String, onVerified: () -> Unit) {
        viewModelScope.launch {
            val res = authRepository.verifyOtp(_uiState.value.otpVerificationId, code)
            if (res.getOrDefault(false)) {
                _uiState.update { it.copy(errorMessage = null) }
                onVerified()
            } else {
                _uiState.update { it.copy(errorMessage = "Enter a valid 6-digit verification code") }
            }
        }
    }

    fun register(
        firstName: String,
        lastName: String,
        email: String,
        phone: String,
        city: String,
        password: String,
        onRegistered: () -> Unit
    ) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoading = true, errorMessage = null) }
            val res = authRepository.registerUser(firstName, lastName, email, phone, city, password)
            _uiState.update { it.copy(isLoading = false, phoneForOtp = phone.ifBlank { "+1 (415) 890-4421" }) }
            if (res.isSuccess) onRegistered()
            else _uiState.update { it.copy(errorMessage = "Registration failed") }
        }
    }

    fun sendPasswordReset(email: String) {
        viewModelScope.launch {
            authRepository.sendPasswordReset(email)
            _uiState.update {
                it.copy(infoMessage = "Reset link sent to ${email.ifBlank { "your email" }}. Check your inbox.")
            }
        }
    }

    fun submitIdVerification(documentType: String, onDone: () -> Unit) {
        viewModelScope.launch {
            authRepository.submitIdVerification(documentType, "local://captured_id.jpg")
            onDone()
        }
    }

    fun confirmPhoneAndEmailVerification(onDone: () -> Unit) {
        viewModelScope.launch {
            authRepository.verifyEmailAndPhone()
            onDone()
        }
    }
}
