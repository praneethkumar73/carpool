import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_failure.dart';
import '../models/user_profile.dart';

class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final GoogleSignIn _googleSignIn;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Stream<UserProfile?> watchUserProfile(String uid) {
    return _firestore
        .collection(FirestorePaths.users)
        .doc(uid)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return UserProfile.fromMap(snap.id, snap.data()!);
    });
  }

  Future<UserProfile?> fetchUserProfile(String uid) async {
    final snap = await _firestore.collection(FirestorePaths.users).doc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return UserProfile.fromMap(snap.id, snap.data()!);
  }

  Future<UserProfile> registerWithEmail({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Account creation returned no user.');
      }

      await user.updateDisplayName(fullName.trim());
      await user.sendEmailVerification();

      final profile = UserProfile(
        uid: user.uid,
        fullName: fullName.trim(),
        email: email.trim(),
        phone: phone.trim(),
        emailVerified: user.emailVerified,
      );

      await _firestore
          .collection(FirestorePaths.users)
          .doc(user.uid)
          .set(profile.toCreateMap());

      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    } catch (e) {
      if (e is AppFailure) rethrow;
      throw AuthFailure(e.toString());
    }
  }

  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      final existing = await fetchUserProfile(user.uid);
      if (existing != null) {
        if (existing.accountStatus == AccountStatus.blocked ||
            existing.accountStatus == AccountStatus.suspended) {
          await _auth.signOut();
          throw AuthFailure(
            'Your account is currently ${existing.accountStatus.name}. Contact support@rideflow.in.',
            code: 'account-${existing.accountStatus.name}',
          );
        }
        if (user.emailVerified && !existing.emailVerified) {
          await _firestore
              .collection(FirestorePaths.users)
              .doc(user.uid)
              .update({'emailVerified': true});
        }
        return existing;
      }

      final fallback = UserProfile(
        uid: user.uid,
        fullName: user.displayName ?? 'RideFlow Member',
        email: user.email ?? email.trim(),
        phone: user.phoneNumber ?? '',
        emailVerified: user.emailVerified,
      );
      await _firestore
          .collection(FirestorePaths.users)
          .doc(user.uid)
          .set(fallback.toCreateMap());
      return fallback;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    }
  }

  Future<UserProfile> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthFailure('Google sign-in was cancelled.', code: 'cancelled');
      }
      final googleAuth = await googleUser.authentication;
      final oauthCredential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final credential = await _auth.signInWithCredential(oauthCredential);
      final user = credential.user!;
      final existing = await fetchUserProfile(user.uid);

      if (existing != null) {
        if (existing.accountStatus != AccountStatus.active) {
          await signOut();
          throw AuthFailure('Account is ${existing.accountStatus.name}.');
        }
        return existing;
      }

      final profile = UserProfile(
        uid: user.uid,
        fullName: user.displayName ?? googleUser.displayName ?? 'RideFlow User',
        email: user.email ?? googleUser.email,
        phone: user.phoneNumber ?? '',
        photoUrl: user.photoURL,
        emailVerified: true,
      );
      await _firestore
          .collection(FirestorePaths.users)
          .doc(user.uid)
          .set(profile.toCreateMap());
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    }
  }

  Future<void> startPhoneVerification({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(PhoneAuthCredential credential) onAutoVerified,
    required void Function(AuthFailure failure) onFailed,
    int? forceResendingToken,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        onAutoVerified(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        onFailed(AuthFailure(_mapFirebaseAuthError(e.code), code: e.code));
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId, resendToken);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<void> linkOrVerifyPhoneOtp({
    required String verificationId,
    required String smsCode,
    required String normalizedPhone,
  }) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode.trim(),
      );
      final user = _auth.currentUser;
      if (user != null) {
        try {
          await user.linkWithCredential(credential);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'provider-already-linked' || e.code == 'credential-already-in-use') {
            await user.updatePhoneNumber(credential);
          } else {
            rethrow;
          }
        }
        await _firestore.collection(FirestorePaths.users).doc(user.uid).update({
          'phone': normalizedPhone,
          'phoneVerified': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await _auth.signInWithCredential(credential);
      }
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    }
  }

  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('No active session.');
    await user.sendEmailVerification();
  }

  Future<bool> refreshEmailVerificationStatus() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final refreshed = _auth.currentUser;
    final verified = refreshed?.emailVerified ?? false;
    if (verified) {
      await _firestore.collection(FirestorePaths.users).doc(user.uid).update({
        'emailVerified': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return verified;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    }
  }

  Future<void> confirmPasswordReset({
    required String code,
    required String newPassword,
  }) async {
    try {
      await _auth.confirmPasswordReset(code: code.trim(), newPassword: newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    }
  }

  Future<void> updateProfileFields(
    String uid,
    Map<String, dynamic> updates,
  ) async {
    final allowedKeys = {
      'fullName',
      'phone',
      'photoUrl',
      'aboutMe',
      'gender',
      'languages',
      'notificationPrefs',
      'privacyPrefs',
      'blockedUserIds',
    };
    final sanitized = <String, dynamic>{};
    for (final entry in updates.entries) {
      if (allowedKeys.contains(entry.key)) {
        sanitized[entry.key] = entry.value;
      }
    }
    sanitized['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection(FirestorePaths.users).doc(uid).update(sanitized);
  }

  Future<void> submitVerificationDocument({
    required String docType,
    required String storagePath,
    required String documentNumberMasked,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('Sign in required.');
    await _firestore.collection(FirestorePaths.verificationRequests).add({
      'userId': user.uid,
      'docType': docType,
      'storagePath': storagePath,
      'documentNumberMasked': documentNumberMasked,
      'status': 'pending',
      'submittedAt': FieldValue.serverTimestamp(),
    });

    final fieldToUpdate = docType == 'driving_licence'
        ? 'licenseVerificationStatus'
        : 'idVerificationStatus';
    await _firestore.collection(FirestorePaths.users).doc(user.uid).update({
      fieldToUpdate: VerificationState.pending.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('No user logged in.');
    try {
      // Server function cleans up active rides/tokens & soft-anonymizes records
      await _functions.httpsCallable('requestAccountDeletion').call();
      await user.delete();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code), code: e.code);
    }
  }

  String _mapFirebaseAuthError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account already exists with this email address.';
      case 'invalid-email':
        return 'The email address format is invalid.';
      case 'weak-password':
        return 'Please choose a stronger password (minimum 8 characters).';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'invalid-verification-code':
        return 'The OTP entered is invalid. Please check and retry.';
      case 'requires-recent-login':
        return 'Please log out and sign in again before deleting your account.';
      default:
        return 'Authentication error ($code). Please try again.';
    }
  }
}
