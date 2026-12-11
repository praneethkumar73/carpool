package com.rideflow.core.data.remote.firebase

import android.content.Context
import android.net.Uri
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.GoogleAuthProvider
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.SetOptions
import com.google.firebase.functions.FirebaseFunctions
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.storage.FirebaseStorage
import com.rideflow.core.domain.service.MediaStorageService
import com.rideflow.core.domain.service.PushNotificationService
import com.rideflow.core.model.*
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.tasks.await
import java.util.UUID
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Production Firebase adapter connected to project `carpool-5056f` (Auth, Firestore, Storage, FCM, Cloud Functions).
 */
@Singleton
class FirebaseBackendAdapter @Inject constructor(
    @ApplicationContext private val context: Context
) : MediaStorageService, PushNotificationService {

    val isConfigured: Boolean
        get() = runCatching { FirebaseApp.getApps(context).isNotEmpty() }.getOrDefault(false)

    private val auth: FirebaseAuth?
        get() = if (isConfigured) FirebaseAuth.getInstance() else null

    private val firestore: FirebaseFirestore?
        get() = if (isConfigured) FirebaseFirestore.getInstance() else null

    private val storage: FirebaseStorage?
        get() = if (isConfigured) FirebaseStorage.getInstance() else null

    private val functions: FirebaseFunctions?
        get() = if (isConfigured) FirebaseFunctions.getInstance() else null

    fun currentFirebaseUid(): String? = auth?.currentUser?.uid

    suspend fun signInEmailRemote(email: String, password: String): Result<String> = runCatching {
        val instance = auth ?: return Result.failure(IllegalStateException("Firebase not configured"))
        val res = instance.signInWithEmailAndPassword(email, password).await()
        res.user?.uid ?: error("No user UID returned")
    }

    suspend fun signUpEmailRemote(email: String, password: String): Result<String> = runCatching {
        val instance = auth ?: return Result.failure(IllegalStateException("Firebase not configured"))
        val res = instance.createUserWithEmailAndPassword(email, password).await()
        res.user?.uid ?: error("No user UID returned")
    }

    suspend fun signInGoogleRemote(idToken: String): Result<String> = runCatching {
        val instance = auth ?: return Result.failure(IllegalStateException("Firebase not configured"))
        val credential = GoogleAuthProvider.getCredential(idToken, null)
        val res = instance.signInWithCredential(credential).await()
        res.user?.uid ?: error("Google sign-in returned no user")
    }

    suspend fun sendPasswordResetRemote(email: String): Result<Unit> = runCatching {
        auth?.sendPasswordResetEmail(email)?.await()
    }

    suspend fun syncUserProfile(user: UserProfile) {
        val db = firestore ?: return
        runCatching {
            db.collection("users").document(user.id).set(
                mapOf(
                    "id" to user.id,
                    "firstName" to user.firstName,
                    "lastName" to user.lastName,
                    "email" to user.email,
                    "phone" to user.phone,
                    "city" to user.city,
                    "bio" to user.bio,
                    "photoUrl" to user.photoUrl,
                    "rating" to user.rating,
                    "reviewCount" to user.reviewCount,
                    "phoneVerified" to user.verification.phoneVerified,
                    "emailVerified" to user.verification.emailVerified,
                    "govIdStatus" to user.verification.governmentIdStatus.name
                ),
                SetOptions.merge()
            ).await()
        }
    }

    suspend fun syncPublishedRide(ride: Ride) {
        val db = firestore ?: return
        runCatching {
            db.collection("rides").document(ride.id).set(
                mapOf(
                    "id" to ride.id,
                    "driverId" to ride.driver.id,
                    "driverName" to ride.driver.fullName,
                    "originCity" to ride.origin.city,
                    "originAddress" to ride.origin.address,
                    "originLat" to ride.origin.latitude,
                    "originLng" to ride.origin.longitude,
                    "destinationCity" to ride.destination.city,
                    "destinationAddress" to ride.destination.address,
                    "destLat" to ride.destination.latitude,
                    "destLng" to ride.destination.longitude,
                    "departureDate" to ride.departureDate,
                    "departureTime" to ride.departureTime,
                    "pricePerSeat" to ride.pricePerSeat,
                    "totalSeats" to ride.totalSeats,
                    "availableSeats" to ride.availableSeats,
                    "bookingMode" to ride.bookingMode.name,
                    "status" to ride.status.name
                ),
                SetOptions.merge()
            ).await()
        }
    }

    suspend fun syncBooking(booking: Booking) {
        val db = firestore ?: return
        runCatching {
            db.collection("bookings").document(booking.id).set(
                mapOf(
                    "id" to booking.id,
                    "rideId" to booking.rideId,
                    "driverId" to booking.ride.driver.id,
                    "passengerId" to booking.passengerId,
                    "passengerName" to booking.passengerName,
                    "seatIds" to booking.seatIds,
                    "totalAmount" to booking.totalAmount,
                    "status" to booking.status.name,
                    "passCode" to booking.passCode
                ),
                SetOptions.merge()
            ).await()
        }
    }

    suspend fun syncVehicle(vehicle: Vehicle) {
        val db = firestore ?: return
        runCatching {
            db.collection("vehicles").document(vehicle.id).set(
                mapOf(
                    "id" to vehicle.id,
                    "ownerId" to vehicle.ownerId,
                    "make" to vehicle.make,
                    "model" to vehicle.model,
                    "year" to vehicle.year,
                    "color" to vehicle.color,
                    "licensePlate" to vehicle.licensePlate,
                    "carType" to vehicle.carType.name,
                    "isDefault" to vehicle.isDefault
                ),
                SetOptions.merge()
            ).await()
        }
    }

    suspend fun syncChatMessage(threadId: String, message: ChatMessage) {
        val db = firestore ?: return
        runCatching {
            db.collection("chats").document(threadId)
                .collection("messages").document(message.id)
                .set(
                    mapOf(
                        "id" to message.id,
                        "senderId" to message.senderId,
                        "content" to message.content,
                        "timestamp" to message.timestamp
                    )
                ).await()
        }
    }

    suspend fun syncReview(review: Review) {
        val db = firestore ?: return
        runCatching {
            db.collection("reviews").document(review.id).set(
                mapOf(
                    "id" to review.id,
                    "targetUserId" to review.targetUserId,
                    "reviewerName" to review.reviewerName,
                    "rating" to review.rating,
                    "tags" to review.tags,
                    "comment" to review.comment
                )
            ).await()
        }
    }

    suspend fun syncSafetyReport(report: SafetyReport) {
        val db = firestore ?: return
        runCatching {
            db.collection("reports").document(report.id).set(
                mapOf(
                    "id" to report.id,
                    "issueType" to report.issueType.name,
                    "rideReference" to report.rideReference,
                    "description" to report.description,
                    "evidenceNote" to report.evidenceNote,
                    "createdAt" to report.createdAt
                )
            ).await()
        }
    }

    suspend fun callBookingCloudFunction(booking: Booking) {
        syncBooking(booking)
        val fn = functions ?: return
        runCatching {
            fn.getHttpsCallable("createBookingLock").call(
                mapOf(
                    "bookingId" to booking.id,
                    "rideId" to booking.rideId,
                    "seatIds" to booking.seatIds,
                    "totalAmount" to booking.totalAmount
                )
            ).await()
        }
    }

    suspend fun signOutRemote() {
        runCatching { auth?.signOut() }
    }

    suspend fun deleteRemoteAccount() {
        runCatching { auth?.currentUser?.delete()?.await() }
    }

    override suspend fun uploadImage(remoteFolder: String, localUri: String): Result<String> = runCatching {
        val store = storage ?: return Result.success("https://storage.googleapis.com/carpool-5056f.firebasestorage.app/$remoteFolder/${UUID.randomUUID()}.jpg")
        val uid = currentFirebaseUid() ?: "guest"
        val ref = store.reference.child("$remoteFolder/$uid/${UUID.randomUUID()}.jpg")
        if (localUri.startsWith("content://") || localUri.startsWith("file://")) {
            ref.putFile(Uri.parse(localUri)).await()
            ref.downloadUrl.await().toString()
        } else {
            "https://storage.googleapis.com/carpool-5056f.firebasestorage.app/$remoteFolder/$uid/${UUID.randomUUID()}.jpg"
        }
    }

    override suspend fun registerDeviceToken(userId: String, fcmToken: String) {
        val db = firestore ?: return
        runCatching {
            val token = fcmToken.ifBlank { FirebaseMessaging.getInstance().token.await() }
            db.collection("users").document(userId)
                .set(mapOf("fcmToken" to token), SetOptions.merge())
                .await()
        }
    }

    override suspend fun notifyBookingUpdate(userId: String, title: String, body: String) {
        val fn = functions ?: return
        runCatching {
            fn.getHttpsCallable("sendPushNotification").call(
                mapOf("userId" to userId, "title" to title, "body" to body)
            ).await()
        }
    }
}
