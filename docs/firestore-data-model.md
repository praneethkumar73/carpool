# Suggested Firestore data model

The following is a starting model; validate query patterns and privacy rules before deployment.

## `profiles/{uid}`
- `displayName`, `photoUrl`, `city`, `languages`
- `phoneVerified`, `emailVerified`
- `createdAt`, `memberSince`
- Public profile fields only

## `private_verifications/{uid}`
- Private identity/vehicle verification metadata
- Storage object paths, verification status, reviewer metadata
- Restrict reads to owner and authorized backend/admin claims
- Never store identity-document public download URLs

## `vehicles/{vehicleId}`
- `ownerId`, `make`, `model`, `colour`, `vehicleType`
- `registrationLast4`, `verificationStatus`
- Full registration documents stored privately

## `rides/{rideId}`
- `driverId`, `origin`, `destination`, `stops`
- `departureAt`, `estimatedArrivalAt`
- `totalSeats`, `availableSeats`, `pricePerSeat`
- `vehicleId`, `preferences`, `bookingMode`, `status`
- `createdAt`, `updatedAt`

## `bookings/{bookingId}`
- `rideId`, `driverId`, `passengerId`
- `seats`, `status`, `paymentStatus`
- `amount`, `currency`, `expiresAt`
- `createdAt`, `updatedAt`

## `payments/{paymentId}`
- `bookingId`, `providerOrderId`, `providerPaymentId`
- `amount`, `currency`, `status`, `verifiedAt`
- Write only from trusted backend

## `conversations/{conversationId}` and `messages/{messageId}`
- Membership list and booking association
- Message sender, body/type, timestamps, read state
- Enforce membership checks in rules/backend

## Other collections
`reviews`, `notifications`, `saved_locations`, `favourite_routes`,
`reports`, `blocked_users`, `support_tickets`, `promo_codes`,
`promo_redemptions`, `admin_users`, `audit_logs`.

## Search note
Firestore is not a full-text or arbitrary geospatial search engine. Normalize city keys and dates for common routes. For nearby pickup/drop-off and route corridor matching, use geohash-based querying and/or a dedicated search index. Avoid trying to encode every possible route match as a single compound Firestore query.
