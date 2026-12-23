import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";

admin.initializeApp();
const db = admin.firestore();

/**
 * Atomically locks requested seats on a published ride and issues a 4-digit boarding OTP.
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
  const boardingOtp = String(Math.floor(1000 + Math.random() * 9000));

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
      seatCount: seatIds.length,
      fareAmount: totalAmount,
      currency: "INR",
      bookingStatus: "confirmed",
      boardingOtp,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return { status: "LOCKED", bookingId, boardingOtp };
  });
});

/**
 * 3-Tier Cancellation Refund Policy (Section 3.1):
 * >24h: 100% minus processor fee | 4-24h: 50% | <4h: 0%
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
  const totalAmount = Number(snap.data()?.fareAmount ?? 0);
  let refundAmount = 0;
  if (hoursBeforeDeparture > 24) {
    refundAmount = Math.max(0, totalAmount * 0.90);
  } else if (hoursBeforeDeparture >= 4) {
    refundAmount = totalAmount * 0.50;
  }

  await bookingRef.update({
    bookingStatus: "refund_processing",
    cancellationReason: reason,
    refundAmount,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { bookingId, refundAmount, currency: "INR" };
});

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
  await admin.messaging().send({ token: fcmToken, notification: { title, body } });
  return { sent: true };
});
