import { onCall, HttpsError, onRequest } from 'firebase-functions/v2/https';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { defineSecret } from 'firebase-functions/params';
import * as admin from 'firebase-admin';
import { createHmac, timingSafeEqual } from 'crypto';

admin.initializeApp();
const db = admin.firestore();
const messaging = admin.messaging();

const razorpayKeyId = defineSecret('RAZORPAY_KEY_ID');
const razorpayKeySecret = defineSecret('RAZORPAY_KEY_SECRET');
const razorpayWebhookSecret = defineSecret('RAZORPAY_WEBHOOK_SECRET');

const DEFAULT_FEE_PERCENT = 10;
const EXPIRY_MINUTES = 15;

async function sendUserPush(
  uid: string,
  title: string,
  body: string,
  data: Record<string, string> = {},
): Promise<void> {
  const userSnap = await db.collection('users').doc(uid).get();
  if (!userSnap.exists) return;
  const user = userSnap.data()!;

  await db.collection('users').doc(uid).collection('notifications').add({
    title,
    body,
    data,
    read: false,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const tokens: string[] = Array.isArray(user.fcmTokens) ? user.fcmTokens : [];
  if (tokens.length === 0) return;

  await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    data,
  });
}

async function writeAuditLog(
  actorId: string,
  action: string,
  targetId: string,
  metadata: Record<string, unknown> = {},
): Promise<void> {
  await db.collection('auditLogs').add({
    actorId,
    action,
    targetId,
    metadata,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
}

/**
 * 1. Atomic Seat Reservation & Booking Creation
 * Prevents overbooking under concurrent requests for the final seat.
 */
export const requestBooking = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in before booking.');
  }
  const uid = request.auth.uid;
  const rideId = String(request.data.rideId ?? '').trim();
  const seats = Number(request.data.seats ?? 1);
  const pickupPoint = String(request.data.pickupPoint ?? '').trim();
  const dropoffPoint = String(request.data.dropoffPoint ?? '').trim();
  const noteToDriver = String(request.data.noteToDriver ?? '').trim().slice(0, 500);

  if (!rideId || !Number.isInteger(seats) || seats < 1 || seats > 6) {
    throw new HttpsError('invalid-argument', 'Invalid ride ID or seat count (1-6).');
  }

  // Prevent duplicate active bookings by same passenger on same ride
  const existingSnap = await db
    .collection('bookings')
    .where('rideId', '==', rideId)
    .where('passengerId', '==', uid)
    .where('status', 'in', ['pending', 'accepted', 'payment_pending', 'confirmed'])
    .limit(1)
    .get();

  if (!existingSnap.empty) {
    throw new HttpsError('already-exists', 'You already have an active booking on this ride.');
  }

  const userSnap = await db.collection('users').doc(uid).get();
  const userData = userSnap.data() ?? {};
  if (userData.accountStatus === 'blocked' || userData.accountStatus === 'suspended') {
    throw new HttpsError('permission-denied', 'Your account is restricted from booking.');
  }

  const settingsSnap = await db.collection('appSettings').doc('global').get();
  const feePercent = Number(settingsSnap.data()?.platformFeePercent ?? DEFAULT_FEE_PERCENT);

  const rideRef = db.collection('rides').doc(rideId);
  const bookingRef = db.collection('bookings').doc();

  const outcome = await db.runTransaction(async (tx) => {
    const rideSnap = await tx.get(rideRef);
    if (!rideSnap.exists) {
      throw new HttpsError('not-found', 'Ride does not exist.');
    }
    const ride = rideSnap.data()!;

    if (ride.driverId === uid) {
      throw new HttpsError('failed-precondition', 'Drivers cannot book their own rides.');
    }
    if (ride.status !== 'upcoming') {
      throw new HttpsError('failed-precondition', 'This ride is no longer open for booking.');
    }
    const currentSeats = Number(ride.availableSeats ?? 0);
    if (currentSeats < seats) {
      throw new HttpsError('failed-precondition', 'Not enough seats remaining on this ride.');
    }

    const pricePerSeat = Number(ride.pricePerSeat ?? 0);
    const baseAmount = pricePerSeat * seats;
    const platformFee = Math.round((baseAmount * feePercent) / 100);
    const totalAmount = baseAmount + platformFee;
    const isInstant = Boolean(ride.instantBooking);

    // Reserve seats atomically inside transaction
    tx.update(rideRef, {
      availableSeats: currentSeats - seats,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    tx.create(bookingRef, {
      rideId,
      passengerId: uid,
      passengerName: String(userData.fullName ?? 'Passenger'),
      driverId: String(ride.driverId),
      driverName: String(ride.driverName ?? 'Driver'),
      fromCity: String(ride.origin?.city ?? ''),
      toCity: String(ride.destination?.city ?? ''),
      pickupPoint: pickupPoint || String(ride.origin?.name ?? ''),
      dropoffPoint: dropoffPoint || String(ride.destination?.name ?? ''),
      departureTime: ride.departureTime,
      seatsBooked: seats,
      pricePerSeat,
      baseAmount,
      platformFee,
      totalAmount,
      currency: 'INR',
      noteToDriver,
      status: isInstant ? 'payment_pending' : 'pending',
      paymentStatus: 'unpaid',
      passengerReviewed: false,
      driverReviewed: false,
      expiresAt: admin.firestore.Timestamp.fromMillis(Date.now() + EXPIRY_MINUTES * 60 * 1000),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      bookingId: bookingRef.id,
      totalAmount,
      instant: isInstant,
      driverId: String(ride.driverId),
      routeLabel: `${ride.origin?.city ?? ''} → ${ride.destination?.city ?? ''}`,
    };
  });

  await sendUserPush(
    outcome.driverId,
    outcome.instant ? 'New Instant Seat Reservation' : 'New Booking Request',
    `${userData.fullName ?? 'A passenger'} requested ${seats} seat(s) on ${outcome.routeLabel}.`,
    { bookingId: outcome.bookingId, rideId },
  );

  return {
    bookingId: outcome.bookingId,
    amount: outcome.totalAmount,
    instant: outcome.instant,
  };
});

/**
 * 2. Driver Manual Approval / Rejection
 */
export const respondToBooking = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  const bookingId = String(request.data.bookingId ?? '');
  const action = String(request.data.action ?? '');
  const reason = String(request.data.reason ?? '');

  if (!bookingId || !['accept', 'reject'].includes(action)) {
    throw new HttpsError('invalid-argument', 'Invalid booking response parameters.');
  }

  const bookingRef = db.collection('bookings').doc(bookingId);

  const info = await db.runTransaction(async (tx) => {
    const snap = await tx.get(bookingRef);
    if (!snap.exists) throw new HttpsError('not-found', 'Booking not found.');
    const booking = snap.data()!;

    if (booking.driverId !== request.auth!.uid) {
      throw new HttpsError('permission-denied', 'Only the ride driver can respond.');
    }
    if (booking.status !== 'pending') {
      throw new HttpsError('failed-precondition', 'Booking is no longer awaiting approval.');
    }

    if (action === 'accept') {
      tx.update(bookingRef, {
        status: 'payment_pending',
        expiresAt: admin.firestore.Timestamp.fromMillis(Date.now() + EXPIRY_MINUTES * 60 * 1000),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    } else {
      const rideRef = db.collection('rides').doc(booking.rideId);
      tx.update(rideRef, {
        availableSeats: admin.firestore.FieldValue.increment(Number(booking.seatsBooked ?? 1)),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.update(bookingRef, {
        status: 'rejected',
        cancellationReason: reason || 'Declined by driver',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    return {
      passengerId: String(booking.passengerId),
      route: `${booking.fromCity} → ${booking.toCity}`,
    };
  });

  await sendUserPush(
    info.passengerId,
    action === 'accept' ? 'Booking Request Accepted!' : 'Booking Request Declined',
    action === 'accept'
      ? `Complete payment within 15 minutes to confirm your seat on ${info.route}.`
      : `Your seat request on ${info.route} was declined.`,
    { bookingId },
  );

  return { ok: true };
});

/**
 * 3. Razorpay Order Creation (INR)
 */
export const createPaymentOrder = onCall(
  { secrets: [razorpayKeyId, razorpayKeySecret] },
  async (request) => {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
    const bookingId = String(request.data.bookingId ?? '');
    const ref = db.collection('bookings').doc(bookingId);
    const snap = await ref.get();

    if (!snap.exists || snap.data()!.passengerId !== request.auth.uid) {
      throw new HttpsError('permission-denied', 'Booking not found.');
    }
    const booking = snap.data()!;
    if (!['payment_pending', 'accepted'].includes(booking.status) || booking.paymentStatus === 'paid') {
      throw new HttpsError('failed-precondition', 'Booking is not eligible for payment.');
    }

    const amountPaise = Math.round(Number(booking.totalAmount) * 100);
    const basicAuth = Buffer.from(`${razorpayKeyId.value()}:${razorpayKeySecret.value()}`).toString('base64');

    const response = await fetch('https://api.razorpay.com/v1/orders', {
      method: 'POST',
      headers: {
        Authorization: `Basic ${basicAuth}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        amount: amountPaise,
        currency: 'INR',
        receipt: bookingId,
        notes: { bookingId, rideId: booking.rideId, passengerId: booking.passengerId },
      }),
    });

    if (!response.ok) {
      throw new HttpsError('internal', 'Razorpay order creation failed.');
    }

    const order = (await response.json()) as { id: string };
    await ref.update({
      razorpayOrderId: order.id,
      paymentStatus: 'order_created',
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      orderId: order.id,
      keyId: razorpayKeyId.value(),
      amount: amountPaise,
      currency: 'INR',
    };
  },
);

/**
 * 4. Server-Side Razorpay HMAC Signature Verification
 */
export const verifyRazorpayPayment = onCall(
  { secrets: [razorpayKeySecret] },
  async (request) => {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
    const bookingId = String(request.data.bookingId ?? '');
    const orderId = String(request.data.razorpayOrderId ?? '');
    const paymentId = String(request.data.razorpayPaymentId ?? '');
    const signature = String(request.data.razorpaySignature ?? '');

    const bookingRef = db.collection('bookings').doc(bookingId);
    const snap = await bookingRef.get();
    if (!snap.exists) throw new HttpsError('not-found', 'Booking not found.');
    const booking = snap.data()!;

    if (booking.passengerId !== request.auth.uid) {
      throw new HttpsError('permission-denied', 'Unauthorized booking access.');
    }
    if (booking.razorpayOrderId && booking.razorpayOrderId !== orderId) {
      throw new HttpsError('invalid-argument', 'Order ID mismatch.');
    }

    const expectedSig = createHmac('sha256', razorpayKeySecret.value())
      .update(`${orderId}|${paymentId}`)
      .digest('hex');

    const valid =
      signature.length === expectedSig.length &&
      timingSafeEqual(Buffer.from(signature), Buffer.from(expectedSig));

    if (!valid) {
      throw new HttpsError('permission-denied', 'Invalid Razorpay payment signature.');
    }

    await db.runTransaction(async (tx) => {
      tx.update(bookingRef, {
        status: 'confirmed',
        paymentStatus: 'paid',
        razorpayPaymentId: paymentId,
        paidAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      const paymentRef = db.collection('payments').doc(paymentId);
      tx.set(
        paymentRef,
        {
          paymentId,
          orderId,
          bookingId,
          rideId: booking.rideId,
          passengerId: booking.passengerId,
          driverId: booking.driverId,
          baseAmount: booking.baseAmount,
          platformFee: booking.platformFee,
          totalAmount: booking.totalAmount,
          driverPayoutAmount: booking.baseAmount,
          payoutStatus: 'pending_trip_completion',
          currency: 'INR',
          status: 'captured',
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    });

    await sendUserPush(
      String(booking.driverId),
      'Booking Confirmed & Paid',
      `${booking.passengerName} confirmed ${booking.seatsBooked} seat(s) on ${booking.fromCity} → ${booking.toCity}.`,
      { bookingId },
    );

    return { verified: true };
  },
);

/**
 * 5. Razorpay Server-to-Server Webhook
 */
export const razorpayWebhook = onRequest(
  { secrets: [razorpayWebhookSecret] },
  async (req, res) => {
    if (req.method !== 'POST') {
      res.status(405).send('Method not allowed');
      return;
    }
    const signature = String(req.headers['x-razorpay-signature'] ?? '');
    const raw = (req as unknown as { rawBody?: Buffer }).rawBody;
    if (!raw || !signature) {
      res.status(400).send('Missing signature or payload');
      return;
    }

    const expected = createHmac('sha256', razorpayWebhookSecret.value())
      .update(raw)
      .digest('hex');

    if (
      signature.length !== expected.length ||
      !timingSafeEqual(Buffer.from(signature), Buffer.from(expected))
    ) {
      res.status(401).send('Invalid webhook signature');
      return;
    }

    const event = req.body;
    if (event.event === 'payment.captured') {
      const entity = event.payload?.payment?.entity;
      const bookingId = entity?.notes?.bookingId;
      if (bookingId) {
        await db.collection('bookings').doc(bookingId).update({
          status: 'confirmed',
          paymentStatus: 'paid',
          razorpayPaymentId: entity.id,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
    }
    res.status(200).json({ received: true });
  },
);

/**
 * 6. Cancellation & Configurable Refund Engine
 */
export const cancelBooking = onCall(
  { secrets: [razorpayKeyId, razorpayKeySecret] },
  async (request) => {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
    const bookingId = String(request.data.bookingId ?? '');
    const reason = String(request.data.reason ?? 'Cancelled by user');

    const bookingRef = db.collection('bookings').doc(bookingId);
    const snap = await bookingRef.get();
    if (!snap.exists) throw new HttpsError('not-found', 'Booking not found.');
    const booking = snap.data()!;

    const isPassenger = booking.passengerId === request.auth.uid;
    const isDriver = booking.driverId === request.auth.uid;
    if (!isPassenger && !isDriver) {
      throw new HttpsError('permission-denied', 'Unauthorized cancellation.');
    }
    if (['cancelled', 'completed', 'expired', 'rejected'].includes(booking.status)) {
      throw new HttpsError('failed-precondition', 'Booking cannot be cancelled in its current state.');
    }

    const depMillis = booking.departureTime?.toMillis?.() ?? Date.now();
    const hoursUntilDeparture = (depMillis - Date.now()) / (1000 * 60 * 60);

    let refundPercent = 0;
    if (booking.paymentStatus === 'paid') {
      if (isDriver || hoursUntilDeparture >= 24) {
        refundPercent = 100;
      } else if (hoursUntilDeparture >= 2) {
        refundPercent = 50;
      } else {
        refundPercent = 0;
      }
    }

    const refundAmount = Math.round((Number(booking.totalAmount ?? 0) * refundPercent) / 100);
    let refundStatus = refundAmount > 0 ? 'initiated' : 'not_applicable';

    // Trigger Razorpay Refund API if paid and refundAmount > 0
    if (booking.paymentStatus === 'paid' && refundAmount > 0 && booking.razorpayPaymentId) {
      const basicAuth = Buffer.from(`${razorpayKeyId.value()}:${razorpayKeySecret.value()}`).toString('base64');
      const refundRes = await fetch(
        `https://api.razorpay.com/v1/payments/${booking.razorpayPaymentId}/refund`,
        {
          method: 'POST',
          headers: {
            Authorization: `Basic ${basicAuth}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            amount: refundAmount * 100,
            notes: { bookingId, reason },
          }),
        },
      );
      refundStatus = refundRes.ok ? 'processed' : 'manual_review_required';
    }

    await db.runTransaction(async (tx) => {
      const rideRef = db.collection('rides').doc(booking.rideId);
      tx.update(rideRef, {
        availableSeats: admin.firestore.FieldValue.increment(Number(booking.seatsBooked ?? 1)),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.update(bookingRef, {
        status: 'cancelled',
        cancellationReason: reason,
        cancelledBy: request.auth!.uid,
        refundAmount,
        refundStatus,
        paymentStatus:
          refundAmount === Number(booking.totalAmount) && refundAmount > 0
            ? 'refunded'
            : refundAmount > 0
              ? 'partially_refunded'
              : booking.paymentStatus,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      if (refundAmount > 0) {
        tx.set(db.collection('refunds').doc(), {
          bookingId,
          passengerId: booking.passengerId,
          paymentId: booking.razorpayPaymentId ?? '',
          refundAmount,
          refundPercent,
          status: refundStatus,
          reason,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
    });

    return { cancelled: true, refundAmount, refundStatus };
  },
);

/**
 * 7. Ride Lifecycle Updates (Start Trip / Complete Trip / Cancel Ride)
 */
export const updateRideStatus = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  const rideId = String(request.data.rideId ?? '');
  const status = String(request.data.status ?? '');
  if (!rideId || !['active', 'completed', 'cancelled'].includes(status)) {
    throw new HttpsError('invalid-argument', 'Invalid ride status transition.');
  }

  const rideRef = db.collection('rides').doc(rideId);
  const rideSnap = await rideRef.get();
  if (!rideSnap.exists) throw new HttpsError('not-found', 'Ride not found.');
  const ride = rideSnap.data()!;

  if (ride.driverId !== request.auth.uid) {
    throw new HttpsError('permission-denied', 'Only the driver can update trip status.');
  }

  await rideRef.update({
    status,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  if (status === 'completed') {
    const confirmedBookings = await db
      .collection('bookings')
      .where('rideId', '==', rideId)
      .where('status', '==', 'confirmed')
      .get();

    const batch = db.batch();
    for (const doc of confirmedBookings.docs) {
      batch.update(doc.ref, {
        status: 'completed',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      const passengerId = doc.data().passengerId;
      batch.update(db.collection('users').doc(passengerId), {
        completedTripsAsPassenger: admin.firestore.FieldValue.increment(1),
      });
    }
    batch.update(db.collection('users').doc(ride.driverId), {
      completedTripsAsDriver: admin.firestore.FieldValue.increment(1),
    });
    await batch.commit();
  }

  return { ok: true, status };
});

/**
 * 8. Verified Two-Way Ratings & Average Recalculation
 */
export const submitReview = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  const bookingId = String(request.data.bookingId ?? '');
  const rating = Number(request.data.rating ?? 0);
  const comment = String(request.data.comment ?? '').trim().slice(0, 1000);

  if (!bookingId || !Number.isInteger(rating) || rating < 1 || rating > 5) {
    throw new HttpsError('invalid-argument', 'Rating must be an integer between 1 and 5.');
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const bookingSnap = await bookingRef.get();
  if (!bookingSnap.exists) throw new HttpsError('not-found', 'Booking not found.');
  const booking = bookingSnap.data()!;

  if (booking.status !== 'completed') {
    throw new HttpsError('failed-precondition', 'Reviews can only be submitted after trip completion.');
  }

  const uid = request.auth.uid;
  const isPassenger = booking.passengerId === uid;
  const isDriver = booking.driverId === uid;
  if (!isPassenger && !isDriver) {
    throw new HttpsError('permission-denied', 'You were not a participant in this booking.');
  }
  if ((isPassenger && booking.passengerReviewed) || (isDriver && booking.driverReviewed)) {
    throw new HttpsError('already-exists', 'You have already reviewed this trip.');
  }

  const targetUserId = isPassenger ? booking.driverId : booking.passengerId;
  const roleReviewed = isPassenger ? 'driver' : 'passenger';
  const authorName = isPassenger ? booking.passengerName : booking.driverName;

  const targetUserRef = db.collection('users').doc(targetUserId);
  const reviewRef = db.collection('reviews').doc();

  await db.runTransaction(async (tx) => {
    const targetSnap = await tx.get(targetUserRef);
    const target = targetSnap.data() ?? {};

    const ratingField = roleReviewed === 'driver' ? 'driverRating' : 'passengerRating';
    const countField = roleReviewed === 'driver' ? 'driverRatingCount' : 'passengerRatingCount';

    const oldAvg = Number(target[ratingField] ?? 0);
    const oldCount = Number(target[countField] ?? 0);
    const newCount = oldCount + 1;
    const newAvg = Number(((oldAvg * oldCount + rating) / newCount).toFixed(2));

    tx.set(reviewRef, {
      rideId: booking.rideId,
      bookingId,
      authorId: uid,
      authorName,
      targetUserId,
      roleReviewed,
      rating,
      comment,
      status: 'published',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    tx.update(bookingRef, {
      [isPassenger ? 'passengerReviewed' : 'driverReviewed']: true,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    tx.update(targetUserRef, {
      [ratingField]: newAvg,
      [countField]: newCount,
    });
  });

  return { ok: true };
});

/**
 * 9. Automatic Expiry of Unpaid/Pending Bookings & Seat Restoration (Runs every 5 minutes)
 */
export const expireStaleBookings = onSchedule('every 5 minutes', async () => {
  const now = admin.firestore.Timestamp.now();
  const staleSnap = await db
    .collection('bookings')
    .where('status', 'in', ['pending', 'payment_pending'])
    .where('expiresAt', '<=', now)
    .limit(100)
    .get();

  for (const doc of staleSnap.docs) {
    const booking = doc.data();
    await db.runTransaction(async (tx) => {
      const fresh = await tx.get(doc.ref);
      if (!fresh.exists) return;
      const status = fresh.data()!.status;
      if (!['pending', 'payment_pending'].includes(status)) return;

      tx.update(doc.ref, {
        status: 'expired',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.update(db.collection('rides').doc(booking.rideId), {
        availableSeats: admin.firestore.FieldValue.increment(Number(booking.seatsBooked ?? 1)),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });
  }
});

/**
 * 10. Matching Ride Alerts Trigger when a new ride is published
 */
export const notifyMatchingRideAlerts = onDocumentCreated('rides/{rideId}', async (event) => {
  const ride = event.data?.data();
  if (!ride) return;
  const fromCity = String(ride.fromCity ?? '').toLowerCase();
  const toCity = String(ride.toCity ?? '').toLowerCase();

  const alertsSnap = await db
    .collection('rideAlerts')
    .where('active', '==', true)
    .where('fromCity', '==', fromCity)
    .where('toCity', '==', toCity)
    .limit(50)
    .get();

  for (const alertDoc of alertsSnap.docs) {
    const alert = alertDoc.data();
    if (alert.userId === ride.driverId) continue;
    await sendUserPush(
      alert.userId,
      'Matching Ride Published!',
      `${ride.driverName} posted ${ride.origin?.city} → ${ride.destination?.city} at ₹${ride.pricePerSeat}/seat.`,
      { rideId: event.params.rideId },
    );
  }
});

/**
 * 11. Admin Actions (KYC Approval, Account Status, Custom Claim Assignment)
 */
export const adminReviewVerification = onCall(async (request) => {
  if (!request.auth || request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Admin privileges required.');
  }
  const requestId = String(request.data.requestId ?? '');
  const decision = String(request.data.decision ?? ''); // 'verified' | 'rejected'
  const notes = String(request.data.notes ?? '');

  if (!requestId || !['verified', 'rejected'].includes(decision)) {
    throw new HttpsError('invalid-argument', 'Invalid decision.');
  }

  const reqRef = db.collection('verificationRequests').doc(requestId);
  const snap = await reqRef.get();
  if (!snap.exists) throw new HttpsError('not-found', 'Verification request not found.');
  const reqData = snap.data()!;

  const field =
    reqData.docType === 'driving_licence'
      ? 'licenseVerificationStatus'
      : 'idVerificationStatus';

  await db.runTransaction(async (tx) => {
    tx.update(reqRef, {
      status: decision,
      reviewerId: request.auth!.uid,
      reviewNotes: notes,
      reviewedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    tx.update(db.collection('users').doc(reqData.userId), {
      [field]: decision,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  await writeAuditLog(request.auth.uid, `kyc_${decision}`, requestId, {
    userId: reqData.userId,
    docType: reqData.docType,
  });

  await sendUserPush(
    reqData.userId,
    decision === 'verified' ? 'Verification Approved' : 'Verification Needs Attention',
    decision === 'verified'
      ? `Your ${reqData.docType} has been verified!`
      : `Your ${reqData.docType} was rejected: ${notes}`,
  );

  return { ok: true };
});

export const adminSetUserAccountStatus = onCall(async (request) => {
  if (!request.auth || request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Admin privileges required.');
  }
  const targetUid = String(request.data.uid ?? '');
  const status = String(request.data.status ?? '');
  if (!targetUid || !['active', 'suspended', 'blocked'].includes(status)) {
    throw new HttpsError('invalid-argument', 'Invalid status.');
  }

  await db.collection('users').doc(targetUid).update({
    accountStatus: status,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  await admin.auth().updateUser(targetUid, { disabled: status !== 'active' });
  await writeAuditLog(request.auth.uid, `user_status_${status}`, targetUid);
  return { ok: true };
});

export const requestAccountDeletion = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  const uid = request.auth.uid;
  await db.collection('users').doc(uid).update({
    fullName: 'Deleted User',
    phone: '',
    photoUrl: null,
    fcmTokens: [],
    accountStatus: 'blocked',
    deletedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  await writeAuditLog(uid, 'user_self_delete', uid);
  return { ok: true };
});
