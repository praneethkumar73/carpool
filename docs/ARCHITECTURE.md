# RideFlow Android Application Architecture & Setup Guide

## 1. Clean Architecture Multi-Module Structure

```
RideFlow/
├── app/                     # Entry point, Hilt Application, 64-screen Compose NavGraph, FCM Service
├── core/
│   ├── model/               # Pure Kotlin JVM domain models (zero Android dependencies — Flutter-ready!)
│   ├── domain/              # Repository interfaces, External Service contracts, Use Cases & Unit Tests
│   ├── data/                # Firebase Adapter (Auth/Firestore/Storage/FCM/Functions), Payment Gateway, Maps/Places, DataStore Session Persistence, Reactive Local Store
│   └── designsystem/        # RideFlow Atlas Design System (colors, typography, components, vector illustrations, top-down seat map, interactive map canvas, earnings chart)
├── feature/
│   ├── auth/                # Screens 01–10 (Splash, Onboarding 1–3, Login, Register, Forgot Password, OTP, ID Verification, Phone & Email Verification)
│   ├── search/              # Screens 11–24 (Passenger Home, Search Locations, Pickup/Dest Maps, Date & Time, Passengers, Results, Filters, Sort, Map Search, Ride Details, Driver Public Profile, Vehicle Details, Seat Selection)
│   ├── booking/             # Screens 25–35 (Booking Request, Pending, Confirmed, Payment Method, Checkout, Processing, Success, Failure, Transaction History, Refund Details, Cancellation)
│   ├── driver/              # Screens 36–49 (Driver Dashboard, Publish Steps 1–5, Ride Preview, Published Success, Booking Requests, Passenger List, Edit Ride, Cancel Ride, Active Trip Map, Trip Completed)
│   ├── communication/       # Screens 50–53 (Chat Inbox, Chat Conversation, Push Notifications Center, Ride Alerts Setup)
│   └── profile/             # Screens 54–64 (User Profile, Edit Profile, Verification Centre, Vehicle Management, Ratings & Reviews, Write Review, Safety Centre, Emergency Assistance, Report User/Ride, Help Centre & FAQ, Settings & Account Deletion)
└── firebase/                # Firestore Rules, Composite Indexes, Storage Rules, Cloud Functions (TypeScript)
```

## 2. Backend & SDK Configuration

RideFlow works **immediately out of the box** in full interactive mode (all 64 screens, booking, seat locking, payments, chat, ride publishing, alerts, safety, and profile persistence). To connect live cloud services:

1. **Firebase**: Place your `google-services.json` inside `app/` — `app/build.gradle.kts` automatically activates the Google Services plugin, and `FirebaseBackendAdapter` automatically switches from local sandbox sync to live Firebase Auth, Firestore, Storage, FCM, and Cloud Functions.
2. **Google Maps & Places**: Set `MAPS_API_KEY=<your-key>` in `gradle.properties`.
3. **Payment Gateway**: Swap `RideFlowPaymentGateway` in `core/data/di/DataModule.kt` with your live Stripe PaymentSheet or Razorpay Checkout SDK implementation behind the `PaymentGateway` interface.

## 3. Future Flutter Migration Blueprint

- **1-to-1 Domain Parity**: `core:model` (Kotlin `@Serializable` data classes) maps directly to Dart `freezed` / `json_serializable` models with identical JSON schemas shared with Cloud Firestore.
- **Provider Abstractions**: All 7 repository interfaces (`AuthRepository`, `RideRepository`, `BookingRepository`, `CommunicationRepository`, `VehicleRepository`, `ReviewRepository`, `SafetyRepository`) and 4 service contracts (`PaymentGateway`, `LocationPlacesService`, `MediaStorageService`, `PushNotificationService`) map 1-to-1 to Dart abstract interfaces + Riverpod/Bloc providers.
- **Design Tokens**: `RideFlowColors` and `RideFlowRoutes` provide the exact color hex values and 64-screen navigation map for `ThemeData` and `GoRouter`.
