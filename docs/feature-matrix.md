# RideFlow feature coverage matrix

| Area | Included in this source delivery | Remaining before production |
|---|---|---|
| Member account | Firebase email/password sign-in and profile creation | Phone OTP, Google/Apple providers, account recovery, full profile edit |
| Profile trust | Verification upload flow, vehicle form, rating UI | Admin review UI, document expiry checks, full vehicle document workflow |
| Ride discovery | Origin/destination, passenger count, verified and instant filters, sample route cards | Live indexed route/date/stops search, geospatial matching, saved alerts and alert scheduler |
| Ride publishing | Date/time, pickup/drop-off, stops, seats, contribution, vehicle, preferences, instant booking | Live ride edit/cancel UI, cost guidance and route validation |
| Booking | UI request, Cloud Function atomic seat decrement, manual accept/decline endpoint, expiry and seat release | Connect driver response UI, booking state updates, seat hold UX and end-to-end tests |
| Payments | Razorpay order creation function and signature-verified webhook | Mobile checkout SDK, refunds, reconciliation, payment failure UX, production keys |
| Messaging | Demo chat and Firestore conversation/message UI | Conversation creation from booking UI, FCM message alerts, read receipts, moderation |
| Reviews | Review submission UI and Firestore collection | Eligibility enforcement, two-sided reviews, replies, moderation and aggregate rating calculation |
| Safety | Safety guidance, reporting UI and private document storage rules | Operations/admin review console, escalation process, emergency workflow and abuse tooling |
| Notifications | FCM permission/token registration and notification inbox screen | Server-side notification fan-out and deep links for each event |
| My trips | Booking and published ride tabs; Firestore passenger booking list | Full driver booking inbox, cancellation/refund policy, trip start/finish timeline |
| Support | Help topics and support email action | Ticketing, support dashboard, SLA and dispute workflows |
| Admin | Admin operations blueprint and custom-claim security design | Authenticated admin web app, moderation actions, audit logs and analytics |
| Maps / location | Map and geolocation packages included | Map widgets, geocoding, route ETA, pickup pins and consent-based live sharing |
| Bus / train | Not included in this India-first carpool build | Separate operator inventory, ticketing and integrations; not a normal carpool feature |
