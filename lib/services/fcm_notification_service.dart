import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../core/constants/firestore_paths.dart';

class FcmNotificationService {
  FcmNotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;

  Future<void> registerDeviceToken(String uid) async {
    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _firestore.collection(FirestorePaths.users).doc(uid).update({
          'fcmTokens': FieldValue.arrayUnion([token]),
        });
      }

      _messaging.onTokenRefresh.listen((newToken) async {
        await _firestore.collection(FirestorePaths.users).doc(uid).update({
          'fcmTokens': FieldValue.arrayUnion([newToken]),
        });
      });
    } catch (e) {
      debugPrint('FCM registration skipped: $e');
    }
  }
}
