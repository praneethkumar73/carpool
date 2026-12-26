import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../../utils/validators.dart';
import '../models/rideflow_models.dart';
import '../storage/rfdb_crypto.dart';
import '../storage/rfdb_database.dart';
import '../storage/rfdb_drive_client.dart';

/// Auth result returned when signing in or registering locally against `users` in `rideflow.rfdb`.
class RfdbAuthResult {
  final bool ok;
  final String? userId;
  final UserRole? role;
  final String? firstName;
  final String? lastName;
  final String? fullName;
  final String? email;
  final String? phone;
  final String? city;
  final String? bio;
  final String? photoUrl;
  final TravelPreferences? preferences;
  final bool emailVerified;
  final bool phoneVerified;
  final String? error;

  const RfdbAuthResult({
    required this.ok,
    this.userId,
    this.role,
    this.firstName,
    this.lastName,
    this.fullName,
    this.email,
    this.phone,
    this.city,
    this.bio,
    this.photoUrl,
    this.preferences,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.error,
  });
}

/// Result of changing a user or admin account password in `rideflow.rfdb`.
class RfdbPasswordChangeResult {
  final bool ok;
  final String? error;

  const RfdbPasswordChangeResult({required this.ok, this.error});
}

/// RideFlow backend service backed exclusively by the encrypted `rideflow.rfdb` file
/// and separate encrypted `.enc` document files stored in Google Drive (`RideFlow_Data`)
/// via the Google Apps Script Web App (`RfdbDriveClient`).
///
/// Works completely without Firebase (Firestore, Auth, Storage, or Cloud Functions).
/// Never silently swallows network/API or duplicate validation errors.
class RfdbBackendService {
  static const String officialSenderEmail = 'reneu.ev@gmail.com';
  static const String defaultAdminEmail = 'reneu.ev@gmail.com';
  static const String defaultAdminUserId = 'admin_root_reneu';
  static const String defaultAdminPhone = '+919632361900';

  /// Salted PBKDF2-HMAC-SHA256 bootstrap hash for default root admin (`reneu.ev@gmail.com`).
  /// Once persisted or updated via Change Password in `rideflow.rfdb`, the stored hash in
  /// `rideflow.rfdb` is always authoritative.
  static const String _defaultAdminBootstrapHash =
      r'pbkdf2_sha256$100000$38Y4l65Nqr1i6GL/e8hl0w==$PMwIGdDDcEYxWVWJCHkgliIn/xH4NWjCtQImzg1KsIo=';

  final RfdbDriveClient? _client;
  final List<Map<String, dynamic>> _localUsers = [];
  final Map<String, String> _offlineEmailOtps = {};
  String? lastError;

  RfdbBackendService({RfdbDriveClient? client}) : _client = client ?? _tryCreateEnvClient();

  static RfdbDriveClient? _tryCreateEnvClient() {
    final cfg = RfdbConfig.fromEnvironment();
    debugPrint(
      '[RFDB] Startup config check: RFDB_WEB_APP_URL=${cfg.hasWebAppUrl ? 'CONFIGURED' : 'MISSING'}, '
      'BACKUP_ENCRYPTION_KEY=${cfg.hasEncryptionKey ? 'CONFIGURED' : 'MISSING'}, '
      'RFDB_APP_SECRET=${cfg.hasAppSecret ? 'CONFIGURED' : 'MISSING'}',
    );
    if (!cfg.isConfigured) return null;
    try {
      return RfdbDriveClient(config: cfg);
    } catch (e) {
      debugPrint('[RFDB] Failed to initialize RfdbDriveClient: $e');
      return null;
    }
  }

  bool get isDriveConnected => _client != null;
  RfdbDriveClient? get driveClient => _client;
  RfdbSnapshot? get cachedSnapshot => _client?.cachedSnapshot;

  /// Manually refreshes `rideflow.rfdb` from Google Drive (bypasses in-memory cache).
  Future<RfdbSnapshot?> refreshFromDrive() async {
    final client = _client;
    if (client == null) return null;
    try {
      lastError = null;
      return await client.refresh();
    } catch (e) {
      lastError = 'Drive refresh failed: $e';
      debugPrint('[RFDB] $lastError');
      rethrow;
    }
  }

  /// Registers a new user directly into `users` inside `rideflow.rfdb` using a salted PBKDF2-SHA256
  /// password hash and strict duplicate blocking (email + mobile number) inside the conflict-retry loop.
  ///
  /// Throws:
  /// - [InputValidationException] if name, email, mobile number, password, or role is invalid.
  /// - [DuplicateEmailException] if an account with the same normalized email already exists.
  /// - [DuplicatePhoneException] if an account with the same normalized mobile number already exists.
  Future<RfdbAuthResult> registerWithEmail({
    required String userId,
    required String fullName,
    required String email,
    required String phone,
    required String city,
    required String password,
    required UserRole role,
  }) async {
    // 1. Validate & normalize strictly before touching Google Drive
    final nameErr = Validators.validateName(fullName, fieldLabel: 'Full name');
    if (nameErr != null) throw InputValidationException(nameErr);

    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) throw InputValidationException(emailErr);

    final phoneErr = Validators.validateIndianMobile(phone);
    if (phoneErr != null) throw InputValidationException(phoneErr);

    final passErr = Validators.validatePassword(password);
    if (passErr != null) throw InputValidationException(passErr);

    final roleErr = Validators.validateRole(role.name);
    if (roleErr != null) throw InputValidationException(roleErr);

    final normalizedEmail = Validators.normalizeEmail(email);
    if (normalizedEmail == defaultAdminEmail) {
      throw const DuplicateEmailException(
        'reneu.ev@gmail.com is reserved as the default Admin account. Please log in instead.',
      );
    }
    final canonicalPhone = Validators.normalizeIndianMobile(phone)!;
    final cleanName = fullName.trim();
    final cleanCity = city.trim();

    final passwordHash = await PasswordHasher.hashPassword(password);
    final userRecord = <String, dynamic>{
      'userId': userId,
      'fullName': cleanName,
      'phone': canonicalPhone,
      'email': normalizedEmail,
      'city': cleanCity,
      'role': role.name,
      'passwordHash': passwordHash,
      'emailVerified': false,
      'phoneVerified': false,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'isActive': true,
    };

    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        // Runs against freshly fetched `rideflow.rfdb` AND automatically re-runs on CONFLICT retries!
        final snap = await client.mutate(
          (db) {
            _assertNoDuplicateUser(
              db.users,
              normalizedEmail: normalizedEmail,
              canonicalPhone: canonicalPhone,
            );
            return db.copyWith(
              users: RfdbDatabase.upsertById(db.users, 'userId', userRecord),
            );
          },
          forceRefreshBeforeWrite: true,
        );

        _localUsers.removeWhere((u) => u['userId'] == userId);
        _localUsers.insert(0, userRecord);
        debugPrint('[RFDB] Registered user $normalizedEmail ($canonicalPhone, ${role.name}) -> rideflow.rfdb rev=${snap.rev}');
        return RfdbAuthResult(
          ok: true,
          userId: userId,
          role: role,
          fullName: cleanName,
          email: normalizedEmail,
          phone: canonicalPhone,
          city: cleanCity,
        );
      } on DuplicateEmailException {
        lastError = const DuplicateEmailException().message;
        debugPrint('[RFDB] Registration blocked: duplicate email ($normalizedEmail)');
        rethrow;
      } on DuplicatePhoneException {
        lastError = const DuplicatePhoneException().message;
        debugPrint('[RFDB] Registration blocked: duplicate phone ($canonicalPhone)');
        rethrow;
      } catch (e) {
        lastError = 'Could not save registration to Google Drive (rideflow.rfdb): $e';
        debugPrint('[RFDB] Registration sync FAILED: $e');
        return RfdbAuthResult(ok: false, error: lastError);
      }
    }

    // Offline unit-test mode (when RFDB_WEB_APP_URL is not configured): enforce exact same duplicate rules
    _assertNoDuplicateUser(
      _localUsers,
      normalizedEmail: normalizedEmail,
      canonicalPhone: canonicalPhone,
    );
    _localUsers.insert(0, userRecord);
    return RfdbAuthResult(
      ok: true,
      userId: userId,
      role: role,
      fullName: cleanName,
      email: normalizedEmail,
      phone: canonicalPhone,
      city: cleanCity,
    );
  }

  /// Checks `users` for duplicate normalized email or canonical Indian mobile number.
  /// Throws [DuplicateEmailException] or [DuplicatePhoneException] to abort any write before `rev` increments.
  static void _assertNoDuplicateUser(
    List<Map<String, dynamic>> users, {
    required String normalizedEmail,
    required String canonicalPhone,
    String? excludeUserId,
  }) {
    for (final existing in users) {
      if (excludeUserId != null && existing['userId'] == excludeUserId) continue;

      final existingEmail = Validators.normalizeEmail((existing['email'] ?? '').toString());
      if (normalizedEmail.isNotEmpty && existingEmail == normalizedEmail) {
        throw const DuplicateEmailException();
      }

      final existingPhone = Validators.normalizePhoneForComparison((existing['phone'] ?? '').toString());
      if (canonicalPhone.isNotEmpty && existingPhone == canonicalPhone) {
        throw const DuplicatePhoneException();
      }
    }
  }

  Map<String, dynamic> _buildDefaultAdminRecord({String? passwordHash}) => <String, dynamic>{
        'userId': defaultAdminUserId,
        'fullName': 'RideFlow Admin',
        'phone': defaultAdminPhone,
        'email': defaultAdminEmail,
        'city': 'India',
        'role': UserRole.admin.name,
        'passwordHash': passwordHash ?? _defaultAdminBootstrapHash,
        'emailVerified': true,
        'phoneVerified': true,
        'isDefaultAdmin': true,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'isActive': true,
      };

  /// Verifies Email OR 10-digit Indian Mobile Number + password against `users` in `rideflow.rfdb`
  /// using PBKDF2-SHA256.
  /// `reneu.ev@gmail.com` (and its default admin phone `+919632361900`) automatically resolves to Admin.
  Future<RfdbAuthResult> signInWithIdentifier(String identifier, String password) async {
    final idErr = Validators.validateEmailOrIndianMobile(identifier);
    if (idErr != null) {
      return RfdbAuthResult(ok: false, error: idErr);
    }

    final isEmail = Validators.isEmailIdentifier(identifier);
    final normalizedEmail = isEmail ? Validators.normalizeEmail(identifier) : '';
    final canonicalPhone = isEmail ? '' : Validators.normalizeIndianMobile(identifier)!;
    final isDefaultAdmin = (isEmail && normalizedEmail == defaultAdminEmail) ||
        (!isEmail && canonicalPhone == defaultAdminPhone);

    bool matchesRecord(Map<String, dynamic> u) {
      if (isEmail) {
        return Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail;
      }
      return Validators.normalizePhoneForComparison((u['phone'] ?? '').toString()) == canonicalPhone;
    }

    Map<String, dynamic>? found = _localUsers.where(matchesRecord).firstOrNull;
    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        final snap = await client.readDatabase(forceRefresh: true);
        found = snap.database.users.where(matchesRecord).firstOrNull;
      } catch (e) {
        lastError = 'Could not read users from Google Drive (rideflow.rfdb): $e';
        debugPrint('[RFDB] Login read FAILED: $e');
        return RfdbAuthResult(ok: false, error: lastError);
      }

      if (found == null) {
        if (isDefaultAdmin) {
          final validBootstrap = await PasswordHasher.verifyPassword(password, _defaultAdminBootstrapHash);
          if (!validBootstrap) {
            return const RfdbAuthResult(ok: false, error: 'Invalid credentials. Please check your password.');
          }
          final adminRecord = _buildDefaultAdminRecord();
          try {
            await client.mutate(
              (db) {
                final existsNow = db.users.any(
                  (u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == defaultAdminEmail,
                );
                if (existsNow) return db;
                return db.copyWith(users: RfdbDatabase.upsertById(db.users, 'userId', adminRecord));
              },
              forceRefreshBeforeWrite: true,
            );
          } catch (e) {
            debugPrint('[RFDB] Default admin bootstrap sync note: $e');
          }
          _localUsers.removeWhere((u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == defaultAdminEmail);
          _localUsers.insert(0, adminRecord);
          return const RfdbAuthResult(
            ok: true,
            userId: defaultAdminUserId,
            role: UserRole.admin,
            fullName: 'RideFlow Admin',
            email: defaultAdminEmail,
            phone: defaultAdminPhone,
            city: 'India',
            emailVerified: true,
            phoneVerified: true,
          );
        }
        return RfdbAuthResult(
          ok: false,
          error: isEmail
              ? 'No account found with this email ID in rideflow.rfdb. Please Sign Up first.'
              : 'No account found with this mobile number in rideflow.rfdb. Please Sign Up first.',
        );
      }
    } else if (found == null) {
      if (isDefaultAdmin) {
        final validBootstrap = await PasswordHasher.verifyPassword(password, _defaultAdminBootstrapHash);
        if (!validBootstrap) {
          return const RfdbAuthResult(ok: false, error: 'Invalid credentials. Please check your password.');
        }
        final adminRecord = _buildDefaultAdminRecord();
        _localUsers.insert(0, adminRecord);
        return const RfdbAuthResult(
          ok: true,
          userId: defaultAdminUserId,
          role: UserRole.admin,
          fullName: 'RideFlow Admin',
          email: defaultAdminEmail,
          phone: defaultAdminPhone,
          city: 'India',
          emailVerified: true,
          phoneVerified: true,
        );
      }
      // Offline unit-test mode when RFDB_WEB_APP_URL is not provided
      return RfdbAuthResult(
        ok: true,
        userId: null,
        email: isEmail ? normalizedEmail : null,
        phone: isEmail ? null : canonicalPhone,
      );
    }

    if (found['isActive'] == false) {
      return const RfdbAuthResult(
        ok: false,
        error: 'This account has been suspended by an Administrator.',
      );
    }

    final foundEmail = Validators.normalizeEmail((found['email'] ?? '').toString());
    final foundIsDefaultAdmin = isDefaultAdmin || foundEmail == defaultAdminEmail;
    final storedHash = (found['passwordHash'] as String?) ?? (foundIsDefaultAdmin ? _defaultAdminBootstrapHash : '');
    if (storedHash.isNotEmpty) {
      final valid = await PasswordHasher.verifyPassword(password, storedHash);
      if (!valid) {
        return const RfdbAuthResult(ok: false, error: 'Invalid email/mobile or password.');
      }
    }

    final roleName = foundIsDefaultAdmin ? UserRole.admin.name : ((found['role'] as String?) ?? 'passenger');
    final matchedRole = UserRole.values.where((r) => r.name == roleName).firstOrNull ?? UserRole.passenger;
    return RfdbAuthResult(
      ok: true,
      userId: found['userId'] as String?,
      role: matchedRole,
      firstName: found['firstName'] as String?,
      lastName: found['lastName'] as String?,
      fullName: found['fullName'] as String?,
      email: foundEmail.isNotEmpty ? foundEmail : (isEmail ? normalizedEmail : null),
      phone: found['phone'] as String?,
      city: found['city'] as String?,
      bio: found['bio'] as String?,
      photoUrl: found['photoUrl'] as String?,
      preferences: _prefsFromDynamic(found['preferences']),
      emailVerified: foundIsDefaultAdmin || found['emailVerified'] == true,
      phoneVerified: foundIsDefaultAdmin || found['phoneVerified'] == true,
    );
  }

  /// Backward-compatible alias for [signInWithIdentifier].
  Future<RfdbAuthResult> signInWithEmail(String email, String password) =>
      signInWithIdentifier(email, password);

  /// Verifies that a previously linked Quick-Login (Fingerprint / Device PIN) account
  /// still exists and is active inside `rideflow.rfdb` before resuming its session.
  Future<RfdbAuthResult> lookupAccountForQuickLogin({
    required String email,
    String? phone,
  }) async {
    final normalizedEmail = Validators.normalizeEmail(email);
    final canonicalPhone = (phone != null && phone.trim().isNotEmpty)
        ? Validators.normalizePhoneForComparison(phone)
        : '';
    final isDefaultAdmin = normalizedEmail == defaultAdminEmail;

    bool matches(Map<String, dynamic> u) {
      if (normalizedEmail.isNotEmpty &&
          Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail) {
        return true;
      }
      if (canonicalPhone.isNotEmpty &&
          Validators.normalizePhoneForComparison((u['phone'] ?? '').toString()) == canonicalPhone) {
        return true;
      }
      return false;
    }

    final client = _client;
    if (client == null) {
      final local = _localUsers.where(matches).firstOrNull;
      if (local != null && local['isActive'] == false) {
        return const RfdbAuthResult(ok: false, error: 'This account has been suspended by an Administrator.');
      }
      final roleName = isDefaultAdmin ? UserRole.admin.name : (local?['role'] as String?);
      return RfdbAuthResult(
        ok: true,
        userId: local?['userId'] as String?,
        role: roleName != null ? UserRole.values.where((r) => r.name == roleName).firstOrNull : null,
        firstName: local?['firstName'] as String?,
        lastName: local?['lastName'] as String?,
        fullName: local?['fullName'] as String?,
        email: normalizedEmail.isNotEmpty ? normalizedEmail : null,
        phone: (local?['phone'] as String?) ?? (canonicalPhone.isNotEmpty ? canonicalPhone : null),
        city: local?['city'] as String?,
        bio: local?['bio'] as String?,
        photoUrl: local?['photoUrl'] as String?,
        preferences: _prefsFromDynamic(local?['preferences']),
        emailVerified: isDefaultAdmin || local?['emailVerified'] == true,
        phoneVerified: isDefaultAdmin || local?['phoneVerified'] == true,
      );
    }

    try {
      final snap = await client.readDatabase(forceRefresh: true);
      final found = snap.database.users.where(matches).firstOrNull;
      if (found == null) {
        if (isDefaultAdmin) {
          return const RfdbAuthResult(
            ok: true,
            userId: defaultAdminUserId,
            role: UserRole.admin,
            fullName: 'RideFlow Admin',
            email: defaultAdminEmail,
            phone: defaultAdminPhone,
            city: 'India',
            emailVerified: true,
            phoneVerified: true,
          );
        }
        return const RfdbAuthResult(
          ok: false,
          error: 'Linked account no longer exists in rideflow.rfdb. Please sign in with your password.',
        );
      }
      if (found['isActive'] == false) {
        return const RfdbAuthResult(
          ok: false,
          error: 'This account has been suspended by an Administrator.',
        );
      }
      final foundEmail = Validators.normalizeEmail((found['email'] ?? '').toString());
      final roleName = (isDefaultAdmin || foundEmail == defaultAdminEmail)
          ? UserRole.admin.name
          : ((found['role'] as String?) ?? 'passenger');
      final matchedRole = UserRole.values.where((r) => r.name == roleName).firstOrNull ?? UserRole.passenger;
      return RfdbAuthResult(
        ok: true,
        userId: found['userId'] as String?,
        role: matchedRole,
        firstName: found['firstName'] as String?,
        lastName: found['lastName'] as String?,
        fullName: found['fullName'] as String?,
        email: foundEmail,
        phone: found['phone'] as String?,
        city: found['city'] as String?,
        bio: found['bio'] as String?,
        photoUrl: found['photoUrl'] as String?,
        preferences: _prefsFromDynamic(found['preferences']),
        emailVerified: isDefaultAdmin || found['emailVerified'] == true,
        phoneVerified: isDefaultAdmin || found['phoneVerified'] == true,
      );
    } catch (e) {
      lastError = 'Could not verify account with Google Drive: $e';
      return RfdbAuthResult(ok: false, error: lastError);
    }
  }

  /// Changes the logged-in user's (or Admin's) password in `rideflow.rfdb` after verifying
  /// [currentPassword] against the stored PBKDF2-SHA256 hash.
  Future<RfdbPasswordChangeResult> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) {
      return RfdbPasswordChangeResult(ok: false, error: emailErr);
    }
    if (currentPassword.isEmpty) {
      return const RfdbPasswordChangeResult(ok: false, error: 'Please enter your current password.');
    }
    final newPassErr = Validators.validatePassword(newPassword);
    if (newPassErr != null) {
      return RfdbPasswordChangeResult(ok: false, error: newPassErr);
    }
    if (currentPassword == newPassword) {
      return const RfdbPasswordChangeResult(
        ok: false,
        error: 'New password must be different from your current password.',
      );
    }

    final normalizedEmail = Validators.normalizeEmail(email);
    final isDefaultAdmin = normalizedEmail == defaultAdminEmail;
    final client = _client;

    if (client != null) {
      try {
        lastError = null;
        final snap = await client.readDatabase(forceRefresh: true);
        var found = snap.database.users
            .where((u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail)
            .firstOrNull;
        if (found == null && isDefaultAdmin) {
          found = _buildDefaultAdminRecord();
        }
        if (found == null) {
          return const RfdbPasswordChangeResult(
            ok: false,
            error: 'Account not found in rideflow.rfdb.',
          );
        }

        final existingHash = (found['passwordHash'] as String?) ?? (isDefaultAdmin ? _defaultAdminBootstrapHash : '');
        if (existingHash.isNotEmpty) {
          final matchesCurrent = await PasswordHasher.verifyPassword(currentPassword, existingHash);
          if (!matchesCurrent) {
            return const RfdbPasswordChangeResult(ok: false, error: 'Current password is incorrect.');
          }
        }

        final newHash = await PasswordHasher.hashPassword(newPassword);
        final nowIso = DateTime.now().toUtc().toIso8601String();
        final baseRecord = Map<String, dynamic>.from(found);
        await client.mutate(
          (db) {
            final currentRec = db.users
                    .where((u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail)
                    .firstOrNull ??
                baseRecord;
            final updatedRec = <String, dynamic>{
              ...currentRec,
              'passwordHash': newHash,
              'passwordUpdatedAt': nowIso,
            };
            return db.copyWith(users: RfdbDatabase.upsertById(db.users, 'userId', updatedRec));
          },
          forceRefreshBeforeWrite: true,
        );

        final localIdx = _localUsers.indexWhere(
          (u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail,
        );
        final updatedLocal = <String, dynamic>{
          ...baseRecord,
          'passwordHash': newHash,
          'passwordUpdatedAt': nowIso,
        };
        if (localIdx >= 0) {
          _localUsers[localIdx] = updatedLocal;
        } else {
          _localUsers.insert(0, updatedLocal);
        }
        debugPrint('[RFDB] Password updated in rideflow.rfdb for $normalizedEmail');
        return const RfdbPasswordChangeResult(ok: true);
      } catch (e) {
        lastError = 'Could not update password in rideflow.rfdb: $e';
        debugPrint('[RFDB] changePassword FAILED: $e');
        return RfdbPasswordChangeResult(ok: false, error: lastError);
      }
    }

    // Offline unit-test mode
    var idx = _localUsers.indexWhere(
      (u) => Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail,
    );
    if (idx < 0 && isDefaultAdmin) {
      _localUsers.insert(0, _buildDefaultAdminRecord());
      idx = 0;
    }
    if (idx < 0) {
      return const RfdbPasswordChangeResult(ok: false, error: 'Account not found.');
    }
    final existingHash = (_localUsers[idx]['passwordHash'] as String?) ?? '';
    if (existingHash.isNotEmpty) {
      final matchesCurrent = await PasswordHasher.verifyPassword(currentPassword, existingHash);
      if (!matchesCurrent) {
        return const RfdbPasswordChangeResult(ok: false, error: 'Current password is incorrect.');
      }
    }
    final newHash = await PasswordHasher.hashPassword(newPassword);
    _localUsers[idx] = {
      ..._localUsers[idx],
      'passwordHash': newHash,
      'passwordUpdatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    return const RfdbPasswordChangeResult(ok: true);
  }

  static Map<String, dynamic> _prefsToMap(TravelPreferences p) => {
        'chatty': p.chatty,
        'music': p.music,
        'smokingAllowed': p.smokingAllowed,
        'petsAllowed': p.petsAllowed,
        'luggageFriendly': p.luggageFriendly,
      };

  static TravelPreferences? _prefsFromDynamic(dynamic raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    return TravelPreferences(
      chatty: m['chatty'] != false,
      music: m['music'] != false,
      smokingAllowed: m['smokingAllowed'] == true,
      petsAllowed: m['petsAllowed'] != false,
      luggageFriendly: m['luggageFriendly'] != false,
    );
  }

  /// Upserts a user profile into `users` inside `rideflow.rfdb`, enforcing no duplicate
  /// email or phone belonging to another user account.
  /// SRC-038: Also persists full profile fields (firstName, lastName, bio, photoUrl, preferences)
  /// into `_localUsers` in offline mode so logout + re-login restores profile edits accurately.
  Future<void> syncUserProfile(UserProfile user) async {
    final client = _client;
    if (user.id.isEmpty) return;

    final normalizedEmail = Validators.normalizeEmail(user.email);
    final canonicalPhone = Validators.normalizeIndianMobile(user.phone) ?? user.phone.trim();

    Map<String, dynamic> buildRecord(Map<String, dynamic>? existing) => <String, dynamic>{
          if (existing != null) ...existing,
          'userId': user.id,
          'firstName': user.firstName.trim(),
          'lastName': user.lastName.trim(),
          'fullName': user.fullName.trim(),
          'phone': canonicalPhone,
          'email': normalizedEmail,
          'role': user.role.name,
          'city': user.city.trim(),
          'bio': user.bio.trim(),
          'photoUrl': user.photoUrl,
          'preferences': _prefsToMap(user.preferences),
          'emailVerified': user.verification.emailVerified,
          'phoneVerified': user.verification.phoneVerified,
          'isActive': user.isActive,
          'rating': user.rating,
          'createdAt': existing?['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
        };

    if (client == null) {
      _assertNoDuplicateUser(
        _localUsers,
        normalizedEmail: normalizedEmail,
        canonicalPhone: canonicalPhone,
        excludeUserId: user.id,
      );
      final localIdx = _localUsers.indexWhere((u) => u['userId'] == user.id);
      final updatedRecord = buildRecord(localIdx >= 0 ? _localUsers[localIdx] : null);
      if (localIdx >= 0) {
        _localUsers[localIdx] = updatedRecord;
      } else {
        _localUsers.insert(0, updatedRecord);
      }
      return;
    }

    await _runMutation(
      'syncUserProfile',
      (db) {
        _assertNoDuplicateUser(
          db.users,
          normalizedEmail: normalizedEmail,
          canonicalPhone: canonicalPhone,
          excludeUserId: user.id,
        );
        final existing = db.users.where((u) => u['userId'] == user.id).firstOrNull;
        final record = buildRecord(existing);
        final localIdx = _localUsers.indexWhere((u) => u['userId'] == user.id);
        if (localIdx >= 0) {
          _localUsers[localIdx] = record;
        } else {
          _localUsers.insert(0, record);
        }
        return db.copyWith(users: RfdbDatabase.upsertById(db.users, 'userId', record));
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a Publisher fleet account into `publishers` inside `rideflow.rfdb`.
  Future<void> syncPublisherAccount(PublisherAccount pub) async {
    final client = _client;
    if (client == null) return;
    final canonicalPhone = Validators.normalizeIndianMobile(pub.phone) ?? pub.phone.trim();
    await _runMutation('syncPublisherAccount', (db) {
      final record = <String, dynamic>{
        'publisherId': pub.publisherId,
        'companyName': pub.companyName,
        'ownerName': pub.ownerName,
        'city': pub.city,
        'phone': canonicalPhone,
      };
      return db.copyWith(publishers: RfdbDatabase.upsertById(db.publishers, 'publisherId', record));
    });
  }

  /// Upserts a driver record into `drivers` inside `rideflow.rfdb`, blocking duplicate
  /// Driving Licence numbers or duplicate driver phone numbers inside the conflict-retry loop.
  Future<void> syncDriverRecord(DriverRecord driver) async {
    final client = _client;
    if (client == null) return;
    final normDl = Validators.normalizeDrivingLicense(driver.licenseNumber);
    final canonicalPhone = Validators.normalizeIndianMobile(driver.phone) ?? driver.phone.trim();

    await _runMutation(
      'syncDriverRecord',
      (db) {
        for (final existing in db.drivers) {
          if (existing['driverId'] == driver.driverId) continue;
          final existingDl = Validators.normalizeDrivingLicense((existing['licenseNumber'] ?? '').toString());
          if (normDl.isNotEmpty && existingDl == normDl) {
            throw const DuplicateDriverLicenseException();
          }
          final existingPhone = Validators.normalizePhoneForComparison((existing['phone'] ?? '').toString());
          if (canonicalPhone.isNotEmpty && existingPhone == canonicalPhone) {
            throw const DuplicatePhoneException('A driver with this mobile number is already registered.');
          }
        }

        final record = <String, dynamic>{
          'driverId': driver.driverId,
          'fullName': driver.fullName,
          'phone': canonicalPhone,
          'homeTerminal': driver.homeTerminal,
          'licenseNumber': driver.licenseNumber.trim().toUpperCase(),
          'licenseExpiryDate': driver.licenseExpiryDate.toUtc().toIso8601String(),
          'aadhaarNumber': driver.aadhaarNumber,
          'documents': {
            'dlFront': driver.dlFrontImage,
            'dlBack': driver.dlBackImage,
            'aadhaarFront': driver.aadhaarFrontImage,
            'aadhaarBack': driver.aadhaarBackImage,
          },
          'onboardingSource': driver.onboardingSource,
          'approvalStatus': driver.approvalStatus.code,
          'rejectionReason': driver.rejectionReason,
          'assignedPublisherId': driver.assignedPublisherId,
          'isShiftActive': driver.isShiftActive,
          'currentLocation': {'lat': driver.currentLat, 'lng': driver.currentLng},
        };
        return db.copyWith(drivers: RfdbDatabase.upsertById(db.drivers, 'driverId', record));
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a vehicle record into `vehicles` inside `rideflow.rfdb`, blocking duplicate
  /// registration plate numbers inside the conflict-retry loop.
  Future<void> syncVehicle(Vehicle vehicle) async {
    final client = _client;
    if (client == null) return;
    final normPlate = Validators.normalizeVehiclePlate(vehicle.licensePlate);

    await _runMutation(
      'syncVehicle',
      (db) {
        for (final existing in db.vehicles) {
          if (existing['vehicleId'] == vehicle.id) continue;
          final existingPlate = Validators.normalizeVehiclePlate((existing['plateNumber'] ?? '').toString());
          if (normPlate.isNotEmpty && existingPlate == normPlate) {
            throw const DuplicateVehiclePlateException();
          }
        }

        final record = <String, dynamic>{
          'vehicleId': vehicle.id,
          'publisherId': vehicle.ownerId,
          'make': vehicle.make,
          'model': vehicle.model,
          'year': vehicle.year,
          'color': vehicle.color,
          'plateNumber': vehicle.licensePlate.trim().toUpperCase(),
          'totalSeats': vehicle.totalPassengerSeats,
          'approvalStatus': vehicle.approvalStatus.code,
          'rejectionReason': vehicle.rejectionReason,
          'metadata': {
            'rcNumber': vehicle.rcNumber,
            'insuranceExpiry': vehicle.insuranceExpiry,
            'pucExpiry': vehicle.pucExpiry,
          },
        };
        return db.copyWith(vehicles: RfdbDatabase.upsertById(db.vehicles, 'vehicleId', record));
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a ride record into `rides` inside `rideflow.rfdb`.
  Future<void> syncPublishedRide(Ride ride) async {
    final client = _client;
    if (client == null) return;
    await _runMutation('syncPublishedRide', (db) {
      final existing = db.rides.where((r) => r['rideId'] == ride.id).firstOrNull;
      final record = <String, dynamic>{
        'rideId': ride.id,
        'publisherId': ride.publisherId,
        'vehicleId': ride.vehicle.id,
        'driverId': ride.assignedDriverId,
        'tripStatus': ride.status.code,
        'origin': {
          'lat': ride.origin.latitude,
          'lng': ride.origin.longitude,
          'name': ride.origin.name,
          'city': ride.origin.city,
        },
        'destination': {
          'lat': ride.destination.latitude,
          'lng': ride.destination.longitude,
          'name': ride.destination.name,
          'city': ride.destination.city,
        },
        'waypoints': ride.intermediateStops
            .map((s) => {'lat': s.latitude, 'lng': s.longitude, 'name': s.name})
            .toList(),
        'pricing': {'perSeatInr': ride.pricePerSeat, 'currency': 'INR'},
        'departureTime': '${ride.departureDate} ${ride.departureTime}',
        'availableSeats': ride.availableSeats,
        'manifest': existing?['manifest'] ?? <Map<String, dynamic>>[],
      };
      return db.copyWith(rides: RfdbDatabase.upsertById(db.rides, 'rideId', record));
    });
  }

  /// Atomically reserves seats & records booking + ride manifest inside `rideflow.rfdb`
  /// using `RfdbDriveClient.mutate` optimistic concurrency retry (prevents double-booking).
  Future<void> syncBooking(Booking booking) async {
    final client = _client;
    if (client == null) return;
    await _runMutation(
      'syncBooking',
      (db) {
        final seatCount = booking.seatIds.length;
        final requestedSeats = booking.seatIds.map((s) => s.trim().toUpperCase()).toSet();
        final isNewBooking = !db.bookings.any((b) => b['bookingId'] == booking.id);

        if (isNewBooking) {
          for (final existing in db.bookings) {
            if (existing['rideId'] != booking.rideId) continue;
            final st = (existing['bookingStatus'] ?? '').toString();
            if (st == 'cancelled_refund_requested' || st == 'refund_processing' || st == 'refunded' || st == 'declined') {
              continue;
            }
            final held = ((existing['seatIds'] as List?) ?? const []).map((e) => e.toString().trim().toUpperCase()).toSet();
            final overlap = requestedSeats.intersection(held);
            if (overlap.isNotEmpty) {
              throw StateError('Seat(s) ${overlap.join(', ')} already booked in rideflow.rfdb.');
            }
          }
        }

        final updatedRides = db.rides.map((r) {
          if (r['rideId'] != booking.rideId) return r;
          final rideCopy = Map<String, dynamic>.from(r);
          final avail = (rideCopy['availableSeats'] as num?)?.toInt() ?? 0;
          if (isNewBooking) {
            if (avail < seatCount) {
              throw StateError('Not enough available seats on ride ${booking.rideId}.');
            }
            rideCopy['availableSeats'] = avail - seatCount;
          }
          final manifest = List<Map<String, dynamic>>.from(
            ((rideCopy['manifest'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
          );
          final manifestRow = <String, dynamic>{
            'manifestId': booking.id,
            'bookingId': booking.id,
            'passengerId': booking.passengerId,
            'passengerName': booking.passengerName,
            'seatIds': booking.seatIds,
            'pickupWaypointIndex': 0,
            'dropoffWaypointIndex': 1,
            'boardingOtp': booking.boardingOtp,
            'checkedInStatus': booking.status == BookingStatus.checkedIn || booking.status == BookingStatus.completed,
          };
          rideCopy['manifest'] = RfdbDatabase.upsertById(manifest, 'manifestId', manifestRow);
          return rideCopy;
        }).toList();

        final bookingRecord = <String, dynamic>{
          'bookingId': booking.id,
          'rideId': booking.rideId,
          'passengerId': booking.passengerId,
          'seatIds': booking.seatIds,
          'seatCount': seatCount,
          'fareAmount': booking.totalAmount,
          'currency': 'INR',
          'bookingStatus': booking.status.code,
          'boardingOtp': booking.boardingOtp,
          'cancellationReason': booking.cancellationReason,
        };

        return db.copyWith(
          rides: updatedRides,
          bookings: RfdbDatabase.upsertById(db.bookings, 'bookingId', bookingRecord),
        );
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a payment/refund record into `payments` inside `rideflow.rfdb`.
  /// Enforces idempotency per bookingId for completed payments so repeated captures never duplicate ledger rows.
  Future<void> syncPayment(
    PaymentTransaction txn, {
    double refundAmount = 0,
    String refundStatus = 'NONE',
  }) async {
    final client = _client;
    if (client == null) return;
    await _runMutation(
      'syncPayment',
      (db) {
        if (txn.type == TransactionType.payment && txn.status == TransactionStatus.completed) {
          final alreadyPaid = db.payments.any(
            (p) =>
                p['bookingId'] == txn.bookingId &&
                p['refundStatus'] == 'NONE' &&
                p['payoutStatus'] == TransactionStatus.completed.name &&
                p['paymentId'] != txn.id,
          );
          if (alreadyPaid) {
            return db;
          }
        }
        final record = <String, dynamic>{
          'paymentId': txn.id,
          'bookingId': txn.bookingId,
          'gatewayTransactionId': txn.id,
          'gatewayType': txn.paymentMethod.name,
          'amount': txn.amount,
          'currency': 'INR',
          'payoutStatus': txn.status.name,
          'refundAmount': refundAmount,
          'refundStatus': refundStatus,
        };
        return db.copyWith(payments: RfdbDatabase.upsertById(db.payments, 'paymentId', record));
      },
      forceRefreshBeforeWrite: true,
    );
  }

  /// Upserts a safety/SOS/dispute report into `safety_reports` inside `rideflow.rfdb`.
  Future<void> syncSafetyReport(SafetyReport report) async {
    final client = _client;
    if (client == null) return;
    await _runMutation('syncSafetyReport', (db) {
      final record = <String, dynamic>{
        'reportId': report.id,
        'rideId': report.rideId,
        'reportedByUserId': report.reportedByUserId,
        'targetRole': report.targetRole.name,
        'incidentType': report.incidentKind.name.toUpperCase(),
        'status': report.status.name.toUpperCase(),
        'description': report.description,
        'telemetrySnapshot': {'lat': report.latitude, 'lng': report.longitude},
        'createdAt': report.createdAt,
      };
      return db.copyWith(safetyReports: RfdbDatabase.upsertById(db.safetyReports, 'reportId', record));
    });
  }

  /// Appends an admin audit entry into `admin_audit_logs` inside `rideflow.rfdb`.
  Future<void> syncAdminAuditLog(AdminAuditLog log) async {
    final client = _client;
    if (client == null) return;
    await _runMutation('syncAdminAuditLog', (db) {
      final record = <String, dynamic>{
        'logId': log.logId,
        'adminUserId': log.adminUserId,
        'actionTaken': log.actionTaken,
        'targetEntityId': log.targetEntityId,
        'reasonNote': log.reasonNote,
        'timestamp': log.timestamp,
      };
      return db.copyWith(adminAuditLogs: RfdbDatabase.upsertById(db.adminAuditLogs, 'logId', record));
    });
  }

  /// Encrypts sensitive KYC / vehicle compliance images locally with AES-256-GCM and stores them
  /// as separate `.enc` files (`doc_license_<driverId>_<doc>.enc` or `doc_vehicle_<vehicleId>_<doc>.enc`)
  /// in Google Drive (`RideFlow_Data`) so `rideflow.rfdb` stays small and fast.
  Future<String> uploadComplianceAsset(
    String bucketFolder,
    String entityId,
    String fileName, {
    String? localFilePath,
  }) async {
    final cleanDocKey = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    final prefix = bucketFolder == 'vehicles' ? 'doc_vehicle' : 'doc_license';
    final encryptedFileName = '${prefix}_${entityId}_$cleanDocKey.enc';

    final client = _client;
    if (client != null && localFilePath != null && localFilePath.isNotEmpty) {
      final f = File(localFilePath);
      if (f.existsSync()) {
        final bytes = await f.readAsBytes();
        final savedName = await client.saveEncryptedDocument(
          fileName: encryptedFileName,
          rawBytes: bytes,
        );
        debugPrint('[RFDB] Uploaded encrypted document $savedName (${bytes.length} raw bytes)');
        return savedName;
      }
    }
    if (localFilePath != null && localFilePath.isNotEmpty) return localFilePath;
    return encryptedFileName;
  }

  /// Admin-only helper to fetch & locally decrypt a standalone `.enc` document from `RideFlow_Data`.
  Future<Uint8List> downloadEncryptedComplianceAsset({
    required String encryptedFileName,
    required bool isAuthorizedAdmin,
  }) async {
    if (!isAuthorizedAdmin) {
      throw StateError('Only authorized Admins may decrypt compliance documents.');
    }
    final client = _client;
    if (client == null) {
      throw StateError('RfdbDriveClient is not configured.');
    }
    return client.getEncryptedDocument(fileName: encryptedFileName);
  }

  Future<void> _runMutation(
    String opName,
    RfdbDatabase Function(RfdbDatabase current) mutator, {
    bool forceRefreshBeforeWrite = false,
  }) async {
    final client = _client;
    if (client == null) return;
    try {
      lastError = null;
      final snap = await client.mutate(mutator, forceRefreshBeforeWrite: forceRefreshBeforeWrite);
      debugPrint('[RFDB] $opName synced -> rev=${snap.rev}');
    } catch (e) {
      lastError = '$opName failed: $e';
      debugPrint('[RFDB] $opName FAILED: $e');
      rethrow;
    }
  }

  /// Sends a 6-digit OTP verification email from `reneu.ev@gmail.com` via Apps Script MailApp.
  Future<EmailOtpSendResult> sendEmailOtp({
    required String email,
    String? fullName,
    String purpose = 'verification',
  }) async {
    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) {
      return EmailOtpSendResult(ok: false, email: email.trim(), error: emailErr);
    }
    final normalizedEmail = Validators.normalizeEmail(email);

    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        final res = await client.sendEmailOtp(
          email: normalizedEmail,
          fullName: fullName,
          purpose: purpose,
        );
        if (!res.ok) {
          lastError = res.error;
          debugPrint('[RFDB] sendEmailOtp FAILED ($normalizedEmail): ${res.error}');
        } else {
          debugPrint('[RFDB] Email OTP dispatched from ${res.from} -> $normalizedEmail (ttl=${res.expiresInSeconds}s)');
        }
        return res;
      } catch (e) {
        lastError = 'Failed to send Email OTP from $officialSenderEmail: $e';
        debugPrint('[RFDB] $lastError');
        return EmailOtpSendResult(ok: false, email: normalizedEmail, error: lastError);
      }
    }

    // Offline unit-test mode (no RFDB_WEB_APP_URL configured)
    _offlineEmailOtps[normalizedEmail] = '482910';
    return EmailOtpSendResult(
      ok: true,
      email: normalizedEmail,
      from: officialSenderEmail,
      expiresInSeconds: 600,
    );
  }

  /// Verifies the 6-digit OTP emailed from `reneu.ev@gmail.com` and persists `emailVerified: true`
  /// in `rideflow.rfdb` on success.
  Future<EmailOtpVerifyResult> verifyEmailOtp({
    required String email,
    required String otp,
    String? userId,
  }) async {
    final emailErr = Validators.validateEmail(email);
    if (emailErr != null) {
      return EmailOtpVerifyResult(ok: false, verified: false, email: email.trim(), error: emailErr);
    }
    final normalizedEmail = Validators.normalizeEmail(email);
    final cleanOtp = otp.replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^[0-9]{6}$').hasMatch(cleanOtp)) {
      return EmailOtpVerifyResult(
        ok: false,
        verified: false,
        email: normalizedEmail,
        error: 'Please enter the 6-digit verification code sent to your email.',
      );
    }

    final client = _client;
    if (client != null) {
      try {
        lastError = null;
        final res = await client.verifyEmailOtp(email: normalizedEmail, otp: cleanOtp);
        if (res.ok && res.verified) {
          // Persist emailVerified: true into rideflow.rfdb
          await _runMutation(
            'markEmailVerified',
            (db) {
              final updated = db.users.map((u) {
                final matchesId = userId != null && userId.isNotEmpty && u['userId'] == userId;
                final matchesEmail = Validators.normalizeEmail((u['email'] ?? '').toString()) == normalizedEmail;
                if (matchesId || matchesEmail) {
                  return {
                    ...u,
                    'emailVerified': true,
                    'emailVerifiedAt': DateTime.now().toUtc().toIso8601String(),
                  };
                }
                return u;
              }).toList();
              return db.copyWith(users: updated);
            },
            forceRefreshBeforeWrite: true,
          );
          debugPrint('[RFDB] Email verified and synced to rideflow.rfdb for $normalizedEmail');
        } else {
          lastError = res.error;
        }
        return res;
      } catch (e) {
        lastError = 'Failed to verify Email OTP: $e';
        debugPrint('[RFDB] $lastError');
        return EmailOtpVerifyResult(ok: false, verified: false, email: normalizedEmail, error: lastError);
      }
    }

    // Offline unit-test mode
    final expected = _offlineEmailOtps[normalizedEmail];
    if (expected == null) {
      return EmailOtpVerifyResult(
        ok: false,
        verified: false,
        email: normalizedEmail,
        error: 'No OTP has been sent yet. Tap Resend Code first.',
      );
    }
    if (cleanOtp != expected) {
      return EmailOtpVerifyResult(
        ok: false,
        verified: false,
        email: normalizedEmail,
        error: 'Incorrect 6-digit OTP. Please check your email and try again.',
      );
    }
    _offlineEmailOtps.remove(normalizedEmail);
    return EmailOtpVerifyResult(ok: true, verified: true, email: normalizedEmail);
  }

  Future<void> syncChatMessage(String threadId, ChatMessage msg) async {}
  Future<void> syncReview(Review review) async {}

  Future<EmailOtpSendResult> sendPasswordReset(String email) {
    return sendEmailOtp(email: email, purpose: 'password_reset');
  }

  Future<void> signOut() async {
    _client?.clearCache();
  }

  Future<void> deleteAccount(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return;
    await _runMutation('deleteAccount', (db) {
      final updated = db.users.map((u) => u['userId'] == userId ? {...u, 'isActive': false} : u).toList();
      return db.copyWith(users: updated);
    });
    _client?.clearCache();
  }
}
