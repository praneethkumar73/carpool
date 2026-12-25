import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Result of a Fingerprint / Face / Device PIN authentication attempt.
class DeviceAuthResult {
  final bool authenticated;
  final String? error;

  const DeviceAuthResult({required this.authenticated, this.error});
}

/// Wrapper around Android/iOS `local_auth` allowing BOTH Biometrics (Fingerprint / Face)
/// and Device Credentials (PIN / Pattern / Passcode) via `biometricOnly: false`.
///
/// Accepts injectable callbacks for deterministic unit testing.
class DeviceBiometricAuthService {
  final Future<bool> Function()? _customIsSupported;
  final Future<DeviceAuthResult> Function(String reason)? _customAuthenticate;

  const DeviceBiometricAuthService({
    Future<bool> Function()? isSupportedOverride,
    Future<DeviceAuthResult> Function(String reason)? authenticateOverride,
  })  : _customIsSupported = isSupportedOverride,
        _customAuthenticate = authenticateOverride;

  /// Returns `true` if the device supports Fingerprint/Biometrics OR a Device PIN/Pattern/Password lock.
  Future<bool> isDeviceAuthSupported() async {
    if (_customIsSupported != null) return _customIsSupported();
    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      final canCheck = await auth.canCheckBiometrics;
      return supported || canCheck;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Prompts the user to authenticate using Fingerprint / Biometrics OR their Device PIN / Pattern / Passcode.
  Future<DeviceAuthResult> authenticate({
    String reason = 'Verify your fingerprint or device PIN to sign in to RideFlow',
  }) async {
    if (_customAuthenticate != null) {
      return _customAuthenticate(reason);
    }
    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      final canCheck = await auth.canCheckBiometrics;
      if (!supported && !canCheck) {
        return const DeviceAuthResult(
          authenticated: false,
          error: 'No fingerprint or device PIN lock is set up on this phone. Enable screen lock in Android Settings or sign in with your password.',
        );
      }

      final ok = await auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false, // Allows BOTH Fingerprint/Face AND Device PIN/Pattern/Passcode!
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      if (ok) {
        return const DeviceAuthResult(authenticated: true);
      }
      return const DeviceAuthResult(
        authenticated: false,
        error: 'Fingerprint / Device PIN verification was cancelled.',
      );
    } on MissingPluginException {
      return const DeviceAuthResult(
        authenticated: false,
        error: 'Device PIN / Fingerprint login is only available on mobile devices.',
      );
    } on PlatformException catch (e) {
      debugPrint('[DeviceAuth] PlatformException(${e.code}): ${e.message}');
      final msg = switch (e.code) {
        'NotAvailable' || 'NotEnrolled' || 'PasscodeNotSet' =>
          'Set up a Fingerprint or Device PIN in Android Settings first, or sign in with your password.',
        'LockedOut' || 'PermanentlyLockedOut' =>
          'Biometric login temporarily locked due to too many attempts. Use your Device PIN or password.',
        _ => e.message ?? 'Device PIN / Fingerprint authentication failed.',
      };
      return DeviceAuthResult(authenticated: false, error: msg);
    } catch (e) {
      return DeviceAuthResult(authenticated: false, error: 'Authentication error: $e');
    }
  }
}
