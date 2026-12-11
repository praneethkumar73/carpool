package com.rideflow.app.service

import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import com.rideflow.core.domain.repository.AuthRepository
import com.rideflow.core.domain.service.PushNotificationService
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import javax.inject.Inject

@AndroidEntryPoint
class RideFlowMessagingService : FirebaseMessagingService() {

    @Inject lateinit var pushNotificationService: PushNotificationService
    @Inject lateinit var authRepository: AuthRepository

    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        val userId = authRepository.currentUser.value?.id ?: return
        serviceScope.launch {
            pushNotificationService.registerDeviceToken(userId, token)
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        // Notification payloads are displayed by Android when backgrounded;
        // foreground events can be routed into CommunicationRepository notifications stream.
    }
}
