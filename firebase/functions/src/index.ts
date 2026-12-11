import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";

admin.initializeApp();
const db = admin.firestore();

/**
 * Atomically locks requested seats on a ride and writes the booking document.
 */
export const createBookingLock = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const { bookingId, rideId, seatIds, totalAmount } = request.data as {
    bookingId: string;
    rideId: string;
    seatIds: string[];
    totalAmount: number;
  };
  const rideRef = db.collection("rides").doc(rideId);
  const bookingRef = db.collection("bookings").doc(bookingId);

  return db.runTransaction(async (tx) => {
    const rideSnap = await tx.get(rideRef);
    if (!rideSnap.exists) {
      throw new HttpsError("not-found", "Ride not found.");
    }
    const availableSeats = Number(rideSnap.data()?.availableSeats ?? 0);
    if (availableSeats < seatIds.length) {
      throw new HttpsError("failed-precondition", "Not enough seats available.");
    }
    tx.update(rideRef, { availableSeats: availableSeats - seatIds.length });
    tx.set(bookingRef, {
      bookingId,
      rideId,
      passengerId: request.auth!.uid,
      driverId: rideSnap.data()?.driverId,
      seatIds,
      totalAmount,
      status: "CONFIRMED",
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return { status: "LOCKED", bookingId };
  });
});

/**
 * Dispatches FCM push notifications for booking updates, chat messages, or SOS alerts.
 */
export const sendPushNotification = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const { userId, title, body } = request.data as {
    userId: string;
    title: string;
    body: string;
  };
  const userDoc = await db.collection("users").doc(userId).get();
  const fcmToken = userDoc.data()?.fcmToken as string | undefined;
  if (!fcmToken) {
    return { sent: false, reason: "NO_TOKEN" };
  }
  await admin.messaging().send({
    token: fcmToken,
    notification: { title, body },
  });
  return { sent: true };
});

/**
 * Calculates tiered cancellation refund and records refund transaction.
 */
export const processBookingRefund = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const { bookingId, hoursBeforeDeparture, reason } = request.data as {
    bookingId: string;
    hoursBeforeDeparture: number;
    reason: string;
  };
  const bookingRef = db.collection("bookings").doc(bookingId);
  const snap = await bookingRef.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Booking not found.");
  }
  const totalAmount = Number(snap.data()?.totalAmount ?? 0);
  const refundAmount = hoursBeforeDeparture >= 24 ? totalAmount * 0.92 : totalAmount * 0.5;

  await bookingRef.update({
    status: "CANCELLED",
    cancellationReason: reason,
    refundAmount,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { bookingId, refundAmount };
});
