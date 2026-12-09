import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import '../core/utils/env_config.dart';

class AppBootstrap {
  AppBootstrap._();

  static bool _initialized = false;
  static bool get isFirebaseReady => _initialized;

  static Future<void> initialize() async {
    if (!EnvConfig.useFirebase) return;

    try {
      await Firebase.initializeApp();
      _initialized = true;

      // Activate Firebase App Check (Play Integrity on Android, Debug in dev)
      await FirebaseAppCheck.instance.activate(
        androidProvider: EnvConfig.useAppCheckDebug
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
        appleProvider: AppleProvider.appAttest,
      );

      // Wire Crashlytics uncaught Flutter & Platform errors
      if (!kIsWeb) {
        FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
        PlatformDispatcher.instance.onError = (error, stack) {
          FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
          return true;
        };
      }

      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
    } catch (e, stack) {
      debugPrint('Firebase initialization warning: $e\n$stack');
      // Keeps app operable with clear configuration banner if google-services.json is absent
    }
  }
}
