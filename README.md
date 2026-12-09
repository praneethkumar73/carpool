# RideFlow — Production India Carpooling Platform (Flutter + Firebase)

RideFlow is an end-to-end Android carpooling application inspired by BlaBlaCar and tailored for Indian intercity and daily commute corridors (INR currency, UPI/Razorpay payments, `+91` phone OTP verification, Aadhaar/PAN & Indian Driving Licence KYC, and Google Maps India routing).

---

## 1. Architecture & Directory Structure

```text
rideflow_flutter_firebase/
├── lib/
│   ├── main.dart                         # App entry & ProviderScope bootstrap
│   ├── app/
│   │   ├── app.dart                      # MaterialApp.router root
│   │   ├── router/                       # GoRouter routes & 5-tab AppShell
│   │   └── theme/                        # Material Design 3 Navy & Teal theme
│   ├── core/
│   │   ├── constants/                    # App constants & Firestore collection paths
│   │   ├── errors/                       # Typed AppFailure / AuthFailure classes
│   │   ├── utils/                        # EnvConfig, Indian Validators, INR Formatters
│   │   └── widgets/                      # Loading, Empty, Error & VerifiedBadge widgets
│   ├── data/
│   │   ├── models/                       # UserProfile, Vehicle, Ride, Booking, Chat, Review
│   │   └── repositories/                 # Auth, Ride, Booking, Chat & Social repositories
│   ├── services/                         # AppBootstrap (App Check/Crashlytics), Maps, Razorpay, FCM, Storage
│   └── features/
│       ├── authentication/               # Login, Register, Google Sign-In, +91 OTP, Forgot/Reset Password
│       ├── home/                         # Hero search, recent searches, popular corridors, live feed
│       ├── search/                       # Multi-filter search, intermediate stop matching, Ride Alerts
│       ├── rides/                        # RideCard, RideDetailScreen, route map, booking sheet
│       ├── publish/                      # 5-stage / 12-step Publish Ride wizard + vehicle manager
│       ├── bookings/                     # Passenger & Driver My Rides, Razorpay pay, cancel/refund, ratings
│       ├── messaging/                    # Real-time Firestore chat, image sharing, unread counters, block/report
│       ├── notifications/                # FCM inbox & active Matching Ride Alerts
│       ├── maps/                         # Google Places autocomplete & interactive Map Pin Picker
│       ├── profile/                      # Profile editor, KYC document uploader, privacy & account deletion
│       └── support/                      # FAQ Help Centre & Support Ticket tracker
├── functions/src/index.ts                # 11 trusted Cloud Functions (atomic booking, Razorpay, webhooks, refunds)
├── admin/index.html                      # Firebase Auth custom-claim secured Operations & KYC Admin Console
├── firestore.rules                       # Least-privilege Firestore Security Rules
├── storage.rules                         # Protected KYC Storage Rules (`/private-verification/{uid}`)
├── firestore.indexes.json                # Composite Firestore indexes
└── test/                                 # Unit & FakeFirestore repository tests
```

---

## 2. Step-by-Step Setup & Configuration

### A. Firebase Setup
1. Create a Firebase project at [console.firebase.google.com](https://console.firebase.google.com/).
2. Enable **Authentication** providers: Email/Password, Google Sign-In, and Phone (`+91`).
3. Enable **Cloud Firestore**, **Firebase Storage**, **Cloud Messaging**, **App Check** (Play Integrity), and **Crashlytics**.
4. Install FlutterFire CLI and generate native config:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Ensure `android/app/google-services.json` is placed in `android/app/`.
5. Deploy Firestore rules, indexes, and Storage rules:
   ```bash
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```

### B. Google Maps & Places Configuration
1. Enable **Maps SDK for Android**, **Places API**, and **Directions API** in Google Cloud Console.
2. Add your Android API key in `android/app/src/main/AndroidManifest.xml`:
   ```xml
   <meta-data
       android:name="com.google.android.geo.API_KEY"
       android:value="YOUR_ANDROID_GOOGLE_MAPS_KEY" />
   ```
3. Pass the Places/Directions key at build/run time via `--dart-define`:
   ```bash
   flutter run --dart-define=GOOGLE_MAPS_API_KEY=YOUR_KEY --dart-define=USE_APP_CHECK_DEBUG=true
   ```

### C. Razorpay India & Cloud Functions Secrets
1. Never place `RAZORPAY_KEY_SECRET` inside Flutter code. Set secrets in Firebase Secret Manager:
   ```bash
   firebase functions:secrets:set RAZORPAY_KEY_ID
   firebase functions:secrets:set RAZORPAY_KEY_SECRET
   firebase functions:secrets:set RAZORPAY_WEBHOOK_SECRET
   ```
2. Install dependencies and deploy Cloud Functions:
   ```bash
   cd functions && npm install && npm run build && cd ..
   firebase deploy --only functions
   ```
3. In the Razorpay Dashboard, configure Webhook URL to your deployed `razorpayWebhook` HTTPS endpoint for event `payment.captured`.

### D. Granting Admin Custom Claims
Run a one-time Node Admin SDK snippet to grant `admin: true` to your operations account:
```js
admin.auth().setCustomUserClaims('<ADMIN_UID>', { admin: true });
```

---

## 3. Running Tests & Building Android APK / AAB

```bash
# 1. Fetch packages & run static analysis
flutter pub get
flutter analyze

# 2. Run Flutter unit & repository tests
flutter test

# 3. Build Release APK (for direct device testing)
flutter build apk --release --dart-define=GOOGLE_MAPS_API_KEY=YOUR_KEY

# 4. Build Google Play App Bundle (AAB)
flutter build appbundle --release --dart-define=GOOGLE_MAPS_API_KEY=YOUR_KEY
```
