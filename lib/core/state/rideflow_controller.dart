import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../utils/validators.dart';
import '../models/rideflow_models.dart';
import '../services/device_biometric_auth_service.dart';
import '../services/fare_calculator.dart';
import '../services/kyc_document_ocr_service.dart';
import '../services/location_service.dart';
import '../services/rfdb_backend_service.dart';
import '../storage/rfdb_drive_client.dart';
import '../storage/session_state_store.dart';

final rideFlowProvider = ChangeNotifierProvider<RideFlowController>((ref) {
  return RideFlowController();
});

class RideFlowController extends ChangeNotifier {
  final RfdbBackendService rfdb;
  final LocationService locationService = LocationService();
  final KycDocumentOcrService kycOcrService;
  final DeviceBiometricAuthService biometricAuthService;
  final Set<String> _paymentsInFlight = {};

  bool hasCompletedOnboarding = false;
  bool isAuthenticated = false;
  UserRole activeRole = UserRole.passenger;
  String lastRoute = '';
  String phoneForOtp = '';
  String emailForOtp = '';
  String otpSenderEmail = RfdbBackendService.officialSenderEmail;
  bool emailOtpSent = false;
  String? lastOtpError;
  bool quickLoginEnabled = true;
  UserProfile? quickLoginUser;

  final Completer<void> _sessionCompleter = Completer<void>();
  Future<void> get sessionLoaded => _sessionCompleter.future;
  bool _hasHydrated = false;
  bool _isHydrating = false;
  bool _persistQueued = false;

  late UserProfile currentUser;
  late List<PublisherAccount> publishers;
  late String activePublisherId;
  late List<DriverRecord> drivers;
  late String activeDriverId;
  late List<Vehicle> vehicles;
  late List<Ride> rides;
  late List<PopularRoute> popularRoutes;
  late List<Booking> bookings;
  Booking? activeBooking;
  late List<PaymentTransaction> transactions;
  RefundDetail? activeRefund;
  late List<ChatThread> chatThreads;
  late Map<String, List<ChatMessage>> messagesByThread;
  late List<AppNotification> notifications;
  late List<RideAlert> rideAlerts;
  late List<Review> reviews;
  late List<EmergencyContact> emergencyContacts;
  late List<SafetyReport> safetyReports;
  late List<AdminAuditLog> adminAuditLogs;
  late List<ManagedAccount> managedAccounts;
  late List<FaqArticle> faqArticles;
  late DriverEarningsSummary driverEarnings;
  PlatformConfig platformConfig = const PlatformConfig();

  SearchQuery searchQuery = const SearchQuery();
  PublishRideDraft publishDraft = const PublishRideDraft();
  List<LocationPoint> placeSuggestions = LocationService.curatedIndianPlaces.take(15).toList();
  LocationPermissionState locationPermission = LocationPermissionState.unknown;
  LocationPoint? userCurrentLocation;
  bool isLocatingUser = false;
  bool isSearchingPlaces = false;
  String? locationStatusMessage;
  int _searchSeq = 0;
  int _idSeq = 1;
  String _nextId(String prefix) => '${prefix}_${DateTime.now().millisecondsSinceEpoch % 100000}_${_idSeq++}';
  Set<String> selectedSeatIds = {'P1'};
  PaymentMethodType selectedPaymentMethod = PaymentMethodType.upi;
  PaymentResult? lastPaymentResult;
  bool simulatePaymentFailure = false;
  bool liveLocationShared = true;
  bool pushNotificationsEnabled = true;
  bool tripOffersEnabled = false;

  String? lastSyncError;

  void _requireAuthenticated(String actionLabel) {
    if (!isAuthenticated || currentUser.id.trim().isEmpty) {
      throw StateError('Authentication required to $actionLabel. Please sign in first.');
    }
  }

  static String _formatDateLabel(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[dt.month - 1]} ${dt.day.toString().padLeft(2, '0')}, ${dt.year}';
  }

  void setPushNotificationsEnabled(bool value) {
    pushNotificationsEnabled = value;
    notifyListeners();
  }

  void setTripOffersEnabled(bool value) {
    tripOffersEnabled = value;
    notifyListeners();
  }

  RideFlowController({
    RfdbBackendService? rfdbService,
    KycDocumentOcrService? kycOcrService,
    DeviceBiometricAuthService? biometricAuthService,
    bool autoLoadSession = true,
  })  : rfdb = rfdbService ?? RfdbBackendService(),
        kycOcrService = kycOcrService ?? const KycDocumentOcrService(),
        biometricAuthService = biometricAuthService ?? const DeviceBiometricAuthService() {
    _initEmptyState();
    if (autoLoadSession) {
      hydrateFromStorage();
    } else if (!_sessionCompleter.isCompleted) {
      _sessionCompleter.complete();
    }
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_isHydrating && _hasHydrated) {
      _schedulePersist();
    }
  }

  void _schedulePersist() {
    if (_persistQueued) return;
    _persistQueued = true;
    Future.microtask(() async {
      _persistQueued = false;
      await _saveSession();
    });
  }

  /// Immediately flushes the full login session & workspace state to SharedPreferences
  /// (called when app goes to background or on critical auth transitions).
  Future<void> saveFullStateNow() => _saveSession();

  /// Records the active route so returning from another app (e.g., Gmail for OTP or WhatsApp)
  /// restores the exact screen without restarting from Splash/Login.
  void recordRoute(String location) {
    final loc = location.trim();
    if (loc.isEmpty || loc == '/splash' || loc == '/onboarding' || loc == '/login' || loc == '/register') {
      return;
    }
    if (loc == lastRoute) return;
    lastRoute = loc;
    if (_hasHydrated && !_isHydrating) {
      _schedulePersist();
    }
  }

  /// Resolves the best startup route for the current session state.
  String resolveInitialRoute() {
    if (isAuthenticated) {
      final saved = lastRoute.trim();
      const safeRestorePrefixes = [
        '/otp',
        '/phone-email-verification',
        '/home',
        '/driver-dashboard',
        '/driver-portal',
        '/admin',
        '/vehicles',
        '/profile',
        '/settings',
        '/transactions',
        '/passenger-trips',
        '/chat',
        '/notifications',
        '/safety',
        '/help',
        '/publish/',
      ];
      if (saved.isNotEmpty && safeRestorePrefixes.any((p) => saved == p || saved.startsWith(p))) {
        return saved;
      }
      return routeForRole(activeRole);
    }
    return hasCompletedOnboarding ? '/login' : '/onboarding';
  }

  /// Hydrates the full saved session & workspace snapshot from SharedPreferences (idempotent).
  ///
  /// When [requireLoginOnColdStart] is `true` (used in `main()` when the app is closed and relaunched),
  /// all saved workspace data and the linked `quickLoginUser` (for Fingerprint / Device PIN login)
  /// are preserved, while `isAuthenticated` is reset to `false` so the app always prompts for login.
  Future<void> hydrateFromStorage({bool requireLoginOnColdStart = false}) async {
    if (_hasHydrated) return _sessionCompleter.future;
    _isHydrating = true;
    try {
      final restored = await SessionStateStore.load();
      if (restored != null) {
        hasCompletedOnboarding = restored.hasCompletedOnboarding;
        isAuthenticated = requireLoginOnColdStart ? false : restored.isAuthenticated;
        activeRole = restored.activeRole;
        lastRoute = requireLoginOnColdStart ? '' : restored.lastRoute;
        phoneForOtp = restored.phoneForOtp;
        emailForOtp = restored.emailForOtp;
        otpSenderEmail = restored.otpSenderEmail;
        emailOtpSent = restored.emailOtpSent;
        quickLoginEnabled = restored.quickLoginEnabled;
        quickLoginUser = restored.quickLoginUser ??
            ((restored.currentUser.email.isNotEmpty || restored.currentUser.phone.isNotEmpty)
                ? restored.currentUser
                : null);
        currentUser = requireLoginOnColdStart
            ? const UserProfile(id: '', firstName: '', lastName: '', email: '', phone: '', city: '')
            : restored.currentUser;
        activePublisherId = restored.activePublisherId;
        publishers = List<PublisherAccount>.from(restored.publishers);
        activeDriverId = restored.activeDriverId;
        drivers = List<DriverRecord>.from(restored.drivers);
        vehicles = List<Vehicle>.from(restored.vehicles);
        rides = List<Ride>.from(restored.rides);
        bookings = List<Booking>.from(restored.bookings);
        activeBooking = restored.activeBookingId != null
            ? bookings.where((b) => b.id == restored.activeBookingId).firstOrNull
            : bookings.firstOrNull;
        transactions = List<PaymentTransaction>.from(restored.transactions);
        safetyReports = List<SafetyReport>.from(restored.safetyReports);
        adminAuditLogs = List<AdminAuditLog>.from(restored.adminAuditLogs);
        managedAccounts = List<ManagedAccount>.from(restored.managedAccounts);
        notifications = List<AppNotification>.from(restored.notifications);
        platformConfig = restored.platformConfig;
        if (restored.publishDraft != null) {
          publishDraft = restored.publishDraft!;
        }
        chatThreads = List<ChatThread>.from(restored.chatThreads);
        messagesByThread = restored.messagesByThread.map(
          (k, v) => MapEntry(k, List<ChatMessage>.from(v)),
        );
        rideAlerts = List<RideAlert>.from(restored.rideAlerts);
        reviews = List<Review>.from(restored.reviews);
        emergencyContacts = List<EmergencyContact>.from(restored.emergencyContacts);
        liveLocationShared = restored.liveLocationShared;
        pushNotificationsEnabled = restored.pushNotificationsEnabled;
        tripOffersEnabled = restored.tripOffersEnabled;
      }
    } catch (e) {
      debugPrint('[RideFlowController] Session hydration error: $e');
    } finally {
      _hasHydrated = true;
      _isHydrating = false;
      if (!_sessionCompleter.isCompleted) {
        _sessionCompleter.complete();
      }
      super.notifyListeners();
    }
    if (rfdb.isDriveConnected) {
      _trackBgSync(refreshFromDrive());
    }
  }

  /// Hydrates core records (publishers, managed accounts, drivers, vehicles) from `rideflow.rfdb` on Google Drive.
  Future<void> refreshFromDrive() async {
    try {
      lastSyncError = null;
      final snap = await rfdb.refreshFromDrive();
      if (snap != null) {
        _applyDatabaseSnapshot(snap.database);
      }
      notifyListeners();
    } catch (e) {
      lastSyncError = 'Drive sync failed: $e';
      notifyListeners();
      rethrow;
    }
  }

  void _applyDatabaseSnapshot(dynamic db) {
    // Hydrate Publishers so Driver direct sign-up can validate Publisher IDs from rideflow.rfdb
    final loadedPublishers = <PublisherAccount>[];
    for (final p in db.publishers) {
      final pid = (p['publisherId'] ?? '').toString();
      if (pid.isEmpty) continue;
      loadedPublishers.add(PublisherAccount(
        publisherId: pid,
        companyName: (p['companyName'] ?? 'Fleet $pid').toString(),
        ownerName: (p['ownerName'] ?? '').toString(),
        city: (p['city'] ?? '').toString(),
        phone: (p['phone'] ?? '').toString(),
      ));
    }
    if (loadedPublishers.isNotEmpty) {
      publishers = loadedPublishers;
      if (activePublisherId.isEmpty) activePublisherId = loadedPublishers.first.publisherId;
    }

    // Hydrate Managed Accounts from `users`
    for (final u in db.users) {
      final uid = (u['userId'] ?? '').toString();
      if (uid.isEmpty) continue;
      final roleName = (u['role'] ?? 'passenger').toString();
      final role = UserRole.values.where((r) => r.name == roleName).firstOrNull ?? UserRole.passenger;
      _registerManagedAccount(ManagedAccount(
        accountId: uid,
        name: (u['fullName'] ?? 'Member').toString(),
        email: (u['email'] ?? '').toString(),
        role: role,
        isSuspended: u['isActive'] == false,
      ));
    }
  }

  void _trackBgSync(Future<void> future) {
    future.catchError((Object e) {
      lastSyncError = e.toString();
      debugPrint('[RFDB] Background sync error: $e');
      notifyListeners();
    });
  }

  Future<void> _saveSession() async {
    await SessionStateStore.save(
      PersistedAppState(
        hasCompletedOnboarding: hasCompletedOnboarding,
        isAuthenticated: isAuthenticated,
        activeRole: activeRole,
        lastRoute: lastRoute,
        phoneForOtp: phoneForOtp,
        emailForOtp: emailForOtp,
        otpSenderEmail: otpSenderEmail,
        emailOtpSent: emailOtpSent,
        quickLoginEnabled: quickLoginEnabled,
        quickLoginUser: quickLoginUser,
        currentUser: currentUser,
        activePublisherId: activePublisherId,
        publishers: publishers,
        activeDriverId: activeDriverId,
        drivers: drivers,
        vehicles: vehicles,
        rides: rides,
        bookings: bookings,
        activeBookingId: activeBooking?.id,
        transactions: transactions,
        safetyReports: safetyReports,
        adminAuditLogs: adminAuditLogs,
        managedAccounts: managedAccounts,
        notifications: notifications,
        platformConfig: platformConfig,
        publishDraft: publishDraft,
        chatThreads: chatThreads,
        messagesByThread: messagesByThread,
        rideAlerts: rideAlerts,
        reviews: reviews,
        emergencyContacts: emergencyContacts,
        liveLocationShared: liveLocationShared,
        pushNotificationsEnabled: pushNotificationsEnabled,
        tripOffersEnabled: tripOffersEnabled,
      ),
    );
  }

  String routeForRole(UserRole role) {
    return switch (role) {
      UserRole.passenger => '/home',
      UserRole.driver => '/driver-portal',
      UserRole.publisher => '/driver-dashboard',
      UserRole.admin => '/admin',
    };
  }

  Future<void> switchRole(UserRole role) async {
    activeRole = role;
    currentUser = currentUser.copyWith(role: role);
    await _saveSession();
    _trackBgSync(rfdb.syncUserProfile(currentUser));
    notifyListeners();
  }

  void _initEmptyState() {
    currentUser = const UserProfile(
      id: '',
      firstName: '',
      lastName: '',
      email: '',
      phone: '',
      city: '',
      role: UserRole.passenger,
      bio: '',
      memberSince: '2026',
      rating: 0.0,
      reviewCount: 0,
      ridesTaken: 0,
      ridesPublished: 0,
      verification: VerificationState(
        phoneVerified: false,
        emailVerified: false,
        governmentIdStatus: VerificationStatus.unverified,
        driverLicenseStatus: VerificationStatus.unverified,
        selfieStatus: VerificationStatus.unverified,
      ),
    );

    publishers = [];
    activePublisherId = '';
    drivers = [];
    activeDriverId = '';
    vehicles = [];
    rides = [];
    popularRoutes = [];

    driverEarnings = const DriverEarningsSummary(
      totalEarnings: 0.0,
      commissionDeducted: 0.0,
      pendingPayout: 0.0,
      growthPercent: 0.0,
      activeRidesCount: 0,
      pendingRequestsCount: 0,
      upcomingRidesCount: 0,
      averageRating: 0.0,
      chartPoints: [
        DailyEarningPoint('Mon', 0),
        DailyEarningPoint('Tue', 0),
        DailyEarningPoint('Wed', 0),
        DailyEarningPoint('Thu', 0),
        DailyEarningPoint('Fri', 0),
        DailyEarningPoint('Sat', 0),
        DailyEarningPoint('Sun', 0),
      ],
    );

    bookings = [];
    activeBooking = null;
    transactions = [];
    activeRefund = null;
    safetyReports = [];
    adminAuditLogs = [];
    managedAccounts = [];
    chatThreads = [];
    messagesByThread = {};
    notifications = [];
    rideAlerts = [];
    reviews = [];
    emergencyContacts = [];
    liveLocationShared = true;
    pushNotificationsEnabled = true;
    tripOffersEnabled = false;
    publishDraft = PublishRideDraft(
      date: _formatDateLabel(DateTime.now().add(const Duration(days: 1))),
    );

    faqArticles = const [
      FaqArticle(
        id: 'faq_1',
        category: 'Boarding OTP',
        question: 'How does the 4-Digit Boarding OTP work?',
        answer: 'Upon INR payment capture, RideFlow issues a 4-digit numeric boarding OTP on your e-ticket. Your Driver enters this OTP at pickup to check you in securely.',
      ),
      FaqArticle(
        id: 'faq_2',
        category: '3-Tier Cancellation & Refund',
        question: 'What is the tiered cancellation refund policy?',
        answer: '>24h before departure: 100% refund minus processor fees. 4–24h prior: 50% refund. <4h prior: 0% non-refundable. Driver or Admin cancellations always refund 100%.',
      ),
      FaqArticle(
        id: 'faq_3',
        category: 'Compliance & Approvals',
        question: 'Why must Drivers and Vehicles be Admin-approved?',
        answer: 'For passenger safety, every Driver Licence and Vehicle (RC, Commercial Insurance, PUC) stays in pending_verification / pending_approval until audited by an Admin.',
      ),
    ];
  }

  void _registerManagedAccount(ManagedAccount account) {
    if (account.accountId.isEmpty) return;
    final idx = managedAccounts.indexWhere((a) => a.accountId == account.accountId);
    if (idx >= 0) {
      managedAccounts = [
        ...managedAccounts.sublist(0, idx),
        account,
        ...managedAccounts.sublist(idx + 1),
      ];
    } else {
      managedAccounts = [account, ...managedAccounts];
    }
  }

  String _todayLabel() {
    final now = DateTime.now();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[now.month - 1]} ${now.day.toString().padLeft(2, '0')}, ${now.year}';
  }

  // --- Auth & Verification ---

  Future<void> completeOnboarding() async {
    hasCompletedOnboarding = true;
    await _saveSession();
    notifyListeners();
  }

  bool get canUseDevicePinOrBiometricLogin =>
      quickLoginEnabled && quickLoginUser != null && (quickLoginUser!.email.isNotEmpty || quickLoginUser!.phone.isNotEmpty);

  Future<void> setQuickLoginEnabled(bool enabled) async {
    quickLoginEnabled = enabled;
    await _saveSession();
    notifyListeners();
  }

  /// Signs in using EITHER Email ID OR 10-digit Indian Mobile Number + Password.
  /// Default admin (`reneu.ev@gmail.com`) and added Admin accounts automatically route to `/admin`.
  Future<void> signInWithIdentifier(String identifier, String password, {UserRole? role}) async {
    final isEmail = Validators.isEmailIdentifier(identifier);
    final normalizedEmail = isEmail ? Validators.normalizeEmail(identifier) : '';
    final canonicalPhone = isEmail ? '' : (Validators.normalizeIndianMobile(identifier) ?? identifier.trim());

    final authRes = await rfdb.signInWithIdentifier(identifier, password);
    if (!authRes.ok) {
      throw StateError(authRes.error ?? 'Invalid email/mobile or password.');
    }

    final resolvedEmail = (authRes.email != null && authRes.email!.isNotEmpty)
        ? Validators.normalizeEmail(authRes.email!)
        : (normalizedEmail.isNotEmpty ? normalizedEmail : currentUser.email);
    final resolvedPhone = (authRes.phone != null && authRes.phone!.isNotEmpty)
        ? authRes.phone!
        : (canonicalPhone.isNotEmpty ? canonicalPhone : currentUser.phone);

    // Default admin (reneu.ev@gmail.com) and any stored Admin account ALWAYS land in Admin role by default!
    final isAdminAccount = resolvedEmail == RfdbBackendService.defaultAdminEmail || authRes.role == UserRole.admin;
    if (isAdminAccount) {
      activeRole = UserRole.admin;
    } else if (role != null) {
      activeRole = role;
    } else if (authRes.role != null) {
      activeRole = authRes.role!;
    }

    final derivedName = resolvedEmail.contains('@') ? resolvedEmail.split('@').first : 'Member';
    final resolvedId = authRes.userId ?? (currentUser.id.isNotEmpty ? currentUser.id : _nextId('user'));
    final existingParts = (authRes.fullName ?? '').trim().split(' ').where((p) => p.isNotEmpty).toList();
    final resolvedFirst = (authRes.firstName != null && authRes.firstName!.trim().isNotEmpty)
        ? authRes.firstName!.trim()
        : (existingParts.isNotEmpty
            ? existingParts.first
            : (currentUser.firstName.isNotEmpty ? currentUser.firstName : derivedName));
    final resolvedLast = (authRes.lastName != null && authRes.lastName!.trim().isNotEmpty)
        ? authRes.lastName!.trim()
        : (existingParts.length > 1 ? existingParts.skip(1).join(' ') : currentUser.lastName);
    currentUser = currentUser.copyWith(
      id: resolvedId,
      firstName: resolvedFirst,
      lastName: resolvedLast,
      role: activeRole,
      email: resolvedEmail,
      phone: resolvedPhone,
      city: (authRes.city ?? '').isNotEmpty ? authRes.city : currentUser.city,
      bio: authRes.bio ?? currentUser.bio,
      photoUrl: authRes.photoUrl ?? currentUser.photoUrl,
      preferences: authRes.preferences ?? currentUser.preferences,
      verification: currentUser.verification.copyWith(
        emailVerified: authRes.emailVerified,
        phoneVerified: authRes.phoneVerified,
      ),
    );
    emailForOtp = currentUser.email;
    phoneForOtp = currentUser.phone;
    quickLoginUser = currentUser;
    _registerManagedAccount(ManagedAccount(
      accountId: currentUser.id,
      name: currentUser.fullName.isNotEmpty ? currentUser.fullName : derivedName,
      email: currentUser.email,
      role: activeRole,
    ));
    isAuthenticated = true;
    hasCompletedOnboarding = true;
    lastRoute = routeForRole(activeRole);
    await _saveSession();
    _trackBgSync(rfdb.syncUserProfile(currentUser));
    notifyListeners();
  }

  /// Backward-compatible wrapper calling [signInWithIdentifier].
  Future<void> signInWithEmail(String email, String password, {UserRole? role}) =>
      signInWithIdentifier(email, password, role: role);

  /// Authenticates using Android/iOS Fingerprint, Face, or Device PIN / Pattern / Passcode
  /// and restores the linked user's verified session from `rideflow.rfdb`.
  Future<void> signInWithDeviceBiometrics({UserRole? role}) async {
    final linked = quickLoginUser;
    if (!quickLoginEnabled || linked == null || (linked.email.isEmpty && linked.phone.isEmpty)) {
      throw StateError(
        'Sign in once with your Email/Mobile and Password to enable Fingerprint / Device PIN login on this device.',
      );
    }

    final displayId = linked.email.isNotEmpty ? linked.email : linked.phone;
    final auth = await biometricAuthService.authenticate(
      reason: 'Use Fingerprint or Device PIN to sign in as $displayId',
    );
    if (!auth.authenticated) {
      throw StateError(auth.error ?? 'Fingerprint / Device PIN verification failed.');
    }

    final verifyRes = await rfdb.lookupAccountForQuickLogin(
      email: linked.email,
      phone: linked.phone,
    );
    if (!verifyRes.ok) {
      throw StateError(verifyRes.error ?? 'Could not verify account for quick login.');
    }

    final resolvedEmail = (verifyRes.email ?? linked.email).trim().toLowerCase();
    final resolvedPhone = (verifyRes.phone ?? linked.phone).trim();
    final isAdminAccount = resolvedEmail == RfdbBackendService.defaultAdminEmail ||
        verifyRes.role == UserRole.admin ||
        linked.role == UserRole.admin;

    if (isAdminAccount) {
      activeRole = UserRole.admin;
    } else if (role != null) {
      activeRole = role;
    } else if (verifyRes.role != null) {
      activeRole = verifyRes.role!;
    } else {
      activeRole = linked.role;
    }

    final nameParts = (verifyRes.fullName ?? linked.fullName).trim().split(' ').where((p) => p.isNotEmpty).toList();
    currentUser = linked.copyWith(
      id: (verifyRes.userId != null && verifyRes.userId!.isNotEmpty) ? verifyRes.userId : linked.id,
      firstName: (verifyRes.firstName != null && verifyRes.firstName!.trim().isNotEmpty)
          ? verifyRes.firstName!.trim()
          : (nameParts.isNotEmpty ? nameParts.first : linked.firstName),
      lastName: (verifyRes.lastName != null && verifyRes.lastName!.trim().isNotEmpty)
          ? verifyRes.lastName!.trim()
          : (nameParts.length > 1 ? nameParts.skip(1).join(' ') : linked.lastName),
      email: resolvedEmail,
      phone: resolvedPhone,
      city: (verifyRes.city ?? '').isNotEmpty ? verifyRes.city : linked.city,
      bio: verifyRes.bio ?? linked.bio,
      photoUrl: verifyRes.photoUrl ?? linked.photoUrl,
      preferences: verifyRes.preferences ?? linked.preferences,
      role: activeRole,
      verification: linked.verification.copyWith(
        emailVerified: verifyRes.emailVerified || linked.verification.emailVerified,
        phoneVerified: verifyRes.phoneVerified || linked.verification.phoneVerified,
      ),
    );
    quickLoginUser = currentUser;
    emailForOtp = currentUser.email;
    phoneForOtp = currentUser.phone;
    isAuthenticated = true;
    hasCompletedOnboarding = true;
    lastRoute = routeForRole(activeRole);
    await _saveSession();
    notifyListeners();
  }

  bool get isCurrentUserAdmin =>
      activeRole == UserRole.admin ||
      currentUser.role == UserRole.admin ||
      Validators.normalizeEmail(currentUser.email) == RfdbBackendService.defaultAdminEmail;

  /// Admin-only action: creates another Admin account directly inside `rideflow.rfdb`
  /// with salted PBKDF2-SHA256 password hash, duplicate email/phone protection, and audit logging.
  Future<ManagedAccount> adminAddAdmin({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String city = 'India',
  }) async {
    if (!isCurrentUserAdmin) {
      throw StateError('Only an authorized Admin can add another Admin account.');
    }
    final cleanName = fullName.trim();
    final normalizedEmail = Validators.normalizeEmail(email);
    final canonicalPhone = Validators.normalizeIndianMobile(phone) ?? phone.trim();
    final newAdminId = _nextId('admin');

    final regRes = await rfdb.registerWithEmail(
      userId: newAdminId,
      fullName: cleanName,
      email: normalizedEmail,
      phone: canonicalPhone,
      city: city.trim().isEmpty ? 'India' : city.trim(),
      password: password,
      role: UserRole.admin,
    );
    if (!regRes.ok) {
      lastSyncError = regRes.error;
      notifyListeners();
      throw StateError(regRes.error ?? 'Could not create Admin account in rideflow.rfdb.');
    }

    final created = ManagedAccount(
      accountId: regRes.userId ?? newAdminId,
      name: cleanName,
      email: normalizedEmail,
      role: UserRole.admin,
    );
    _registerManagedAccount(created);
    _appendAudit(
      'ADD_ADMIN',
      created.accountId,
      'Added new Admin account ($cleanName • $normalizedEmail) by ${currentUser.email.isNotEmpty ? currentUser.email : RfdbBackendService.defaultAdminEmail}.',
    );
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'New Admin Account Added',
        body: '$cleanName ($normalizedEmail) now has Admin access.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    await _saveSession();
    notifyListeners();
    return created;
  }

  /// Changes the currently signed-in user's / Admin's password inside `rideflow.rfdb`.
  Future<RfdbPasswordChangeResult> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final targetEmail = Validators.normalizeEmail(currentUser.email);
    if (targetEmail.isEmpty) {
      return const RfdbPasswordChangeResult(ok: false, error: 'Please sign in first before changing your password.');
    }
    final res = await rfdb.changePassword(
      email: targetEmail,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    if (res.ok && isCurrentUserAdmin) {
      _appendAudit(
        'CHANGE_PASSWORD',
        currentUser.id.isNotEmpty ? currentUser.id : targetEmail,
        'Admin ($targetEmail) updated account password securely.',
      );
      await _saveSession();
      notifyListeners();
    }
    return res;
  }

  Future<void> signInWithGoogle({UserRole? role}) async {
    if (role != null) activeRole = role;
    final resolvedId = currentUser.id.isNotEmpty ? currentUser.id : _nextId('user');
    currentUser = currentUser.copyWith(id: resolvedId, role: activeRole);
    _registerManagedAccount(ManagedAccount(
      accountId: currentUser.id,
      name: currentUser.fullName.isNotEmpty ? currentUser.fullName : 'Google User',
      email: currentUser.email,
      role: activeRole,
    ));
    isAuthenticated = true;
    hasCompletedOnboarding = true;
    await _saveSession();
    _trackBgSync(rfdb.syncUserProfile(currentUser));
    notifyListeners();
  }

  Future<void> registerUser({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String city,
    required String password,
    required UserRole role,
    String? publisherId,
    String? licenseNumber,
    String? aadhaarNumber,
    String? dlFrontImage,
    String? dlBackImage,
    String? aadhaarFrontImage,
    String? aadhaarBackImage,
  }) async {
    final cleanFirst = firstName.trim();
    final cleanLast = lastName.trim();
    final fullName = '$cleanFirst $cleanLast'.trim();
    final normalizedEmail = Validators.normalizeEmail(email);
    final canonicalPhone = Validators.normalizeIndianMobile(phone) ?? phone.trim();
    final newUserId = _nextId('user');

    // Pre-validate Driver KYC (DL + Aadhaar format + on-device OCR) BEFORE writing account to rideflow.rfdb
    if (role == UserRole.driver && publisherId != null && publisherId.trim().isNotEmpty) {
      final matched = findPublisherById(publisherId);
      if (matched == null) {
        throw InputValidationException('Invalid Publisher ID "$publisherId".');
      }
      final dlErr = Validators.validateIndianDrivingLicense(licenseNumber ?? '');
      if (dlErr != null) throw InputValidationException(dlErr);
      final aadErr = Validators.validateIndianAadhaar(aadhaarNumber ?? '');
      if (aadErr != null) throw InputValidationException(aadErr);

      final dlOcr = await kycOcrService.verifyDrivingLicensePhotos(
        enteredLicenseNumber: licenseNumber ?? '',
        dlFrontPath: dlFrontImage ?? '',
        dlBackPath: dlBackImage,
      );
      if (!dlOcr.isValid) throw InputValidationException(dlOcr.message);

      final aadOcr = await kycOcrService.verifyAadhaarPhotos(
        enteredAadhaarNumber: aadhaarNumber ?? '',
        aadhaarFrontPath: aadhaarFrontImage ?? '',
        aadhaarBackPath: aadhaarBackImage,
      );
      if (!aadOcr.isValid) throw InputValidationException(aadOcr.message);
    }

    // Sync & check duplicates inside RfdbDriveClient BEFORE mutating local state!
    final regRes = await rfdb.registerWithEmail(
      userId: newUserId,
      fullName: fullName,
      email: normalizedEmail,
      phone: canonicalPhone,
      city: city.trim(),
      password: password,
      role: role,
    );
    if (!regRes.ok) {
      lastSyncError = regRes.error;
      notifyListeners();
      throw StateError(regRes.error ?? 'Registration sync to rideflow.rfdb failed.');
    }

    activeRole = role;
    currentUser = currentUser.copyWith(
      id: (regRes.userId != null && regRes.userId!.isNotEmpty) ? regRes.userId : newUserId,
      firstName: cleanFirst.isNotEmpty ? cleanFirst : currentUser.firstName,
      lastName: cleanLast.isNotEmpty ? cleanLast : currentUser.lastName,
      email: normalizedEmail,
      phone: canonicalPhone,
      city: city.trim().isNotEmpty ? city.trim() : currentUser.city,
      role: role,
      verification: currentUser.verification.copyWith(
        emailVerified: false,
        phoneVerified: false,
      ),
    );
    lastSyncError = null;
    _registerManagedAccount(ManagedAccount(
      accountId: currentUser.id,
      name: currentUser.fullName.isNotEmpty ? currentUser.fullName : 'RideFlow User',
      email: currentUser.email,
      role: role,
    ));
    if (role == UserRole.publisher) {
      createPublisherAccount(
        companyName: currentUser.fullName.isNotEmpty ? '${currentUser.fullName} Fleet' : 'My Fleet',
        ownerName: currentUser.fullName.isNotEmpty ? currentUser.fullName : 'Publisher Owner',
        city: currentUser.city.isNotEmpty ? currentUser.city : 'India',
        phone: currentUser.phone,
      );
    } else if (role == UserRole.driver && publisherId != null && publisherId.trim().isNotEmpty) {
      final matched = findPublisherById(publisherId);
      if (matched != null) {
        await submitDriverLicense(
          fullName: currentUser.fullName,
          phone: currentUser.phone,
          homeTerminal: currentUser.city,
          licenseNumber: (licenseNumber ?? '').trim(),
          aadhaarNumber: (aadhaarNumber ?? '').trim(),
          expiryDate: DateTime.now().add(const Duration(days: 1095)),
          publisherId: matched.publisherId,
          dlFrontImage: dlFrontImage ?? '',
          dlBackImage: dlBackImage ?? '',
          aadhaarFrontImage: aadhaarFrontImage ?? '',
          aadhaarBackImage: aadhaarBackImage ?? '',
          onboardingSource: 'Driver Direct Sign-Up',
        );
      }
    }
    phoneForOtp = currentUser.phone;
    emailForOtp = currentUser.email;
    quickLoginUser = currentUser;
    emailOtpSent = false;
    lastOtpError = null;
    isAuthenticated = true;
    hasCompletedOnboarding = true;
    await _saveSession();
    notifyListeners();
  }

  Future<EmailOtpSendResult> sendPasswordReset(String email) => rfdb.sendPasswordReset(email);

  /// Sends a 6-digit verification OTP email from `reneu.ev@gmail.com` via Apps Script MailApp.
  Future<EmailOtpSendResult> sendEmailOtp({
    String? email,
    String? fullName,
    String purpose = 'verification',
  }) async {
    final targetEmail = Validators.normalizeEmail(
      (email != null && email.trim().isNotEmpty)
          ? email
          : (emailForOtp.isNotEmpty ? emailForOtp : currentUser.email),
    );
    final res = await rfdb.sendEmailOtp(
      email: targetEmail,
      fullName: fullName ?? (currentUser.fullName.isNotEmpty ? currentUser.fullName : null),
      purpose: purpose,
    );
    if (res.ok) {
      emailForOtp = res.email;
      otpSenderEmail = res.from;
      emailOtpSent = true;
      lastOtpError = null;
    } else {
      lastOtpError = res.error;
    }
    notifyListeners();
    return res;
  }

  /// Verifies the 6-digit Email OTP sent from `reneu.ev@gmail.com` and marks `emailVerified = true`.
  Future<EmailOtpVerifyResult> verifyEmailOtp(String code, {String? email}) async {
    final targetEmail = Validators.normalizeEmail(
      (email != null && email.trim().isNotEmpty)
          ? email
          : (emailForOtp.isNotEmpty ? emailForOtp : currentUser.email),
    );
    final res = await rfdb.verifyEmailOtp(
      email: targetEmail,
      otp: code,
      userId: currentUser.id.isNotEmpty ? currentUser.id : null,
    );
    if (res.ok && res.verified) {
      currentUser = currentUser.copyWith(
        email: currentUser.email.isEmpty ? targetEmail : currentUser.email,
        verification: currentUser.verification.copyWith(emailVerified: true),
      );
      lastOtpError = null;
      isAuthenticated = true;
      hasCompletedOnboarding = true;
      await _saveSession();
    } else {
      lastOtpError = res.error;
    }
    notifyListeners();
    return res;
  }

  Future<bool> verifyOtp(String code) async {
    final res = await verifyEmailOtp(code);
    return res.ok && res.verified;
  }

  Future<void> submitIdVerification(String docType) async {
    await rfdb.uploadComplianceAsset('licenses', currentUser.id, '$docType.jpg');
    currentUser = currentUser.copyWith(
      verification: currentUser.verification.copyWith(
        governmentIdStatus: VerificationStatus.verified,
        driverLicenseStatus: VerificationStatus.verified,
        selfieStatus: VerificationStatus.verified,
      ),
    );
    _trackBgSync(rfdb.syncUserProfile(currentUser));
    notifyListeners();
  }

  void confirmPhoneAndEmailVerification() {
    // Email verification is enforced via Email OTP from reneu.ev@gmail.com.
    // Mobile SMS OTP verification will be wired once SMS gateway details are configured.
    _trackBgSync(rfdb.syncUserProfile(currentUser));
    notifyListeners();
  }

  Future<void> logout() async {
    await rfdb.signOut();
    isAuthenticated = false;
    lastRoute = '/login';
    emailOtpSent = false;
    emailForOtp = '';
    phoneForOtp = '';
    currentUser = const UserProfile(
      id: '',
      firstName: '',
      lastName: '',
      email: '',
      phone: '',
      city: '',
    );
    await _saveSession();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await rfdb.deleteAccount(currentUser.id);
    isAuthenticated = false;
    hasCompletedOnboarding = false;
    quickLoginUser = null;
    lastRoute = '/onboarding';
    await SessionStateStore.clearAll();
    _initEmptyState();
    notifyListeners();
  }

  // --- Driver Role Actions (Section 3.2) ---

  /// SRC-009: When `activeDriverId` is explicitly set to an unknown ID, returns `null`
  /// instead of silently falling back to an unrelated first driver.
  DriverRecord? get activeDriver {
    if (activeDriverId.trim().isEmpty) return drivers.firstOrNull;
    return drivers.where((d) => d.driverId == activeDriverId).firstOrNull;
  }

  void selectActiveDriver(String driverId) {
    activeDriverId = driverId;
    notifyListeners();
  }

  bool _hasSameDriverIdentity(DriverRecord a, DriverRecord b) {
    final dlA = Validators.normalizeDrivingLicense(a.licenseNumber);
    final dlB = Validators.normalizeDrivingLicense(b.licenseNumber);
    if (dlA.isNotEmpty && dlA == dlB) return true;
    final aadA = Validators.normalizeAadhaar(a.aadhaarNumber);
    final aadB = Validators.normalizeAadhaar(b.aadhaarNumber);
    if (aadA.length == 12 && aadA == aadB) return true;
    final phA = Validators.normalizePhoneForComparison(a.phone);
    final phB = Validators.normalizePhoneForComparison(b.phone);
    if (phA.isNotEmpty && phA == phB) return true;
    return false;
  }

  void toggleDriverShift(String driverId, bool online) {
    DriverRecord? updated;
    drivers = drivers.map((d) {
      if (d.driverId == driverId) {
        // SRC-008: Block simultaneous online shifts for the same driver identity under another partner
        final hasActiveTwin = online &&
            drivers.any((other) => other.driverId != d.driverId && other.isShiftActive && _hasSameDriverIdentity(d, other));
        // Admin approval is mandatory before any driver can go online.
        final allowedOnline = online &&
            !hasActiveTwin &&
            d.approvalStatus == DriverApprovalStatus.approved &&
            !d.isExpired;
        updated = d.copyWith(isShiftActive: allowedOnline);
        return updated!;
      }
      return d;
    }).toList();
    if (updated != null) {
      _trackBgSync(rfdb.syncDriverRecord(updated!));
    }
    notifyListeners();
  }

  /// Driver Direct Sign-Up: MUST enter a valid Publisher ID + upload DL (Front & Back) + Aadhaar (Front & Back).
  /// ALWAYS enters `pending_verification` for Admin approval.
  Future<String?> submitDriverLicense({
    required String fullName,
    required String phone,
    required String homeTerminal,
    required String licenseNumber,
    String aadhaarNumber = '',
    required DateTime expiryDate,
    required String publisherId,
    required String dlFrontImage,
    required String dlBackImage,
    required String aadhaarFrontImage,
    required String aadhaarBackImage,
    String onboardingSource = 'Driver Direct Sign-Up',
  }) async {
    final pub = findPublisherById(publisherId);
    if (pub == null) {
      return 'Invalid Publisher ID "$publisherId". Create a Publisher account first or enter a registered Publisher ID (e.g., PUB-1001).';
    }
    if (dlFrontImage.trim().isEmpty ||
        dlBackImage.trim().isEmpty ||
        aadhaarFrontImage.trim().isEmpty ||
        aadhaarBackImage.trim().isEmpty) {
      return 'Please upload all 4 KYC photos: Driving Licence (Front & Back) and Aadhaar Card (Front & Back).';
    }
    final phoneErr = Validators.validateIndianMobile(phone);
    if (phoneErr != null) return phoneErr;
    final canonicalPhone = Validators.normalizeIndianMobile(phone)!;

    // Validate Driving Licence & Aadhaar formats + run pre-admin on-device OCR verification
    final dlErr = Validators.validateIndianDrivingLicense(licenseNumber);
    if (dlErr != null) return dlErr;
    if (aadhaarNumber.trim().isNotEmpty) {
      final aadErr = Validators.validateIndianAadhaar(aadhaarNumber);
      if (aadErr != null) return aadErr;
    }

    final dlOcr = await kycOcrService.verifyDrivingLicensePhotos(
      enteredLicenseNumber: licenseNumber,
      dlFrontPath: dlFrontImage,
      dlBackPath: dlBackImage,
    );
    if (!dlOcr.isValid) return dlOcr.message;

    if (aadhaarNumber.trim().isNotEmpty) {
      final aadOcr = await kycOcrService.verifyAadhaarPhotos(
        enteredAadhaarNumber: aadhaarNumber,
        aadhaarFrontPath: aadhaarFrontImage,
        aadhaarBackPath: aadhaarBackImage,
      );
      if (!aadOcr.isValid) return aadOcr.message;
    }

    final normDl = Validators.normalizeDrivingLicense(licenseNumber);
    if (normDl.isNotEmpty && drivers.any((d) => Validators.normalizeDrivingLicense(d.licenseNumber) == normDl)) {
      return const DuplicateDriverLicenseException().message;
    }
    final normAadhaar = Validators.normalizeAadhaar(aadhaarNumber);
    if (normAadhaar.length == 12 &&
        drivers.any((d) => Validators.normalizeAadhaar(d.aadhaarNumber) == normAadhaar)) {
      return 'A driver with this Aadhaar number is already registered.';
    }
    if (drivers.any((d) => Validators.normalizePhoneForComparison(d.phone) == canonicalPhone)) {
      return 'A driver with this mobile number is already registered.';
    }
    final id = _nextId('drv');
    final dlFrontUrl = await rfdb.uploadComplianceAsset('licenses', id, 'dl_front.jpg', localFilePath: dlFrontImage);
    final dlBackUrl = await rfdb.uploadComplianceAsset('licenses', id, 'dl_back.jpg', localFilePath: dlBackImage);
    final aadhaarFrontUrl = await rfdb.uploadComplianceAsset('licenses', id, 'aadhaar_front.jpg', localFilePath: aadhaarFrontImage);
    final aadhaarBackUrl = await rfdb.uploadComplianceAsset('licenses', id, 'aadhaar_back.jpg', localFilePath: aadhaarBackImage);
    final record = DriverRecord(
      driverId: id,
      fullName: fullName.trim().isEmpty ? (currentUser.fullName.isEmpty ? 'Driver' : currentUser.fullName) : fullName.trim(),
      phone: canonicalPhone,
      homeTerminal: homeTerminal.trim().isEmpty ? pub.city : homeTerminal.trim(),
      licenseNumber: licenseNumber.trim().toUpperCase(),
      aadhaarNumber: aadhaarNumber.trim(),
      licenseExpiryDate: expiryDate,
      licenseDocumentUrl: dlFrontUrl,
      dlFrontImage: dlFrontUrl,
      dlBackImage: dlBackUrl,
      aadhaarFrontImage: aadhaarFrontUrl,
      aadhaarBackImage: aadhaarBackUrl,
      assignedPublisherId: pub.publisherId,
      onboardingSource: onboardingSource,
      approvalStatus: DriverApprovalStatus.pendingVerification, // Mandatory Admin approval!
      isShiftActive: false,
      rating: 0.0,
      completedTrips: 0,
      totalEarningsInr: 0.0,
    );
    drivers = [record, ...drivers];
    activeDriverId = id;
    _registerManagedAccount(ManagedAccount(
      accountId: id,
      name: record.fullName,
      email: '${id}@rideflow.in',
      role: UserRole.driver,
    ));
    _trackBgSync(rfdb.syncDriverRecord(record));
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Driver KYC Pending Admin Approval',
        body: '${record.fullName} (DL + Aadhaar Front/Back • ${pub.publisherId}) queued for Admin approval.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
    return null;
  }

  /// Publisher-Only Add Driver: Automatically links to active Publisher ID, requires DL (Front/Back) + Aadhaar (Front/Back),
  /// and ALWAYS requires Admin approval.
  Future<String?> addDriverByPublisher({
    required String fullName,
    required String phone,
    required String homeTerminal,
    required String licenseNumber,
    required String aadhaarNumber,
    required DateTime expiryDate,
    required String dlFrontImage,
    required String dlBackImage,
    required String aadhaarFrontImage,
    required String aadhaarBackImage,
  }) async {
    if (activePublisher == null) {
      return 'Please create a Publisher Fleet Account first to generate your Publisher ID.';
    }
    return submitDriverLicense(
      fullName: fullName,
      phone: phone,
      homeTerminal: homeTerminal,
      licenseNumber: licenseNumber,
      aadhaarNumber: aadhaarNumber,
      expiryDate: expiryDate,
      publisherId: activePublisherId,
      dlFrontImage: dlFrontImage,
      dlBackImage: dlBackImage,
      aadhaarFrontImage: aadhaarFrontImage,
      aadhaarBackImage: aadhaarBackImage,
      onboardingSource: 'Added by Publisher ($activePublisherId)',
    );
  }

  /// Driver Flow: Verification Failed -> Fix deficiencies, re-upload DL & Aadhaar Front/Back -> Verification Hold
  /// SRC-045: Strictly validates DL format, Aadhaar format (mandatory per DEC-OWNER-08), non-past expiry date,
  /// and duplicate DL/Aadhaar before uploading or mutating state.
  Future<void> resubmitDriverLicense({
    required String driverId,
    required String licenseNumber,
    required DateTime expiryDate,
    String? aadhaarNumber,
    String? dlFrontImage,
    String? dlBackImage,
    String? aadhaarFrontImage,
    String? aadhaarBackImage,
  }) async {
    final existing = drivers.where((d) => d.driverId == driverId).firstOrNull;
    if (existing == null) {
      throw StateError('Driver "$driverId" not found.');
    }

    final effectiveDl = licenseNumber.trim().isEmpty ? existing.licenseNumber : licenseNumber.trim();
    final dlErr = Validators.validateIndianDrivingLicense(effectiveDl);
    if (dlErr != null) {
      throw InputValidationException(dlErr);
    }

    final effectiveAadhaar = (aadhaarNumber ?? '').trim().isEmpty ? existing.aadhaarNumber : aadhaarNumber!.trim();
    final aadErr = Validators.validateIndianAadhaar(effectiveAadhaar);
    if (aadErr != null) {
      throw InputValidationException(aadErr);
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expDateOnly = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    if (expDateOnly.isBefore(today)) {
      throw const InputValidationException('Driving Licence expiry date cannot be in the past.');
    }

    final normDl = Validators.normalizeDrivingLicense(effectiveDl);
    if (normDl.isNotEmpty &&
        drivers.any((d) => d.driverId != driverId && Validators.normalizeDrivingLicense(d.licenseNumber) == normDl)) {
      throw const DuplicateDriverLicenseException();
    }
    final normAadhaar = Validators.normalizeAadhaar(effectiveAadhaar);
    if (normAadhaar.length == 12 &&
        drivers.any((d) => d.driverId != driverId && Validators.normalizeAadhaar(d.aadhaarNumber) == normAadhaar)) {
      throw const InputValidationException('A driver with this Aadhaar number is already registered.');
    }

    final dlF = dlFrontImage != null && dlFrontImage.isNotEmpty
        ? await rfdb.uploadComplianceAsset('licenses', driverId, 'dl_front_resubmitted.jpg', localFilePath: dlFrontImage)
        : null;
    final dlB = dlBackImage != null && dlBackImage.isNotEmpty
        ? await rfdb.uploadComplianceAsset('licenses', driverId, 'dl_back_resubmitted.jpg', localFilePath: dlBackImage)
        : null;
    final aadF = aadhaarFrontImage != null && aadhaarFrontImage.isNotEmpty
        ? await rfdb.uploadComplianceAsset('licenses', driverId, 'aadhaar_front_resubmitted.jpg', localFilePath: aadhaarFrontImage)
        : null;
    final aadB = aadhaarBackImage != null && aadhaarBackImage.isNotEmpty
        ? await rfdb.uploadComplianceAsset('licenses', driverId, 'aadhaar_back_resubmitted.jpg', localFilePath: aadhaarBackImage)
        : null;
    drivers = drivers.map((d) {
      if (d.driverId == driverId) {
        final updated = d.copyWith(
          licenseNumber: effectiveDl.toUpperCase(),
          aadhaarNumber: effectiveAadhaar,
          licenseExpiryDate: expiryDate,
          licenseDocumentUrl: dlF ?? d.licenseDocumentUrl,
          dlFrontImage: dlF ?? d.dlFrontImage,
          dlBackImage: dlB ?? d.dlBackImage,
          aadhaarFrontImage: aadF ?? d.aadhaarFrontImage,
          aadhaarBackImage: aadB ?? d.aadhaarBackImage,
          approvalStatus: DriverApprovalStatus.pendingVerification,
          clearRejection: true,
          isShiftActive: false,
        );
        _trackBgSync(rfdb.syncDriverRecord(updated));
        return updated;
      }
      return d;
    }).toList();
    notifyListeners();
  }

  /// SRC-021: Keeps embedded `booking.ride` and `activeBooking.ride` strictly synchronized
  /// whenever a ride's driver, status, or schedule changes.
  void _syncRideIntoBookings(Ride updatedRide) {
    bookings = bookings
        .map((b) => b.rideId == updatedRide.id ? b.copyWith(ride: updatedRide) : b)
        .toList();
    if (activeBooking?.rideId == updatedRide.id) {
      activeBooking = activeBooking?.copyWith(ride: updatedRide);
    }
  }

  /// SRC-007: Live eligibility recheck against current `drivers` list (not stale embedded data).
  bool _isDriverCurrentlyEligible(String driverId, {String? publisherId}) {
    if (driverId.trim().isEmpty) return false;
    final drv = drivers.where((d) => d.driverId == driverId).firstOrNull;
    if (drv == null) return false;
    if (drv.approvalStatus != DriverApprovalStatus.approved || drv.isExpired) return false;
    if (publisherId != null && publisherId.isNotEmpty && drv.assignedPublisherId != publisherId) {
      return false;
    }
    return true;
  }

  /// SRC-007: Live eligibility recheck against current `vehicles` list (not stale embedded data).
  bool _isVehicleCurrentlyEligible(String vehicleId) {
    if (vehicleId.trim().isEmpty) return false;
    final veh = vehicles.where((v) => v.id == vehicleId).firstOrNull;
    if (veh == null) return false;
    return veh.approvalStatus == VehicleApprovalStatus.approved;
  }

  /// SRC-006: Checks if a vehicle or driver already has an active overlapping operational ride,
  /// using full `[start, end)` DateTime intervals so midnight-crossing rides (e.g., 23:30 + 1h49m vs 00:30 next day)
  /// are reliably detected. Cancelled and completed rides never block new schedules.
  String? _findScheduleConflict({
    required String departureDate,
    required String departureTime,
    required String vehicleId,
    required String driverId,
    String? excludeRideId,
    int conflictWindowMinutes = 180,
    String? durationText,
  }) {
    final targetStart = FareCalculator.combineRideDateTime(departureDate, departureTime);
    final targetDur = max(
      FareCalculator.parseDurationMinutes(durationText ?? '', fallbackMinutes: conflictWindowMinutes),
      conflictWindowMinutes,
    );
    final targetMins = FareCalculator.parseTimeMinutes(departureTime);

    for (final existing in rides) {
      if (excludeRideId != null && existing.id == excludeRideId) continue;
      if (existing.status == RideStatus.cancelled || existing.status == RideStatus.completed) continue;

      final sameVehicle = vehicleId.isNotEmpty && existing.vehicle.id == vehicleId;
      final sameDriver = driverId.isNotEmpty && existing.assignedDriverId == driverId;
      if (!sameVehicle && !sameDriver) continue;

      final existingStart = FareCalculator.combineRideDateTime(existing.departureDate, existing.departureTime);
      bool overlaps = false;
      if (targetStart != null && existingStart != null) {
        final existingDur = max(
          FareCalculator.parseDurationMinutes(existing.durationText, fallbackMinutes: conflictWindowMinutes),
          conflictWindowMinutes,
        );
        final targetEnd = targetStart.add(Duration(minutes: targetDur));
        final existingEnd = existingStart.add(Duration(minutes: existingDur));
        overlaps = targetStart.isBefore(existingEnd) && existingStart.isBefore(targetEnd);
      } else if (FareCalculator.datesMatch(existing.departureDate, departureDate)) {
        final existingMins = FareCalculator.parseTimeMinutes(existing.departureTime);
        overlaps = (targetMins != null && existingMins != null)
            ? (targetMins - existingMins).abs() < conflictWindowMinutes
            : existing.departureTime.trim().toLowerCase() == departureTime.trim().toLowerCase();
      }

      if (overlaps) {
        if (sameDriver && sameVehicle) {
          return 'Scheduling conflict: driver and vehicle already have an active ride (${existing.id}) on ${existing.departureDate} at ${existing.departureTime}.';
        }
        if (sameDriver) {
          return 'Scheduling conflict: driver already has an active ride (${existing.id}) on ${existing.departureDate} at ${existing.departureTime}.';
        }
        return 'Scheduling conflict: vehicle ${existing.vehicle.licensePlate} already has an active ride (${existing.id}) on ${existing.departureDate} at ${existing.departureTime}.';
      }
    }
    return null;
  }

  bool acceptRideAssignment(String rideId) {
    final target = findRideById(rideId);
    if (target == null) return false;
    // SRC-010: Terminal or already-ongoing rides cannot be re-accepted/restarted
    if (target.status == RideStatus.cancelled ||
        target.status == RideStatus.completed ||
        target.status == RideStatus.ongoing) {
      return false;
    }
    // SRC-007: Recheck live vehicle & driver eligibility
    if (!_isVehicleCurrentlyEligible(target.vehicle.id)) return false;
    if (target.assignedDriverId.isNotEmpty &&
        !_isDriverCurrentlyEligible(target.assignedDriverId, publisherId: target.publisherId)) {
      return false;
    }
    // SRC-006: Prevent overlapping operational commitment
    final conflict = _findScheduleConflict(
      departureDate: target.departureDate,
      departureTime: target.departureTime,
      vehicleId: target.vehicle.id,
      driverId: target.assignedDriverId,
      excludeRideId: target.id,
    );
    if (conflict != null) return false;

    Ride? updatedRide;
    rides = rides.map((r) {
      if (r.id == rideId) {
        updatedRide = r.copyWith(status: RideStatus.published, clearRejection: true, driverPhase: DriverTripPhase.assigned);
        _trackBgSync(rfdb.syncPublishedRide(updatedRide!));
        return updatedRide!;
      }
      return r;
    }).toList();
    if (updatedRide != null) {
      _syncRideIntoBookings(updatedRide!);
    }
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Driver Accepted Assignment',
        body: 'Ride $rideId is now PUBLISHED and open for passenger bookings.',
        timestamp: 'Just now',
        category: NotificationCategory.rideUpdate,
      ),
      ...notifications,
    ];
    notifyListeners();
    return true;
  }

  /// SRC-010: Ongoing, completed, and cancelled rides cannot reject a driver assignment.
  bool rejectRideAssignment(String rideId, String reason) {
    final target = findRideById(rideId);
    if (target == null ||
        target.status == RideStatus.ongoing ||
        target.status == RideStatus.cancelled ||
        target.status == RideStatus.completed) {
      return false;
    }
    Ride? updatedRide;
    rides = rides.map((r) {
      if (r.id == rideId) {
        final pubPhone = findPublisherById(r.publisherId)?.phone ?? '';
        final pubCity = findPublisherById(r.publisherId)?.city ?? r.origin.city;
        updatedRide = r.copyWith(
          assignedDriverId: '',
          driver: UserProfile(
            id: '',
            firstName: 'Driver',
            lastName: 'To Be Assigned',
            email: '',
            phone: pubPhone,
            city: pubCity,
            role: UserRole.driver,
          ),
          status: RideStatus.published,
          driverRejectionReason: reason,
        );
        _trackBgSync(rfdb.syncPublishedRide(updatedRide!));
        return updatedRide!;
      }
      return r;
    }).toList();
    if (updatedRide != null) {
      _syncRideIntoBookings(updatedRide!);
    }
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Driver Rejected Assignment',
        body: 'Ride $rideId rejected ($reason). Ride stays open for bookings while Publisher assigns a backup driver.',
        timestamp: 'Just now',
        category: NotificationCategory.rideUpdate,
      ),
      ...notifications,
    ];
    notifyListeners();
    return true;
  }

  /// SRC-007, SRC-010, SRC-030: Enforces strict step-by-step driver phase progression
  /// (`assigned -> arrivedAtPickup -> tripStarted -> tripCompleted`) with live driver & vehicle eligibility checks.
  /// Unassigned rides or non-ongoing rides can NEVER be completed.
  bool advanceDriverTripPhase(String rideId, DriverTripPhase phase) {
    final target = findRideById(rideId);
    if (target == null) return false;
    // SRC-010: Terminal rides can never transition
    if (target.status == RideStatus.cancelled || target.status == RideStatus.completed) {
      return false;
    }
    // Enforce strict next-step progression (no skipping directly from assigned -> tripCompleted!)
    final expectedNext = switch (target.driverPhase) {
      DriverTripPhase.assigned => DriverTripPhase.arrivedAtPickup,
      DriverTripPhase.arrivedAtPickup => DriverTripPhase.tripStarted,
      DriverTripPhase.tripStarted => DriverTripPhase.tripCompleted,
      DriverTripPhase.tripCompleted => null,
    };
    if (expectedNext == null || phase != expectedNext) {
      return false;
    }
    if (phase == DriverTripPhase.tripCompleted && target.status != RideStatus.ongoing) {
      return false;
    }

    // SRC-007 & SRC-030: Every operational phase requires an assigned, currently-eligible driver AND approved vehicle
    if (target.assignedDriverId.trim().isEmpty) return false;
    if (!_isVehicleCurrentlyEligible(target.vehicle.id)) return false;
    if (!_isDriverCurrentlyEligible(target.assignedDriverId, publisherId: target.publisherId)) {
      return false;
    }

    // SRC-006: Prevent starting a second simultaneous ongoing trip for the same driver or vehicle!
    if (phase == DriverTripPhase.tripStarted) {
      final hasOngoingConflict = rides.any((other) {
        if (other.id == target.id || other.status != RideStatus.ongoing) return false;
        final sameVeh = target.vehicle.id.isNotEmpty && other.vehicle.id == target.vehicle.id;
        final sameDrv = target.assignedDriverId.isNotEmpty && other.assignedDriverId == target.assignedDriverId;
        return sameVeh || sameDrv;
      });
      if (hasOngoingConflict) return false;
    }

    Ride? updatedRide;
    rides = rides.map((r) {
      if (r.id == rideId) {
        final newStatus = switch (phase) {
          DriverTripPhase.tripStarted => RideStatus.ongoing,
          DriverTripPhase.tripCompleted => RideStatus.completed,
          _ => r.status,
        };
        updatedRide = r.copyWith(driverPhase: phase, status: newStatus);
        _trackBgSync(rfdb.syncPublishedRide(updatedRide!));
        return updatedRide!;
      }
      return r;
    }).toList();

    if (updatedRide != null) {
      _syncRideIntoBookings(updatedRide!);
    }

    if (phase == DriverTripPhase.tripCompleted) {
      bookings = bookings.map((b) => b.rideId == rideId && b.status == BookingStatus.checkedIn ? b.copyWith(status: BookingStatus.completed) : b).toList();
      if (activeBooking?.rideId == rideId && activeBooking?.status == BookingStatus.checkedIn) {
        activeBooking = activeBooking?.copyWith(status: BookingStatus.completed);
      }
      final ride = updatedRide ?? findRideById(rideId);
      if (ride != null) {
        final gross = ride.pricePerSeat * (ride.totalSeats - ride.availableSeats).clamp(1, 7);
        final comm = gross * (platformConfig.platformCommissionPercent / 100.0);
        final net = gross - comm;
        driverEarnings = driverEarnings.copyWith(
          totalEarnings: driverEarnings.totalEarnings + net,
          commissionDeducted: driverEarnings.commissionDeducted + comm,
        );
        drivers = drivers.map((d) {
          if (d.driverId == ride.assignedDriverId) {
            final updatedDrv = d.copyWith(
              completedTrips: d.completedTrips + 1,
              totalEarningsInr: d.totalEarningsInr + net,
            );
            _trackBgSync(rfdb.syncDriverRecord(updatedDrv));
            return updatedDrv;
          }
          return d;
        }).toList();
      }
    }
    notifyListeners();
    return true;
  }

  bool verifyPassengerBoardingOtp(String bookingId, String enteredOtp) {
    final bk = bookings.where((b) => b.id == bookingId).firstOrNull;
    if (bk == null || bk.boardingOtp != enteredOtp.trim()) return false;
    bookings = bookings.map((b) {
      if (b.id == bookingId) {
        final checked = b.copyWith(status: BookingStatus.checkedIn);
        _trackBgSync(rfdb.syncBooking(checked));
        return checked;
      }
      return b;
    }).toList();
    notifyListeners();
    return true;
  }

  void reportDriverBreakdown(String rideId, String details) {
    final ride = findRideById(rideId);
    final drv = activeDriver;
    final report = SafetyReport(
      id: _nextId('brk'),
      rideId: rideId,
      reportedByUserId: drv?.driverId ?? currentUser.id,
      targetRole: UserRole.publisher,
      incidentKind: IncidentKind.breakdown,
      issueType: ReportIssueType.mechanicalBreakdown,
      rideReference: ride != null ? '${ride.origin.city} → ${ride.destination.city} ($rideId)' : 'Ride ($rideId)',
      description: details.trim().isEmpty ? 'Mechanical breakdown reported on highway. Backup vehicle requested.' : details.trim(),
      status: IncidentStatus.open,
      latitude: drv?.currentLat ?? userCurrentLocation?.latitude ?? 20.5937,
      longitude: drv?.currentLng ?? userCurrentLocation?.longitude ?? 78.9629,
      createdAt: 'Just now',
    );
    safetyReports = [report, ...safetyReports];
    _trackBgSync(rfdb.syncSafetyReport(report));
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Breakdown Alert Broadcasted',
        body: 'Publisher & Admin notified for $rideId.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  // --- Publisher Actions & Strict Publisher-ID Isolation (Section 3.3) ---

  PublisherAccount? get activePublisher =>
      publishers.where((p) => p.publisherId == activePublisherId).firstOrNull ?? publishers.firstOrNull;

  PublisherAccount createPublisherAccount({
    required String companyName,
    required String ownerName,
    required String city,
    required String phone,
  }) {
    final newPubId = 'PUB-${1001 + publishers.length}';
    final acc = PublisherAccount(
      publisherId: newPubId,
      companyName: companyName.trim().isEmpty ? 'Fleet $newPubId' : companyName.trim(),
      ownerName: ownerName.trim().isEmpty ? (currentUser.fullName.isEmpty ? 'Owner' : currentUser.fullName) : ownerName.trim(),
      city: city.trim().isEmpty ? 'India' : city.trim(),
      phone: phone.trim().isEmpty ? currentUser.phone : phone.trim(),
    );
    publishers = [acc, ...publishers];
    activePublisherId = newPubId;
    _registerManagedAccount(ManagedAccount(
      accountId: newPubId,
      name: acc.companyName,
      email: currentUser.email.isNotEmpty ? currentUser.email : '${newPubId.toLowerCase()}@rideflow.in',
      role: UserRole.publisher,
    ));
    _trackBgSync(rfdb.syncPublisherAccount(acc));
    notifyListeners();
    return acc;
  }

  PublisherAccount? findPublisherById(String rawId) {
    final normalized = rawId.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    return publishers.where((p) => p.publisherId.toUpperCase() == normalized).firstOrNull;
  }

  void selectActivePublisher(String publisherId) {
    final found = findPublisherById(publisherId);
    if (found == null) return;
    activePublisherId = found.publisherId;
    final pubVehs = approvedVehicles;
    final pubDrvs = availableApprovedDrivers;
    publishDraft = publishDraft.copyWith(
      selectedVehicleId: pubVehs.isNotEmpty ? pubVehs.first.id : publishDraft.selectedVehicleId,
      selectedDriverId: pubDrvs.isNotEmpty ? pubDrvs.first.driverId : '',
    );
    notifyListeners();
  }

  /// Strictly returns ONLY drivers registered under the active Publisher's unique Publisher ID.
  /// Other publishers cannot see or assign drivers belonging to a different Publisher ID.
  List<DriverRecord> get driversForActivePublisher =>
      drivers.where((d) => d.assignedPublisherId == activePublisherId).toList();

  List<DriverRecord> get approvedDriversForActivePublisher => driversForActivePublisher
      .where((d) => d.approvalStatus == DriverApprovalStatus.approved && !d.isExpired)
      .toList();

  List<DriverRecord> get availableApprovedDrivers => driversForActivePublisher
      .where((d) => d.approvalStatus == DriverApprovalStatus.approved && d.isShiftActive && !d.isExpired)
      .toList();

  List<Vehicle> get vehiclesForActivePublisher =>
      vehicles.where((v) => v.ownerId == activePublisherId).toList();

  List<Vehicle> get approvedVehicles =>
      vehiclesForActivePublisher.where((v) => v.approvalStatus == VehicleApprovalStatus.approved).toList();

  List<Ride> get ridesForActivePublisher =>
      rides.where((r) => r.publisherId == activePublisherId).toList();

  bool reassignDriverToRide(String rideId, String newDriverId) {
    final targetRide = rides.where((r) => r.id == rideId).firstOrNull;
    final drv = drivers.where((d) => d.driverId == newDriverId).firstOrNull;
    // SRC-007 & SRC-010: Strict live eligibility (approved, NOT expired, belongs to ride's Publisher, non-terminal ride)
    if (targetRide == null ||
        drv == null ||
        targetRide.status == RideStatus.cancelled ||
        targetRide.status == RideStatus.completed ||
        drv.assignedPublisherId != targetRide.publisherId ||
        drv.approvalStatus != DriverApprovalStatus.approved ||
        drv.isExpired ||
        !_isVehicleCurrentlyEligible(targetRide.vehicle.id)) {
      return false;
    }
    // SRC-006: Prevent scheduling conflict for the reassigned driver
    final conflict = _findScheduleConflict(
      departureDate: targetRide.departureDate,
      departureTime: targetRide.departureTime,
      vehicleId: '',
      driverId: drv.driverId,
      excludeRideId: targetRide.id,
    );
    if (conflict != null) {
      return false;
    }
    Ride? updatedRide;
    rides = rides.map((r) {
      if (r.id == rideId) {
        updatedRide = r.copyWith(
          assignedDriverId: drv.driverId,
          driver: r.driver.copyWith(
            id: drv.driverId,
            firstName: drv.fullName.split(' ').first,
            lastName: drv.fullName.split(' ').skip(1).join(' '),
            phone: drv.phone,
            verification: const VerificationState(
              phoneVerified: true,
              emailVerified: true,
              governmentIdStatus: VerificationStatus.verified,
              driverLicenseStatus: VerificationStatus.verified,
              selfieStatus: VerificationStatus.verified,
            ),
          ),
          status: (r.status == RideStatus.draft || r.status == RideStatus.awaitingDriver)
              ? RideStatus.published
              : r.status,
          clearRejection: true,
        );
        _trackBgSync(rfdb.syncPublishedRide(updatedRide!));
        return updatedRide!;
      }
      return r;
    }).toList();
    if (updatedRide != null) {
      _syncRideIntoBookings(updatedRide!);
    }
    notifyListeners();
    return true;
  }

  void addVehicleWithCompliance({
    required String make,
    required String model,
    required String color,
    required String plate,
    required String rcNumber,
    required String insuranceExpiry,
    required String pucExpiry,
    CarType carType = CarType.sedan,
    int totalPassengerSeats = 4,
    int year = 2025,
  }) {
    final resolvedPlate = plate.trim().isEmpty ? 'MH 02 XY 1024' : plate.trim().toUpperCase();
    final normPlate = Validators.normalizeVehiclePlate(resolvedPlate);
    if (vehicles.any((v) => Validators.normalizeVehiclePlate(v.licensePlate) == normPlate)) {
      throw const DuplicateVehiclePlateException();
    }
    final added = Vehicle(
      id: _nextId('veh'),
      ownerId: activePublisherId,
      make: make.trim().isEmpty ? 'Maruti Suzuki' : make.trim(),
      model: model.trim().isEmpty ? 'Ertiga' : model.trim(),
      year: year,
      color: color.trim().isEmpty ? 'Pearl White' : color.trim(),
      licensePlate: resolvedPlate,
      carType: carType,
      totalPassengerSeats: totalPassengerSeats,
      approvalStatus: VehicleApprovalStatus.pendingApproval, // Mandatory Admin review!
      rcNumber: rcNumber.trim().isEmpty ? 'RC-MH02-2025-1024' : rcNumber.trim(),
      insuranceExpiry: insuranceExpiry.trim().isEmpty ? '2027-12-31' : insuranceExpiry.trim(),
      pucExpiry: pucExpiry.trim().isEmpty ? '2027-06-30' : pucExpiry.trim(),
    );
    vehicles = [added, ...vehicles];
    _trackBgSync(rfdb.syncVehicle(added));
    notifyListeners();
  }

  /// REQ-OWNER-05: Allows Publishers to edit existing vehicle details (pending, approved, or rejected).
  /// Material compliance/identity changes (make, model, plate, capacity, RC, insurance, PUC) trigger Admin re-approval;
  /// cosmetic edits (colour, amenities) preserve approval status. Protects active booked seat commitments.
  Vehicle editVehicleDetails({
    required String vehicleId,
    String? make,
    String? model,
    int? year,
    String? color,
    String? licensePlate,
    CarType? carType,
    int? totalPassengerSeats,
    String? rcNumber,
    String? insuranceExpiry,
    String? pucExpiry,
    List<String>? amenities,
  }) {
    final existing = vehicles.where((v) => v.id == vehicleId).firstOrNull;
    if (existing == null) {
      throw StateError('Vehicle "$vehicleId" not found.');
    }

    final resolvedPlate = (licensePlate ?? existing.licensePlate).trim().toUpperCase();
    if (resolvedPlate.isEmpty) {
      throw const InputValidationException('Vehicle license plate cannot be empty.');
    }
    final normPlate = Validators.normalizeVehiclePlate(resolvedPlate);
    if (vehicles.any((v) => v.id != vehicleId && Validators.normalizeVehiclePlate(v.licensePlate) == normPlate)) {
      throw const DuplicateVehiclePlateException();
    }

    final resolvedSeats = totalPassengerSeats ?? existing.totalPassengerSeats;
    if (resolvedSeats < 1 || resolvedSeats > 7) {
      throw const InputValidationException('Vehicle passenger capacity must be between 1 and 7 seats.');
    }

    // Ensure capacity reduction does not violate active ride bookings on this vehicle
    for (final r in rides) {
      if (r.vehicle.id != vehicleId) continue;
      if (r.status == RideStatus.cancelled || r.status == RideStatus.completed) continue;
      final bookedCount = r.seats.where((s) => s.status == SeatStatus.booked).length;
      if (resolvedSeats < bookedCount) {
        throw InputValidationException(
          'Cannot reduce seats to $resolvedSeats: active ride ${r.id} already has $bookedCount booked seat(s).',
        );
      }
    }

    final newMake = (make ?? existing.make).trim();
    final newModel = (model ?? existing.model).trim();
    final newColor = (color ?? existing.color).trim();
    final newRc = (rcNumber ?? existing.rcNumber).trim();
    final newIns = (insuranceExpiry ?? existing.insuranceExpiry).trim();
    final newPuc = (pucExpiry ?? existing.pucExpiry).trim();

    final materialChanged = newMake != existing.make ||
        newModel != existing.model ||
        resolvedPlate != existing.licensePlate ||
        resolvedSeats != existing.totalPassengerSeats ||
        newRc != existing.rcNumber ||
        newIns != existing.insuranceExpiry ||
        newPuc != existing.pucExpiry;

    final nextStatus = (existing.approvalStatus == VehicleApprovalStatus.rejected || materialChanged)
        ? VehicleApprovalStatus.pendingApproval
        : existing.approvalStatus;

    final updated = existing.copyWith(
      make: newMake.isEmpty ? existing.make : newMake,
      model: newModel.isEmpty ? existing.model : newModel,
      year: year ?? existing.year,
      color: newColor.isEmpty ? existing.color : newColor,
      licensePlate: resolvedPlate,
      carType: carType ?? existing.carType,
      totalPassengerSeats: resolvedSeats,
      rcNumber: newRc.isEmpty ? existing.rcNumber : newRc,
      insuranceExpiry: newIns.isEmpty ? existing.insuranceExpiry : newIns,
      pucExpiry: newPuc.isEmpty ? existing.pucExpiry : newPuc,
      amenities: amenities ?? existing.amenities,
      approvalStatus: nextStatus,
      clearRejection: nextStatus == VehicleApprovalStatus.pendingApproval,
    );

    vehicles = vehicles.map((v) => v.id == vehicleId ? updated : v).toList();
    // Keep non-terminal rides referencing this vehicle synchronized
    rides = rides.map((r) {
      if (r.vehicle.id == vehicleId && r.status != RideStatus.cancelled && r.status != RideStatus.completed) {
        final syncedRide = r.copyWith(vehicle: updated);
        _syncRideIntoBookings(syncedRide);
        return syncedRide;
      }
      return r;
    }).toList();

    _trackBgSync(rfdb.syncVehicle(updated));
    notifyListeners();
    return updated;
  }

  /// REQ-OWNER-06: Saves custom enabled/disabled passenger seats for a vehicle's RHD cabin layout.
  Vehicle updateVehicleSeatLayout(String vehicleId, List<String> disabledSeatIds) {
    final existing = vehicles.where((v) => v.id == vehicleId).firstOrNull;
    if (existing == null) {
      throw StateError('Vehicle "$vehicleId" not found.');
    }
    final allSeatIds = defaultSeatLayout(totalPassengerSeats: existing.totalPassengerSeats)
        .where((s) => s.status != SeatStatus.driver)
        .map((s) => s.seatId.toUpperCase())
        .toSet();
    final cleanedDisabled = disabledSeatIds
        .map((s) => s.trim().toUpperCase())
        .where((s) => allSeatIds.contains(s))
        .toSet()
        .toList();
    if (allSeatIds.length - cleanedDisabled.length < 1) {
      throw const InputValidationException('At least 1 passenger seat must remain enabled on the vehicle.');
    }
    final updated = existing.copyWith(disabledSeatIds: cleanedDisabled);
    vehicles = vehicles.map((v) => v.id == vehicleId ? updated : v).toList();
    _trackBgSync(rfdb.syncVehicle(updated));
    notifyListeners();
    return updated;
  }

  /// Publisher Flow: Rejection Notice -> Fix issues, re-submit RC/Insurance/PUC -> pending_approval
  void resubmitVehicleCompliance({
    required String vehicleId,
    required String rcNumber,
    required String insuranceExpiry,
    required String pucExpiry,
  }) {
    vehicles = vehicles.map((v) {
      if (v.id == vehicleId) {
        final updated = v.copyWith(
          rcNumber: rcNumber.trim().isEmpty ? v.rcNumber : rcNumber.trim(),
          insuranceExpiry: insuranceExpiry.trim().isEmpty ? v.insuranceExpiry : insuranceExpiry.trim(),
          pucExpiry: pucExpiry.trim().isEmpty ? v.pucExpiry : pucExpiry.trim(),
          approvalStatus: VehicleApprovalStatus.pendingApproval,
          clearRejection: true,
        );
        _trackBgSync(rfdb.syncVehicle(updated));
        return updated;
      }
      return v;
    }).toList();
    notifyListeners();
  }

  /// SRC-027: Preserves existing valid default vehicle when an unknown vehicleId is passed.
  bool setDefaultVehicle(String vehicleId) {
    if (!vehicles.any((v) => v.id == vehicleId)) {
      return false;
    }
    vehicles = vehicles.map((v) => v.copyWith(isDefault: v.id == vehicleId)).toList();
    notifyListeners();
    return true;
  }

  void updatePublishDraft(PublishRideDraft Function(PublishRideDraft) update) {
    publishDraft = update(publishDraft);
    notifyListeners();
  }

  Future<Ride> publishRide() async {
    _requireAuthenticated('publish a ride');
    if (activeRole == UserRole.passenger) {
      throw StateError('Passengers cannot publish rides. Switch to the Publisher role to publish a ride.');
    }
    final pub = activePublisher;
    if (pub == null) {
      throw StateError('Create a Publisher Fleet Account first before publishing a ride.');
    }

    // SRC-044: Validate origin & destination endpoints (non-empty names/cities, valid coordinates, distinct route)
    final origin = publishDraft.origin;
    final dest = publishDraft.destination;
    if (origin.name.trim().isEmpty || origin.city.trim().isEmpty) {
      throw const InputValidationException('Please select a valid pickup location.');
    }
    if (dest.name.trim().isEmpty || dest.city.trim().isEmpty) {
      throw const InputValidationException('Please select a valid drop-off destination.');
    }
    if (!LocationService.isValidCoordinate(origin.latitude, origin.longitude) ||
        !LocationService.isValidCoordinate(dest.latitude, dest.longitude)) {
      throw const InputValidationException('Pickup or destination coordinates are out of valid geographic range.');
    }
    final sameEndpointName = origin.name.trim().toLowerCase() == dest.name.trim().toLowerCase() &&
        origin.city.trim().toLowerCase() == dest.city.trim().toLowerCase();
    final sameCoords = (origin.latitude - dest.latitude).abs() < 0.0001 &&
        (origin.longitude - dest.longitude).abs() < 0.0001;
    if ((sameEndpointName || sameCoords) && publishDraft.intermediateStop.trim().isEmpty) {
      throw const InputValidationException(
        'Pickup and drop-off locations cannot be identical unless an intermediate waypoint is specified.',
      );
    }

    // SRC-009: If a specific vehicle ID was requested, NEVER fall back silently to another vehicle
    final requestedVehicleId = publishDraft.selectedVehicleId.trim();
    final Vehicle? vehicle = requestedVehicleId.isNotEmpty
        ? approvedVehicles.where((v) => v.id == requestedVehicleId).firstOrNull
        : approvedVehicles.firstOrNull;
    if (vehicle == null) {
      throw StateError(
        requestedVehicleId.isNotEmpty
            ? 'Selected vehicle "$requestedVehicleId" is not an Admin-approved vehicle under Publisher ID $activePublisherId.'
            : 'No Admin-approved vehicle registered under Publisher ID $activePublisherId.',
      );
    }

    // SRC-020: Strictly validate departure date, time, non-past departure, and organiser max advance horizon (default 3 calendar months)
    final scheduleErr = FareCalculator.validateDepartureSchedule(
      dateRaw: publishDraft.date,
      timeRaw: publishDraft.departureTime,
      maxAdvanceMonths: platformConfig.maxAdvanceBookingMonths,
    );
    if (scheduleErr != null) {
      throw InputValidationException(scheduleErr);
    }

    // SRC-014: Strictly reject <= 0 or > vehicle passenger capacity (no silent clamping!)
    if (publishDraft.seatsAvailable < 1) {
      throw const InputValidationException('Seats available must be at least 1.');
    }
    if (publishDraft.seatsAvailable > vehicle.totalPassengerSeats) {
      throw InputValidationException(
        'Cannot offer ${publishDraft.seatsAvailable} seats on ${vehicle.displayName} (max passenger capacity: ${vehicle.totalPassengerSeats}).',
      );
    }

    if (!publishDraft.pricePerSeat.isFinite || publishDraft.pricePerSeat <= 0) {
      throw const InputValidationException('Please enter a valid positive fare per seat in ₹.');
    }

    // SRC-001: Driver selection is OPTIONAL at publish time.
    // A Publisher can publish immediately with an approved vehicle and assign/reassign a driver later.
    DriverRecord? drvRec;
    final requestedDriverId = publishDraft.selectedDriverId.trim();
    if (requestedDriverId.isNotEmpty) {
      drvRec = approvedDriversForActivePublisher
          .where((d) => d.driverId == requestedDriverId)
          .firstOrNull;
      if (drvRec == null) {
        throw StateError('Selected driver "$requestedDriverId" is not an approved driver under Publisher ID $activePublisherId.');
      }
    }

    final routeEst = locationService.estimateRoute(publishDraft.origin, publishDraft.destination);

    // SRC-006: Prevent overlapping schedule commitments (including midnight crossings) for the same vehicle or driver
    final conflict = _findScheduleConflict(
      departureDate: publishDraft.date,
      departureTime: publishDraft.departureTime,
      vehicleId: vehicle.id,
      driverId: drvRec?.driverId ?? '',
      durationText: routeEst.durationText,
    );
    if (conflict != null) {
      throw StateError(conflict);
    }

    final driverProfile = drvRec != null
        ? UserProfile(
            id: drvRec.driverId,
            firstName: drvRec.fullName.split(' ').first,
            lastName: drvRec.fullName.split(' ').skip(1).join(' '),
            email: '${drvRec.driverId}@rideflow.in',
            phone: drvRec.phone,
            city: drvRec.homeTerminal,
            role: UserRole.driver,
            rating: drvRec.rating,
            ridesPublished: drvRec.completedTrips,
            verification: const VerificationState(
              phoneVerified: true,
              emailVerified: true,
              governmentIdStatus: VerificationStatus.verified,
              driverLicenseStatus: VerificationStatus.verified,
              selfieStatus: VerificationStatus.verified,
            ),
          )
        : UserProfile(
            id: '',
            firstName: 'Driver',
            lastName: 'To Be Assigned',
            email: '',
            phone: pub.phone,
            city: pub.city,
            role: UserRole.driver,
          );

    final seatCount = publishDraft.seatsAvailable;
    // REQ-OWNER-06: Respect vehicle / draft disabled seats when generating India RHD seat layout
    final effectiveDisabled = (publishDraft.disabledSeatIds.isNotEmpty
            ? publishDraft.disabledSeatIds
            : vehicle.disabledSeatIds)
        .map((e) => e.trim().toUpperCase())
        .toSet();
    final List<SeatSlot> finalSeats;
    if (effectiveDisabled.isEmpty) {
      finalSeats = defaultSeatLayout(totalPassengerSeats: seatCount, bookedCount: 0);
    } else {
      final fullLayout = defaultSeatLayout(totalPassengerSeats: vehicle.totalPassengerSeats, bookedCount: 0);
      final drvSlots = fullLayout.where((s) => s.status == SeatStatus.driver).toList();
      final enabledPass = fullLayout
          .where((s) => s.status != SeatStatus.driver && !effectiveDisabled.contains(s.seatId.toUpperCase()))
          .toList();
      if (enabledPass.length < seatCount) {
        throw InputValidationException(
          'Enabled seats (${enabledPass.length}) is fewer than offered seats ($seatCount). Re-enable seats or lower seat count.',
        );
      }
      finalSeats = [...drvSlots, ...enabledPass.take(seatCount)];
    }

    final newRide = Ride(
      id: _nextId('ride'),
      publisherId: activePublisherId,
      assignedDriverId: drvRec?.driverId ?? '',
      driver: driverProfile,
      vehicle: vehicle,
      origin: publishDraft.origin,
      destination: publishDraft.destination,
      intermediateStops: publishDraft.intermediateStop.trim().isNotEmpty
          ? [
              LocationPoint(
                name: publishDraft.intermediateStop.trim(),
                address: publishDraft.intermediateStop.trim(),
                city: publishDraft.intermediateStop.trim(),
                latitude: (publishDraft.origin.latitude + publishDraft.destination.latitude) / 2,
                longitude: (publishDraft.origin.longitude + publishDraft.destination.longitude) / 2,
              )
            ]
          : [],
      departureDate: publishDraft.date.trim(),
      departureTime: publishDraft.departureTime.trim(),
      arrivalTime: '12:00 PM',
      durationText: routeEst.durationText,
      distanceKm: routeEst.distanceKm,
      pricePerSeat: publishDraft.pricePerSeat,
      totalSeats: seatCount,
      availableSeats: seatCount,
      seats: finalSeats,
      status: RideStatus.published, // SRC-001: Published immediately for passenger discovery & booking!
      bookingMode: publishDraft.bookingMode,
      preferences: publishDraft.preferences,
      tripNote: publishDraft.tripNote,
      isRecurring: publishDraft.isRecurring,
      returnTripAvailable: publishDraft.returnTripAvailable,
    );
    rides = [newRide, ...rides];
    driverEarnings = driverEarnings.copyWith(
      activeRidesCount: driverEarnings.activeRidesCount + 1,
      upcomingRidesCount: driverEarnings.upcomingRidesCount + 1,
    );
    _trackBgSync(rfdb.syncPublishedRide(newRide));
    notifyListeners();
    return newRide;
  }

  /// SRC-010, SRC-014, SRC-020, SRC-031, SRC-033, REQ-OWNER-11:
  /// Validates against authoritative live ride state (blocks editing cancelled/completed rides,
  /// preserves ongoing status & booked seats against stale snapshots, validates positive finite fare,
  /// enforces advance-date window, and allows safe seat count resizing between bookedCount..vehicleCapacity).
  void updateRide(Ride updated) {
    _requireAuthenticated('edit a ride');
    final current = findRideById(updated.id);
    if (current == null) {
      throw StateError('Ride "${updated.id}" not found.');
    }
    if (current.status == RideStatus.cancelled || current.status == RideStatus.completed) {
      throw StateError('Cannot edit a ${current.status.code} ride. Republish it as a new ride instead.');
    }

    // SRC-031 & SRC-033: Positive finite fare is required on Edit just as on Publish
    if (!updated.pricePerSeat.isFinite || updated.pricePerSeat <= 0) {
      throw const InputValidationException('Please enter a valid positive fare per seat in ₹.');
    }

    // SRC-020: Validate edited departure schedule (date validity, non-past, and max advance horizon)
    final scheduleChanged = updated.departureDate.trim() != current.departureDate.trim() ||
        updated.departureTime.trim() != current.departureTime.trim();
    if (current.status != RideStatus.ongoing || scheduleChanged) {
      final scheduleErr = FareCalculator.validateDepartureSchedule(
        dateRaw: updated.departureDate,
        timeRaw: updated.departureTime,
        maxAdvanceMonths: platformConfig.maxAdvanceBookingMonths,
      );
      if (scheduleErr != null) {
        throw InputValidationException(scheduleErr);
      }
    }

    // REQ-OWNER-11 & SRC-014: Safely resize offered seat inventory without dropping booked seats
    final liveVehicle = vehicles.where((v) => v.id == current.vehicle.id).firstOrNull ?? current.vehicle;
    final maxVehicleSeats = liveVehicle.totalPassengerSeats;
    final requestedTotalSeats = updated.totalSeats;
    final bookedSeats = current.seats.where((s) => s.status == SeatStatus.booked).toList();
    final activeBookedIds = {
      ...bookedSeats.map((s) => s.seatId.toUpperCase()),
      for (final b in bookings)
        if (b.rideId == current.id && _isSeatHoldingBookingStatus(b.status))
          ...b.seatIds.map((s) => s.trim().toUpperCase()),
    };
    if (requestedTotalSeats < 1) {
      throw const InputValidationException('Offered seats must be at least 1.');
    }
    if (requestedTotalSeats > maxVehicleSeats) {
      throw InputValidationException(
        'Cannot offer $requestedTotalSeats seats on ${liveVehicle.displayName} (max capacity: $maxVehicleSeats).',
      );
    }
    if (requestedTotalSeats < activeBookedIds.length) {
      throw InputValidationException(
        'Cannot reduce offered seats to $requestedTotalSeats because ${activeBookedIds.length} seat(s) are already booked.',
      );
    }

    // Rebuild seats preserving all booked seats and adjusting available slots to match requestedTotalSeats
    final fullTemplate = defaultSeatLayout(totalPassengerSeats: maxVehicleSeats, bookedCount: 0);
    final driverSlots = fullTemplate.where((s) => s.status == SeatStatus.driver).toList();
    final existingBookedSlots = current.seats
        .where((s) => s.status == SeatStatus.booked || activeBookedIds.contains(s.seatId.toUpperCase()))
        .map((s) => SeatSlot(
              seatId: s.seatId,
              label: s.label,
              row: s.row,
              column: s.column,
              status: SeatStatus.booked,
            ))
        .toList();
    final bookedIdSet = existingBookedSlots.map((s) => s.seatId.toUpperCase()).toSet();
    final neededAvailable = requestedTotalSeats - existingBookedSlots.length;
    final availableCandidates = <SeatSlot>[
      ...current.seats.where((s) => s.status == SeatStatus.available && !bookedIdSet.contains(s.seatId.toUpperCase())),
      ...fullTemplate.where(
        (s) =>
            s.status != SeatStatus.driver &&
            !bookedIdSet.contains(s.seatId.toUpperCase()) &&
            !current.seats.any((cs) => cs.seatId.toUpperCase() == s.seatId.toUpperCase()),
      ),
    ];
    final mergedSeats = <SeatSlot>[
      ...driverSlots,
      ...existingBookedSlots,
      ...availableCandidates.take(neededAvailable),
    ];
    final newAvailableCount = mergedSeats.where((s) => s.status == SeatStatus.available).length;

    // SRC-006: Prevent editing a ride into a schedule overlap (including midnight crossings)
    final conflict = _findScheduleConflict(
      departureDate: updated.departureDate.trim(),
      departureTime: updated.departureTime.trim(),
      vehicleId: current.vehicle.id,
      driverId: current.assignedDriverId,
      excludeRideId: current.id,
      durationText: current.durationText,
    );
    if (conflict != null) {
      throw StateError(conflict);
    }

    // Never overwrite live lifecycle status/driverPhase/assignedDriverId from a stale UI copy!
    final mergedRide = current.copyWith(
      departureDate: updated.departureDate.trim(),
      departureTime: updated.departureTime.trim(),
      pricePerSeat: updated.pricePerSeat,
      bookingMode: updated.bookingMode,
      tripNote: updated.tripNote,
      totalSeats: requestedTotalSeats,
      availableSeats: newAvailableCount,
      seats: mergedSeats,
    );

    rides = rides.map((r) => r.id == current.id ? mergedRide : r).toList();
    _syncRideIntoBookings(mergedRide);
    _trackBgSync(rfdb.syncPublishedRide(mergedRide));
    notifyListeners();
  }

  /// REQ-OWNER-10: Pre-fills `publishDraft` from a cancelled ride so the Publisher can republish
  /// it as a brand-new ride without mutating the cancelled ride or its historical bookings.
  PublishRideDraft prepareRepublishFromCancelledRide(String rideId) {
    final source = findRideById(rideId);
    if (source == null) {
      throw StateError('Ride "$rideId" not found.');
    }
    if (source.status != RideStatus.cancelled) {
      throw StateError('Only cancelled rides can be republished as a new ride.');
    }
    final scheduleOk = FareCalculator.validateDepartureSchedule(
          dateRaw: source.departureDate,
          timeRaw: source.departureTime,
          maxAdvanceMonths: platformConfig.maxAdvanceBookingMonths,
        ) ==
        null;
    final freshDate = scheduleOk
        ? source.departureDate
        : _formatDateLabel(DateTime.now().add(const Duration(days: 1)));
    publishDraft = PublishRideDraft(
      origin: source.origin,
      destination: source.destination,
      intermediateStop: source.intermediateStops.isNotEmpty ? source.intermediateStops.first.name : '',
      date: freshDate,
      departureTime: source.departureTime.isNotEmpty ? source.departureTime : '07:30 AM',
      isRecurring: source.isRecurring,
      returnTripAvailable: source.returnTripAvailable,
      seatsAvailable: source.totalSeats.clamp(1, source.vehicle.totalPassengerSeats),
      pricePerSeat: source.pricePerSeat > 0 ? source.pricePerSeat : 550.0,
      selectedVehicleId: source.vehicle.id,
      selectedDriverId: '',
      preferences: source.preferences,
      bookingMode: source.bookingMode,
      tripNote: source.tripNote,
      disabledSeatIds: source.vehicle.disabledSeatIds,
    );
    notifyListeners();
    return publishDraft;
  }

  /// REQ-OWNER-10: Directly publishes a fresh new ride cloned from a cancelled ride while keeping
  /// the cancelled ride and its original bookings/refunds completely unchanged.
  Future<Ride> republishCancelledRide(
    String rideId, {
    String? newDepartureDate,
    String? newDepartureTime,
  }) async {
    final draft = prepareRepublishFromCancelledRide(rideId);
    publishDraft = draft.copyWith(
      date: (newDepartureDate != null && newDepartureDate.trim().isNotEmpty) ? newDepartureDate.trim() : draft.date,
      departureTime: (newDepartureTime != null && newDepartureTime.trim().isNotEmpty)
          ? newDepartureTime.trim()
          : draft.departureTime,
    );
    return publishRide();
  }

  void cancelRide(String rideId, String reason) {
    Ride? cancelledRide;
    rides = rides.map((r) {
      if (r.id == rideId) {
        cancelledRide = r.copyWith(status: RideStatus.cancelled);
        _trackBgSync(rfdb.syncPublishedRide(cancelledRide!));
        return cancelledRide!;
      }
      return r;
    }).toList();
    if (cancelledRide != null) {
      _syncRideIntoBookings(cancelledRide!);
    }
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Ride Cancelled',
        body: 'Passengers notified ($reason) and automatic 100% ₹ refunds initiated.',
        timestamp: 'Just now',
        category: NotificationCategory.rideUpdate,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  /// SRC-030: Returns `true` only if the ride had an eligible driver, was `ongoing`, and transitioned to `completed`.
  bool completeRide(String rideId) => advanceDriverTripPhase(rideId, DriverTripPhase.tripCompleted);

  // --- Admin Operations, Audit Logs, Disputes & Rules Engine (Section 3.4) ---

  void _requireAdminAction(String actionLabel) {
    _requireAuthenticated(actionLabel);
  }

  void _appendAudit(String actionTaken, String targetId, String reasonNote) {
    final log = AdminAuditLog(
      logId: _nextId('log'),
      adminUserId: currentUser.email.isNotEmpty ? currentUser.email : 'admin_root',
      actionTaken: actionTaken,
      targetEntityId: targetId,
      reasonNote: reasonNote,
      timestamp: 'Just now',
    );
    adminAuditLogs = [log, ...adminAuditLogs];
    _trackBgSync(rfdb.syncAdminAuditLog(log));
  }

  void adminApproveDriver(String driverId) {
    _requireAdminAction('approve a driver');
    drivers = drivers.map((d) {
      if (d.driverId == driverId) {
        final u = d.copyWith(approvalStatus: DriverApprovalStatus.approved, clearRejection: true);
        _trackBgSync(rfdb.syncDriverRecord(u));
        return u;
      }
      return d;
    }).toList();
    _appendAudit('APPROVE_DRIVER', driverId, 'Driving Licence verified & approved.');
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Driver KYC Approved',
        body: 'Driver $driverId has been approved by Admin and can now toggle shift online.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  void adminRejectDriver(String driverId, String reason) {
    _requireAdminAction('reject a driver');
    drivers = drivers.map((d) {
      if (d.driverId == driverId) {
        final u = d.copyWith(approvalStatus: DriverApprovalStatus.rejected, rejectionReason: reason, isShiftActive: false);
        _trackBgSync(rfdb.syncDriverRecord(u));
        return u;
      }
      return d;
    }).toList();
    _appendAudit('REJECT_DRIVER', driverId, reason);
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Driver Verification Failed — Fix Required',
        body: 'Driver $driverId rejected ($reason). Please re-upload Driving Licence.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  void adminSuspendDriver(String driverId, String reason) {
    _requireAdminAction('suspend a driver');
    drivers = drivers.map((d) {
      if (d.driverId == driverId) {
        final u = d.copyWith(approvalStatus: DriverApprovalStatus.suspended, rejectionReason: reason, isShiftActive: false);
        _trackBgSync(rfdb.syncDriverRecord(u));
        return u;
      }
      return d;
    }).toList();
    _appendAudit('SUSPEND_DRIVER', driverId, reason);
    notifyListeners();
  }

  void adminApproveVehicle(String vehicleId) {
    _requireAdminAction('approve a vehicle');
    vehicles = vehicles.map((v) {
      if (v.id == vehicleId) {
        final u = v.copyWith(approvalStatus: VehicleApprovalStatus.approved, clearRejection: true);
        _trackBgSync(rfdb.syncVehicle(u));
        return u;
      }
      return v;
    }).toList();
    _appendAudit('APPROVE_VEHICLE', vehicleId, 'RC, Insurance & PUC verified.');
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Vehicle Added to Active Fleet',
        body: 'Vehicle $vehicleId passed Admin compliance audit and can now be assigned to trips.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  void adminRejectVehicle(String vehicleId, String reason) {
    _requireAdminAction('reject a vehicle');
    vehicles = vehicles.map((v) {
      if (v.id == vehicleId) {
        final u = v.copyWith(approvalStatus: VehicleApprovalStatus.rejected, rejectionReason: reason);
        _trackBgSync(rfdb.syncVehicle(u));
        return u;
      }
      return v;
    }).toList();
    _appendAudit('REJECT_VEHICLE', vehicleId, reason);
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'Vehicle Rejected — Resubmit Compliance Docs',
        body: 'Vehicle $vehicleId rejected ($reason). Fix RC/Insurance/PUC and re-submit.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  void adminToggleAccountSuspension(String accountId) {
    _requireAdminAction('suspend or reactivate an account');
    ManagedAccount? target;
    managedAccounts = managedAccounts.map((a) {
      if (a.accountId == accountId) {
        target = a.copyWith(isSuspended: !a.isSuspended);
        return target!;
      }
      return a;
    }).toList();
    if (target != null) {
      _appendAudit(
        target!.isSuspended ? 'SUSPEND_ACCOUNT' : 'REACTIVATE_ACCOUNT',
        accountId,
        target!.isSuspended ? 'Account suspended by Admin permissions console.' : 'Account access restored by Admin.',
      );
    }
    notifyListeners();
  }

  void adminToggleModeratorRole(String accountId) {
    _requireAdminAction('update moderator permissions');
    ManagedAccount? target;
    managedAccounts = managedAccounts.map((a) {
      if (a.accountId == accountId) {
        target = a.copyWith(isModerator: !a.isModerator);
        return target!;
      }
      return a;
    }).toList();
    if (target != null) {
      _appendAudit(
        'UPDATE_ROLE_PERMISSION',
        accountId,
        target!.isModerator ? 'Granted Moderator permissions.' : 'Revoked Moderator permissions.',
      );
    }
    notifyListeners();
  }

  void adminResolveIncident(String reportId, String resolutionNote) {
    _requireAdminAction('resolve a safety incident');
    safetyReports = safetyReports.map((r) {
      if (r.id == reportId) {
        final u = r.copyWith(status: IncidentStatus.resolved);
        _trackBgSync(rfdb.syncSafetyReport(u));
        return u;
      }
      return r;
    }).toList();
    _appendAudit('RESOLVE_INCIDENT', reportId, resolutionNote);
    notifyListeners();
  }

  void adminApproveManualRefund(String bookingId) {
    _requireAdminAction('approve a manual refund');
    bookings = bookings.map((b) => b.id == bookingId ? b.copyWith(status: BookingStatus.refunded) : b).toList();
    if (activeBooking?.id == bookingId) {
      activeBooking = activeBooking?.copyWith(status: BookingStatus.refunded);
    }
    _appendAudit('MANUAL_REFUND_OVERRIDE', bookingId, 'Admin approved 100% INR refund override.');
    notifyListeners();
  }

  void adminUpdatePlatformConfig(PlatformConfig updated) {
    _requireAdminAction('update platform rules');
    final clampedMonths = updated.maxAdvanceBookingMonths.clamp(1, 24);
    final sanitized = updated.copyWith(maxAdvanceBookingMonths: clampedMonths);
    platformConfig = sanitized;
    _appendAudit(
      'UPDATE_COMMISSION_RULES',
      'platform_config',
      'Commission ${sanitized.platformCommissionPercent.toStringAsFixed(1)}%, GST ${sanitized.gstPercent.toStringAsFixed(1)}%, Base ₹${sanitized.baseRatePerKmInr.toStringAsFixed(1)}/km, Surge Cap ${sanitized.surgeCapMultiplier.toStringAsFixed(1)}x, Max Advance ${sanitized.maxAdvanceBookingMonths} mo',
    );
    notifyListeners();
  }

  String generateFinancialCsvExport() {
    final buf = StringBuffer('TransactionID,BookingID,Route,Method,Type,AmountINR,Status,Date\n');
    for (final t in transactions) {
      buf.writeln('${t.id},${t.bookingId},"${t.title}",${t.paymentMethod.label},${t.type.name},${t.amount.toStringAsFixed(2)},${t.status.label},"${t.date}"');
    }
    _appendAudit('EXPORT_FINANCIAL_CSV', 'transactions', 'Exported ${transactions.length} INR ledger records for Google Sheets audit.');
    notifyListeners();
    return buf.toString();
  }

  // --- Passenger Search, Booking & Payments (Section 3.1) ---

  List<Ride> get filteredRides => FareCalculator.filterAndSort(rides, searchQuery);

  Ride? findRideById(String rideId) => rides.where((r) => r.id == rideId).firstOrNull;

  static final Ride _emptyPlaceholderRide = Ride(
    id: '',
    publisherId: '',
    assignedDriverId: '',
    driver: const UserProfile(id: '', firstName: 'No', lastName: 'Driver', email: '', phone: '', city: ''),
    vehicle: const Vehicle(id: '', ownerId: '', make: '-', model: '-', year: 2025, color: '-', licensePlate: '-'),
    origin: LocationService.curatedIndianPlaces.first,
    destination: LocationService.curatedIndianPlaces[2],
    departureDate: '',
    departureTime: '',
    arrivalTime: '',
    durationText: '',
    distanceKm: 0,
    pricePerSeat: 0,
    totalSeats: 0,
    availableSeats: 0,
    status: RideStatus.cancelled,
  );

  /// SRC-009: Never silently resolves an unknown rideId to an unrelated ride.
  Ride getRideById(String rideId) => findRideById(rideId) ?? _emptyPlaceholderRide;

  Future<LocationPoint?> requestLocationPermissionAndFetch({bool applyAsOrigin = false}) async {
    if (isLocatingUser) return userCurrentLocation;
    isLocatingUser = true;
    locationStatusMessage = null;
    notifyListeners();

    final res = await locationService.requestAndFetchCurrentLocation();
    locationPermission = res.state;
    locationStatusMessage = res.message;
    if (res.location != null) {
      userCurrentLocation = res.location;
      if (applyAsOrigin) {
        searchQuery = searchQuery.copyWith(origin: res.location);
      }
      // Immediately re-sort curated nearby Indian places closest to user's GPS
      placeSuggestions = locationService.filterLocalInstant(
        '',
        biasLat: res.location!.latitude,
        biasLng: res.location!.longitude,
      );
    }
    isLocatingUser = false;
    notifyListeners();
    return userCurrentLocation;
  }

  Future<void> openAppLocationSettings() => locationService.openAppLocationSettings();

  /// SRC-041: Properly swaps origin & destination even when one side is null (explicitly clearing the other).
  void swapOriginAndDestination() {
    final oldOrigin = searchQuery.origin;
    final oldDest = searchQuery.destination;
    searchQuery = searchQuery.copyWith(
      origin: oldDest,
      destination: oldOrigin,
      clearOrigin: oldDest == null,
      clearDestination: oldOrigin == null,
    );
    notifyListeners();
  }

  Future<void> searchPlaces(String query) async {
    final seq = ++_searchSeq;
    final biasLat = userCurrentLocation?.latitude;
    final biasLng = userCurrentLocation?.longitude;

    // 1. Zero-latency local Indian autofill first
    placeSuggestions = locationService.filterLocalInstant(query, biasLat: biasLat, biasLng: biasLng);
    if (query.trim().length < 2) {
      isSearchingPlaces = false;
      notifyListeners();
      return;
    }

    isSearchingPlaces = true;
    notifyListeners();

    // 2. Live India-biased Photon + Nominatim autocomplete
    final live = await locationService.searchPlaces(query, biasLat: biasLat, biasLng: biasLng);
    if (seq != _searchSeq) return; // Discard stale response from an earlier keystroke
    placeSuggestions = live;
    isSearchingPlaces = false;
    notifyListeners();
  }

  void selectOrigin(LocationPoint point) {
    searchQuery = searchQuery.copyWith(origin: point);
    notifyListeners();
  }

  Future<void> selectOriginLatLng(double lat, double lng) async {
    final resolved = await locationService.reverseGeocode(lat, lng);
    searchQuery = searchQuery.copyWith(origin: resolved);
    notifyListeners();
  }

  void selectDestination(LocationPoint point) {
    searchQuery = searchQuery.copyWith(destination: point);
    notifyListeners();
  }

  Future<void> selectDestinationLatLng(double lat, double lng) async {
    final resolved = await locationService.reverseGeocode(lat, lng);
    searchQuery = searchQuery.copyWith(destination: resolved);
    notifyListeners();
  }

  void selectPopularRoute(PopularRoute route) {
    searchQuery = searchQuery.copyWith(origin: route.origin, destination: route.destination);
    notifyListeners();
  }

  void updateDateAndTime(String date, TimePreference pref) {
    searchQuery = searchQuery.copyWith(date: date, timePreference: pref);
    notifyListeners();
  }

  void updatePassengerCount(int count, bool infantSeat, bool extraLuggage) {
    searchQuery = searchQuery.copyWith(passengerCount: count.clamp(1, 4), infantSeat: infantSeat, extraLuggage: extraLuggage);
    notifyListeners();
  }

  void updateFilter(SearchFilter filter) {
    searchQuery = searchQuery.copyWith(filter: filter);
    notifyListeners();
  }

  void updateSort(SortOption sort) {
    searchQuery = searchQuery.copyWith(sortOption: sort);
    notifyListeners();
  }

  void resetSelectedSeatsForRide(Ride ride) {
    final avail = ride.seats.where((s) => s.status == SeatStatus.available).toList();
    selectedSeatIds = avail.isNotEmpty ? {avail.first.seatId} : {};
    notifyListeners();
  }

  void toggleSeat(String seatId) {
    if (selectedSeatIds.contains(seatId)) {
      if (selectedSeatIds.length > 1) selectedSeatIds = {...selectedSeatIds}..remove(seatId);
    } else {
      selectedSeatIds = {...selectedSeatIds, seatId};
    }
    notifyListeners();
  }

  static bool _isSeatHoldingBookingStatus(BookingStatus status) {
    return status == BookingStatus.pendingPayment ||
        status == BookingStatus.confirmed ||
        status == BookingStatus.checkedIn ||
        status == BookingStatus.completed;
  }

  /// SRC-004 & SRC-021: Never frees a seat that is actively held by another seat-holding booking,
  /// and synchronizes updated ride seat inventory back into all bookings for that ride.
  void _releaseSeatsForBooking(Booking bk) {
    final stillHeldByOthers = <String>{
      for (final other in bookings)
        if (other.id != bk.id && other.rideId == bk.rideId && _isSeatHoldingBookingStatus(other.status))
          ...other.seatIds.map((s) => s.trim().toUpperCase()),
    };
    final toRelease = bk.seatIds
        .map((s) => s.trim().toUpperCase())
        .where((s) => !stillHeldByOthers.contains(s))
        .toSet();
    if (toRelease.isEmpty) return;

    Ride? updatedRide;
    rides = rides.map((r) {
      if (r.id != bk.rideId) return r;
      final updatedSeats = r.seats.map((slot) {
        if (slot.status == SeatStatus.booked && toRelease.contains(slot.seatId.toUpperCase())) {
          return SeatSlot(
            seatId: slot.seatId,
            label: slot.label,
            row: slot.row,
            column: slot.column,
            status: SeatStatus.available,
          );
        }
        return slot;
      }).toList();
      final availCount = updatedSeats.where((s) => s.status == SeatStatus.available).length;
      updatedRide = r.copyWith(seats: updatedSeats, availableSeats: availCount);
      return updatedRide!;
    }).toList();
    if (updatedRide != null) {
      _syncRideIntoBookings(updatedRide!);
    }
  }

  Future<Booking> createBooking({
    required String rideId,
    required List<String> seatIds,
    required String pickupNote,
    required String messageToDriver,
  }) async {
    _requireAuthenticated('book a ride');
    // SRC-035 (QA-DEC-20261225-PUBLISHER-BOOK-001): Block booking while in active Publisher role.
    if (activeRole == UserRole.publisher) {
      throw StateError('Publisher role cannot book seats. Switch to Passenger role to book this ride.');
    }
    final ride = findRideById(rideId);
    if (ride == null) {
      throw StateError('Ride "$rideId" not found.');
    }
    // SRC-019: Only open rides (`published` or `ongoing`) accept new bookings (blocks cancelled, completed, draft, awaiting_driver!)
    if (ride.status != RideStatus.published && ride.status != RideStatus.ongoing) {
      throw StateError('This ride is not open for booking (${ride.status.code}).');
    }

    // SRC-004: Strict seat existence, uniqueness & availability validation
    final chosen = seatIds.map((s) => s.trim().toUpperCase()).where((s) => s.isNotEmpty).toList();
    if (chosen.isEmpty) {
      throw const InputValidationException('Please select at least one valid passenger seat.');
    }
    final uniqueChosen = chosen.toSet();
    if (uniqueChosen.length != chosen.length) {
      throw const InputValidationException('Duplicate seat IDs cannot be booked in the same request.');
    }

    final seatMap = {for (final slot in ride.seats) slot.seatId.toUpperCase(): slot};
    final alreadyHeldSeats = <String>{
      for (final b in bookings)
        if (b.rideId == ride.id && _isSeatHoldingBookingStatus(b.status))
          ...b.seatIds.map((s) => s.trim().toUpperCase()),
    };

    for (final seatId in chosen) {
      final slot = seatMap[seatId];
      if (slot == null || slot.status == SeatStatus.driver) {
        throw InputValidationException('Seat "$seatId" does not exist on this ride.');
      }
      if (slot.status == SeatStatus.booked || alreadyHeldSeats.contains(seatId)) {
        throw StateError('Seat "$seatId" is already booked. Please choose another available seat.');
      }
    }

    if (chosen.length > ride.availableSeats) {
      throw StateError('Only ${ride.availableSeats} seat(s) left on this ride.');
    }

    final fare = FareCalculator.calculate(
      pricePerSeat: ride.pricePerSeat,
      seatCount: chosen.length,
      commissionPercent: platformConfig.platformCommissionPercent,
      gstPercent: platformConfig.gstPercent,
    );
    final id = _nextId('bk');
    final otp = (1000 + Random().nextInt(9000)).toString();
    // Passenger Flow: Checkout & Payment must succeed before Booking Confirmed & Boarding OTP issued
    const status = BookingStatus.pendingPayment;

    // Immediately mark booked seats on the ride & decrement availableSeats to prevent sequential double-booking
    final updatedSeats = ride.seats.map((slot) {
      if (uniqueChosen.contains(slot.seatId.toUpperCase())) {
        return SeatSlot(
          seatId: slot.seatId,
          label: slot.label,
          row: slot.row,
          column: slot.column,
          status: SeatStatus.booked,
        );
      }
      return slot;
    }).toList();
    final updatedRide = ride.copyWith(
      seats: updatedSeats,
      availableSeats: updatedSeats.where((s) => s.status == SeatStatus.available).length,
    );
    rides = rides.map((r) => r.id == ride.id ? updatedRide : r).toList();
    // SRC-021: Synchronize updated seat availability into existing bookings for this ride as well
    _syncRideIntoBookings(updatedRide);
    selectedSeatIds = selectedSeatIds.where((s) => !uniqueChosen.contains(s.toUpperCase())).toSet();

    final booking = Booking(
      id: id,
      rideId: updatedRide.id,
      ride: updatedRide,
      passengerId: currentUser.id,
      passengerName: currentUser.fullName,
      passengerPhone: currentUser.phone,
      passengerRating: currentUser.rating,
      seatIds: chosen,
      pickupNote: pickupNote,
      messageToDriver: messageToDriver,
      seatPriceTotal: fare.seatSubtotal,
      platformFee: fare.platformFee,
      discount: fare.promoDiscount,
      taxAmount: fare.taxAmount,
      totalAmount: fare.totalAmount,
      status: status,
      boardingOtp: otp,
      passCode: 'RF-${id.substring(id.length - 5).toUpperCase()}',
    );
    bookings = [booking, ...bookings];
    activeBooking = booking;
    _trackBgSync(rfdb.syncBooking(booking));
    notifyListeners();
    return booking;
  }

  /// SRC-004 & SRC-010: Only pending bookings on an open ride without conflicting seat claims can be approved.
  bool approveBooking(String bookingId) {
    final target = bookings.where((b) => b.id == bookingId).firstOrNull;
    if (target == null || target.status != BookingStatus.pendingPayment) {
      return false;
    }
    final parentRide = findRideById(target.rideId);
    if (parentRide == null ||
        (parentRide.status != RideStatus.published && parentRide.status != RideStatus.ongoing)) {
      return false;
    }
    final targetSeats = target.seatIds.map((s) => s.trim().toUpperCase()).toSet();
    final conflictingHolder = bookings.any((other) {
      if (other.id == target.id || other.rideId != target.rideId) return false;
      if (!_isSeatHoldingBookingStatus(other.status)) return false;
      return other.seatIds.any((s) => targetSeats.contains(s.trim().toUpperCase()));
    });
    if (conflictingHolder) {
      return false;
    }
    bookings = bookings
        .map((b) => b.id == bookingId ? b.copyWith(status: BookingStatus.confirmed, ride: parentRide) : b)
        .toList();
    if (activeBooking?.id == bookingId) {
      activeBooking = activeBooking?.copyWith(status: BookingStatus.confirmed, ride: parentRide);
    }
    final confirmed = bookings.where((b) => b.id == bookingId).firstOrNull;
    if (confirmed != null) {
      _trackBgSync(rfdb.syncBooking(confirmed));
    }
    notifyListeners();
    return true;
  }

  /// SRC-004: Only pending bookings can be declined; repeated/stale declines on already-declined
  /// or cancelled bookings are ignored and NEVER release another booking's seats.
  bool declineBooking(String bookingId) {
    final target = bookings.where((b) => b.id == bookingId).firstOrNull;
    if (target == null || target.status != BookingStatus.pendingPayment) {
      return false;
    }
    bookings = bookings.map((b) => b.id == bookingId ? b.copyWith(status: BookingStatus.declined) : b).toList();
    // SRC-013: Keep activeBooking status strictly synchronized with bookings list
    if (activeBooking?.id == bookingId) {
      activeBooking = activeBooking?.copyWith(status: BookingStatus.declined);
    }
    _releaseSeatsForBooking(target);
    notifyListeners();
    return true;
  }

  void setPaymentMethod(PaymentMethodType method) {
    selectedPaymentMethod = method;
    notifyListeners();
  }

  void setSimulatePaymentFailure(bool value) {
    simulatePaymentFailure = value;
    notifyListeners();
  }

  /// SRC-003: Idempotent payment capture — repeated or concurrent calls for the same booking
  /// will NEVER create a second successful ledger entry.
  Future<bool> processPayment({String? bookingId}) async {
    final bk = (bookingId != null && bookingId.isNotEmpty)
        ? bookings.where((b) => b.id == bookingId).firstOrNull
        : (activeBooking ?? bookings.firstOrNull);
    if (bk == null) return false;

    // 1. Guard against already-captured booking (idempotent return, zero duplicate ledger rows!)
    final existingPaidTxn = transactions
        .where(
          (t) =>
              t.bookingId == bk.id &&
              t.type == TransactionType.payment &&
              t.status == TransactionStatus.completed,
        )
        .firstOrNull;
    if (existingPaidTxn != null ||
        bk.status == BookingStatus.confirmed ||
        bk.status == BookingStatus.checkedIn ||
        bk.status == BookingStatus.completed) {
      lastPaymentResult = PaymentResult(
        isSuccess: true,
        transactionId: existingPaidTxn?.id ?? 'ALREADY-PAID-${bk.id}',
        amount: existingPaidTxn?.amount ?? bk.totalAmount,
        method: existingPaidTxn?.paymentMethod ?? selectedPaymentMethod,
        timestamp: existingPaidTxn?.date ?? _todayLabel(),
      );
      notifyListeners();
      return true;
    }

    // 2. Guard against concurrent double-tap / parallel calls for the exact same bookingId
    if (_paymentsInFlight.contains(bk.id)) {
      return false;
    }

    _paymentsInFlight.add(bk.id);
    try {
      await Future.delayed(const Duration(milliseconds: 1400));

      // Re-verify after async delay in case state changed while awaiting
      final latestBk = bookings.where((b) => b.id == bk.id).firstOrNull;
      final duplicateAfterDelay = transactions
          .where(
            (t) =>
                t.bookingId == bk.id &&
                t.type == TransactionType.payment &&
                t.status == TransactionStatus.completed,
          )
          .firstOrNull;
      if (duplicateAfterDelay != null ||
          latestBk == null ||
          latestBk.status == BookingStatus.confirmed ||
          latestBk.status == BookingStatus.checkedIn ||
          latestBk.status == BookingStatus.completed) {
        return duplicateAfterDelay != null;
      }

      final txnId = _nextId('TXN').toUpperCase();
      final dateLabel = _todayLabel();
      if (simulatePaymentFailure) {
        lastPaymentResult = PaymentResult(
          isSuccess: false,
          transactionId: txnId,
          amount: latestBk.totalAmount,
          method: selectedPaymentMethod,
          timestamp: dateLabel,
          errorMessage: 'UPI / Razorpay authorization declined by bank. Please retry or choose another method.',
        );
        simulatePaymentFailure = false;
        notifyListeners();
        return false;
      }

      lastPaymentResult = PaymentResult(
        isSuccess: true,
        transactionId: txnId,
        amount: latestBk.totalAmount,
        method: selectedPaymentMethod,
        timestamp: dateLabel,
      );
      final confirmedBk = latestBk.copyWith(status: BookingStatus.confirmed);
      bookings = bookings.map((b) => b.id == latestBk.id ? confirmedBk : b).toList();
      if (activeBooking?.id == latestBk.id) {
        activeBooking = confirmedBk;
      }
      final txn = PaymentTransaction(
        id: txnId,
        bookingId: latestBk.id,
        title: '${latestBk.ride.origin.city} → ${latestBk.ride.destination.city}',
        subtitle: '${latestBk.ride.driver.fullName} • ${latestBk.seatIds.length} Seat(s) • OTP ${latestBk.boardingOtp}',
        date: dateLabel,
        amount: latestBk.totalAmount,
        paymentMethod: selectedPaymentMethod,
        status: TransactionStatus.completed,
        type: TransactionType.payment,
      );
      transactions = [txn, ...transactions];
      _trackBgSync(rfdb.syncPayment(txn));
      notifyListeners();
      return true;
    } finally {
      _paymentsInFlight.remove(bk.id);
    }
  }

  RefundDetail? cancelActiveBooking(CancellationReason reason, {int hoursBeforeDeparture = 36}) {
    final bk = activeBooking ?? bookings.firstOrNull;
    if (bk == null) return null;
    final calc = FareCalculator.calculateRefund(
      originalTotal: bk.totalAmount,
      platformFee: bk.platformFee,
      hoursBeforeDeparture: hoursBeforeDeparture,
    );
    final refundId = _nextId('RFD').toUpperCase();
    final dateLabel = _todayLabel();
    bookings = bookings
        .map((b) => b.id == bk.id
            ? b.copyWith(
                status: BookingStatus.cancelledRefundRequested,
                cancellationReason: reason.label,
                cancelledHoursBeforeDeparture: hoursBeforeDeparture,
              )
            : b)
        .toList();
    if (activeBooking?.id == bk.id) {
      activeBooking = activeBooking?.copyWith(
        status: BookingStatus.cancelledRefundRequested,
        cancellationReason: reason.label,
        cancelledHoursBeforeDeparture: hoursBeforeDeparture,
      );
    }
    _releaseSeatsForBooking(bk);
    final detail = RefundDetail(
      transactionId: refundId,
      bookingId: bk.id,
      originalFare: bk.totalAmount,
      cancellationFee: calc.cancellationFee,
      refundAmount: calc.refundAmount,
      policyTierLabel: calc.tierLabel,
      paymentMethodLabel: selectedPaymentMethod.subtitle,
      timeline: [
        RefundStep(title: 'cancelled_refund_requested', subtitle: 'Reason: ${reason.label}', timestamp: 'Just now', isCompleted: true),
        RefundStep(title: 'refund_processing', subtitle: 'Tier: ${calc.tierLabel}', timestamp: 'Just now', isCompleted: true),
        RefundStep(title: 'refunded', subtitle: 'Crediting to ${selectedPaymentMethod.label}', timestamp: 'Processing', isCompleted: false),
      ],
    );
    activeRefund = detail;
    final txn = PaymentTransaction(
      id: refundId,
      bookingId: bk.id,
      title: '${bk.ride.origin.city} → ${bk.ride.destination.city}',
      subtitle: '${reason.label} (${calc.tierLabel})',
      date: dateLabel,
      amount: calc.refundAmount,
      paymentMethod: selectedPaymentMethod,
      status: TransactionStatus.pending,
      type: TransactionType.refund,
    );
    transactions = [txn, ...transactions];
    _trackBgSync(rfdb.syncPayment(txn, refundAmount: calc.refundAmount, refundStatus: 'REFUND_PROCESSING'));
    notifyListeners();
    return detail;
  }

  RefundDetail getRefundDetail(String txnId) {
    if (activeRefund?.transactionId == txnId) return activeRefund!;
    final txn = transactions.where((t) => t.id == txnId).firstOrNull;
    final amt = txn?.amount ?? 0.0;
    return RefundDetail(
      transactionId: txnId,
      bookingId: txn?.bookingId ?? '-',
      originalFare: amt,
      cancellationFee: 0.0,
      refundAmount: amt,
      paymentMethodLabel: txn?.paymentMethod.subtitle ?? 'UPI / Razorpay',
      timeline: [
        RefundStep(title: 'cancelled_refund_requested', subtitle: 'Submitted via RideFlow app', timestamp: txn?.date ?? _todayLabel(), isCompleted: txn != null),
        RefundStep(title: 'refund_processing', subtitle: 'Tiered policy verified', timestamp: txn?.date ?? _todayLabel(), isCompleted: txn != null),
        RefundStep(title: 'refunded', subtitle: 'Credited back to original UPI / card', timestamp: txn?.status == TransactionStatus.completed ? 'Completed' : 'Pending', isCompleted: txn?.status == TransactionStatus.completed),
      ],
    );
  }

  // --- Communication, Reviews & Safety ---

  List<ChatMessage> messagesForThread(String threadId) => messagesByThread[threadId] ?? [];

  /// SRC-028: Rejects empty/blank participantId or participantName instead of creating broken threads.
  ChatThread openOrCreateThread(String participantId, String participantName, String rideSummary) {
    final cleanId = participantId.trim();
    final cleanName = participantName.trim();
    if (cleanId.isEmpty || cleanName.isEmpty) {
      throw const InputValidationException('Valid participant ID and name are required to start a chat.');
    }
    final existing = chatThreads.where((t) => t.participantId == cleanId).firstOrNull;
    if (existing != null) return existing;
    final parts = cleanName.split(' ').where((p) => p.isNotEmpty).toList();
    final initials = parts.map((e) => e[0]).take(2).join().toUpperCase();
    final created = ChatThread(
      id: _nextId('th'),
      participantId: cleanId,
      participantName: '$cleanName (Masked)',
      participantInitials: initials.isEmpty ? 'RF' : initials,
      rideSummary: rideSummary,
      lastMessage: 'Masked chat channel active',
      lastTimestamp: 'Now',
    );
    chatThreads = [created, ...chatThreads];
    notifyListeners();
    return created;
  }

  /// SRC-028 & SRC-037: Rejects messages when unauthenticated or targeting a nonexistent chat thread.
  bool sendMessage(String threadId, String content) {
    if (!isAuthenticated || currentUser.id.trim().isEmpty) return false;
    if (content.trim().isEmpty) return false;
    if (!chatThreads.any((t) => t.id == threadId)) return false;
    final msg = ChatMessage(
      id: _nextId('m'),
      threadId: threadId,
      senderId: currentUser.id,
      content: content.trim(),
      timestamp: 'Now',
      isFromCurrentUser: true,
    );
    messagesByThread = {
      ...messagesByThread,
      threadId: [...(messagesByThread[threadId] ?? []), msg],
    };
    chatThreads = chatThreads
        .map((t) => t.id == threadId ? t.copyWith(lastMessage: content.trim(), lastTimestamp: 'Now', unreadCount: 0) : t)
        .toList();
    _trackBgSync(rfdb.syncChatMessage(threadId, msg));
    notifyListeners();
    return true;
  }

  void markNotificationRead(String id) {
    notifications = notifications.map((n) => n.id == id ? n.copyWith(isRead: true) : n).toList();
    notifyListeners();
  }

  void markAllNotificationsRead() {
    notifications = notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
  }

  /// SRC-015: Uses strictly monotonic `_nextId` so rapid creation never produces colliding alert IDs.
  void createRideAlert(String origin, String destination, double maxPrice) {
    final alert = RideAlert(
      id: _nextId('al'),
      originCity: origin.trim().isEmpty ? 'Mumbai' : origin.trim(),
      destinationCity: destination.trim().isEmpty ? 'Pune' : destination.trim(),
      dateLabel: 'Flexible Dates',
      maxPrice: maxPrice,
    );
    rideAlerts = [alert, ...rideAlerts];
    notifyListeners();
  }

  void toggleRideAlert(String id, bool active) {
    rideAlerts = rideAlerts.map((a) => a.id == id ? a.copyWith(isActive: active) : a).toList();
    notifyListeners();
  }

  void deleteRideAlert(String id) {
    rideAlerts = rideAlerts.where((a) => a.id != id).toList();
    notifyListeners();
  }

  /// SRC-037, SRC-038 & SRC-048: Enforces authentication + strict name/email/phone validation before saving profile.
  Future<void> updateProfile(UserProfile updated) async {
    _requireAuthenticated('update profile');
    final nameErr = Validators.validateName(updated.fullName, fieldLabel: 'Full name');
    if (nameErr != null) throw InputValidationException(nameErr);

    final emailErr = Validators.validateEmail(updated.email);
    if (emailErr != null) throw InputValidationException(emailErr);

    final phoneErr = Validators.validateIndianMobile(updated.phone);
    if (phoneErr != null) throw InputValidationException(phoneErr);

    final normalizedEmail = Validators.normalizeEmail(updated.email);
    final canonicalPhone = Validators.normalizeIndianMobile(updated.phone)!;
    final cleaned = updated.copyWith(
      firstName: updated.firstName.trim(),
      lastName: updated.lastName.trim(),
      email: normalizedEmail,
      phone: canonicalPhone,
      city: updated.city.trim(),
    );
    await rfdb.syncUserProfile(cleaned);
    currentUser = cleaned;
    if (quickLoginUser != null && quickLoginUser!.id == cleaned.id) {
      quickLoginUser = cleaned;
    }
    notifyListeners();
  }

  /// SRC-040: Requires a non-empty assigned driver target (blocks reviewing driverless rides with empty targetUserId).
  void submitReview({required int rating, required List<String> tags, required String comment, String? privateNote}) {
    _requireAuthenticated('submit a review');
    final String targetId;
    if (activeBooking != null) {
      targetId = activeBooking!.ride.assignedDriverId.trim();
      if (targetId.isEmpty) {
        throw StateError('Cannot submit a driver review until a driver is assigned to this ride.');
      }
    } else {
      targetId = (activeDriver?.driverId ?? '').trim();
      if (targetId.isEmpty) {
        throw StateError('No assigned driver found to review.');
      }
    }
    final rev = Review(
      id: _nextId('rev'),
      targetUserId: targetId,
      reviewerName: currentUser.fullName.isEmpty ? 'Passenger' : currentUser.fullName,
      reviewerInitials: currentUser.initials,
      rating: rating.clamp(1, 5),
      dateLabel: 'Just now',
      tags: tags,
      comment: comment.trim().isEmpty ? 'Great intercity ride experience!' : comment.trim(),
      privateNote: privateNote?.trim().isEmpty == true ? null : privateNote?.trim(),
    );
    reviews = [rev, ...reviews];
    _trackBgSync(rfdb.syncReview(rev));
    notifyListeners();
  }

  void setLiveLocationShared(bool value) {
    liveLocationShared = value;
    notifyListeners();
  }

  void addEmergencyContact(String name, String phone) {
    if (name.trim().isEmpty || phone.trim().isEmpty) return;
    emergencyContacts = [
      ...emergencyContacts,
      EmergencyContact(
        id: _nextId('ec'),
        name: name.trim(),
        relationship: 'Trusted Contact',
        phone: phone.trim(),
      ),
    ];
    notifyListeners();
  }

  void triggerSos({String rideId = ''}) {
    final ride = rideId.isNotEmpty ? findRideById(rideId) : rides.firstOrNull;
    final lat = ride?.origin.latitude ?? userCurrentLocation?.latitude ?? 20.5937;
    final lng = ride?.origin.longitude ?? userCurrentLocation?.longitude ?? 78.9629;
    final sosReport = SafetyReport(
      id: _nextId('sos'),
      rideId: ride?.id ?? '',
      reportedByUserId: currentUser.id,
      targetRole: UserRole.driver,
      incidentKind: IncidentKind.sos,
      issueType: ReportIssueType.safetyConcern,
      rideReference: ride != null ? '${ride.origin.city} → ${ride.destination.city} (${ride.id})' : 'General SOS Alert',
      description: 'EMERGENCY SOS triggered by ${currentUser.fullName.isEmpty ? "User" : currentUser.fullName} (User ${currentUser.id}${ride != null ? ", Driver ${ride.assignedDriverId}" : ""}).',
      status: IncidentStatus.open,
      latitude: lat,
      longitude: lng,
      createdAt: 'Just now',
    );
    safetyReports = [sosReport, ...safetyReports];
    _trackBgSync(rfdb.syncSafetyReport(sosReport));
    notifications = [
      AppNotification(
        id: _nextId('n'),
        title: 'SOS Sent to Admin Incident Console',
        body: 'Coordinates, Passenger ID, Driver ID & Trip ID transmitted to Admin & emergency contacts.',
        timestamp: 'Just now',
        category: NotificationCategory.systemNotice,
      ),
      ...notifications,
    ];
    notifyListeners();
  }

  void submitSafetyReport({
    required ReportIssueType issueType,
    required String rideRef,
    required String description,
    required String evidence,
  }) {
    final report = SafetyReport(
      id: _nextId('rep'),
      reportedByUserId: currentUser.id,
      incidentKind: IncidentKind.dispute,
      issueType: issueType,
      rideReference: rideRef.trim().isEmpty ? 'General Report' : rideRef.trim(),
      description: description.trim(),
      evidenceNote: evidence.trim(),
      status: IncidentStatus.open,
      createdAt: _todayLabel(),
    );
    safetyReports = [report, ...safetyReports];
    _trackBgSync(rfdb.syncSafetyReport(report));
    notifyListeners();
  }
}
