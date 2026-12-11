package com.rideflow.core.data.di

import com.rideflow.core.data.remote.firebase.FirebaseBackendAdapter
import com.rideflow.core.data.remote.maps.GoogleLocationPlacesService
import com.rideflow.core.data.remote.payment.RideFlowPaymentGateway
import com.rideflow.core.data.repository.RideFlowRepositoryHub
import com.rideflow.core.domain.repository.*
import com.rideflow.core.domain.service.LocationPlacesService
import com.rideflow.core.domain.service.MediaStorageService
import com.rideflow.core.domain.service.PaymentGateway
import com.rideflow.core.domain.service.PushNotificationService
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
abstract class DataModule {

    @Binds @Singleton
    abstract fun bindAuthRepository(hub: RideFlowRepositoryHub): AuthRepository

    @Binds @Singleton
    abstract fun bindRideRepository(hub: RideFlowRepositoryHub): RideRepository

    @Binds @Singleton
    abstract fun bindBookingRepository(hub: RideFlowRepositoryHub): BookingRepository

    @Binds @Singleton
    abstract fun bindCommunicationRepository(hub: RideFlowRepositoryHub): CommunicationRepository

    @Binds @Singleton
    abstract fun bindVehicleRepository(hub: RideFlowRepositoryHub): VehicleRepository

    @Binds @Singleton
    abstract fun bindReviewRepository(hub: RideFlowRepositoryHub): ReviewRepository

    @Binds @Singleton
    abstract fun bindSafetyRepository(hub: RideFlowRepositoryHub): SafetyRepository

    @Binds @Singleton
    abstract fun bindPaymentGateway(impl: RideFlowPaymentGateway): PaymentGateway

    @Binds @Singleton
    abstract fun bindLocationPlacesService(impl: GoogleLocationPlacesService): LocationPlacesService

    @Binds @Singleton
    abstract fun bindMediaStorageService(impl: FirebaseBackendAdapter): MediaStorageService

    @Binds @Singleton
    abstract fun bindPushNotificationService(impl: FirebaseBackendAdapter): PushNotificationService
}
