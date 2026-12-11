package com.rideflow.feature.communication

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.rideflow.core.domain.repository.CommunicationRepository
import com.rideflow.core.model.AppNotification
import com.rideflow.core.model.ChatMessage
import com.rideflow.core.model.ChatThread
import com.rideflow.core.model.RideAlert
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

@HiltViewModel
class CommunicationViewModel @Inject constructor(
    private val repository: CommunicationRepository
) : ViewModel() {

    val threads: StateFlow<List<ChatThread>> = repository.chatThreads
    val notifications: StateFlow<List<AppNotification>> = repository.notifications
    val rideAlerts: StateFlow<List<RideAlert>> = repository.rideAlerts

    fun observeMessages(threadId: String): Flow<List<ChatMessage>> = repository.observeMessages(threadId)

    fun sendMessage(threadId: String, content: String) {
        if (content.isBlank()) return
        viewModelScope.launch { repository.sendMessage(threadId, content.trim()) }
    }

    fun markNotificationRead(id: String) {
        viewModelScope.launch { repository.markNotificationRead(id) }
    }

    fun markAllNotificationsRead() {
        viewModelScope.launch { repository.markAllNotificationsRead() }
    }

    fun createRideAlert(origin: String, destination: String, dateLabel: String, maxPrice: Double) {
        viewModelScope.launch {
            repository.createRideAlert(
                origin.ifBlank { "San Francisco" },
                destination.ifBlank { "Los Angeles" },
                dateLabel.ifBlank { "Next Weekend" },
                maxPrice
            )
        }
    }

    fun toggleRideAlert(alertId: String, active: Boolean) {
        viewModelScope.launch { repository.toggleRideAlert(alertId, active) }
    }

    fun deleteRideAlert(alertId: String) {
        viewModelScope.launch { repository.deleteRideAlert(alertId) }
    }
}
