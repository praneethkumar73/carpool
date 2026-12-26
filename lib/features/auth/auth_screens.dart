import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../utils/validators.dart';
import '../driver/kyc_upload_widget.dart';

/// Screen 01: Splash Screen
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final ctrl = ref.read(rideFlowProvider);
      await Future.wait([
        ctrl.sessionLoaded,
        Future.delayed(const Duration(milliseconds: 900)),
      ]);
      if (!mounted) return;
      context.go(ctrl.resolveInitialRoute());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.midnightNavy,
      body: SafeArea(
        child: Stack(
          children: [
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RideFlowLogoMark(size: 86),
                  SizedBox(height: 20),
                  Text(
                    'RIDEFLOW',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 34),
                child: Text(
                  'Flow together, travel better',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screens 02, 03, 04: Onboarding 1 (Share Journeys), 2 (Save Costs & Eco in ₹), 3 (Verified Members)
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _pages = [
    (
      'Share Journeys',
      'Share your travel expenses and journey as peers effortlessly across Indian highways and cities.',
    ),
    (
      'Save Costs & Eco',
      'Save fuel and toll costs in ₹ while cutting carbon emissions and reducing highway congestion.',
    ),
    (
      'Verified Members',
      'Aadhaar/ID verification, phone OTP checks, and peer reviews keep every ride trusted and safe.',
    ),
  ];

  Future<void> _finish() async {
    await ref.read(rideFlowProvider).completeOnboarding();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('Skip', style: TextStyle(color: RideFlowColors.textSecondary)),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  itemBuilder: (_, idx) {
                    final page = _pages[idx];
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            OnboardingIllustration(pageIndex: idx),
                            const SizedBox(height: 28),
                            Text(
                              page.$1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: RideFlowColors.textPrimary),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              page.$2,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15, height: 1.5, color: RideFlowColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  final active = i == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 8,
                    width: active ? 24 : 8,
                    decoration: BoxDecoration(
                      color: active ? RideFlowColors.royalBlue : RideFlowColors.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 28),
              RideFlowPrimaryButton(
                text: _currentPage == 2 ? 'Get Started' : 'Next',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: () {
                  if (_currentPage < 2) {
                    _pageController.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
                  } else {
                    _finish();
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen 05: Login / Sign In
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  UserRole _selectedRole = UserRole.passenger;
  bool _obscure = true;
  bool _loading = false;
  bool _biometricLoading = false;
  String? _emailError;
  String? _passError;
  String? _authError;

  Future<void> _signIn() async {
    final idErr = Validators.validateEmailOrIndianMobile(_emailCtrl.text);
    final passErr = Validators.validatePassword(_passwordCtrl.text);
    if (idErr != null || passErr != null) {
      setState(() {
        _emailError = idErr;
        _passError = passErr;
        _authError = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _emailError = null;
      _passError = null;
      _authError = null;
    });
    final ctrl = ref.read(rideFlowProvider);
    try {
      await ctrl.signInWithIdentifier(
        _emailCtrl.text.trim(),
        _passwordCtrl.text,
        role: _selectedRole,
      );
      if (!mounted) return;
      setState(() => _loading = false);
      context.go(ctrl.routeForRole(ctrl.activeRole));
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Bad state: ', '');
      setState(() {
        _loading = false;
        _authError = msg;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: RideFlowColors.dangerRed),
      );
    }
  }

  Future<void> _signInWithBiometrics() async {
    setState(() {
      _biometricLoading = true;
      _authError = null;
    });
    final ctrl = ref.read(rideFlowProvider);
    try {
      await ctrl.signInWithDeviceBiometrics(role: _selectedRole);
      if (!mounted) return;
      setState(() => _biometricLoading = false);
      context.go(ctrl.routeForRole(ctrl.activeRole));
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Bad state: ', '');
      setState(() {
        _biometricLoading = false;
        _authError = msg;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: RideFlowColors.dangerRed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final linkedUser = ctrl.quickLoginUser;
    final hasQuickLogin = ctrl.canUseDevicePinOrBiometricLogin;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            children: [
              const SizedBox(height: 16),
              const RideFlowLogoMark(size: 50),
              const SizedBox(height: 14),
              const Text('Login / Sign In', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Welcome back to RideFlow India', style: TextStyle(color: RideFlowColors.textSecondary)),
              const SizedBox(height: 18),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Sign in as Role', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: UserRole.values.map((role) {
                  final active = _selectedRole == role;
                  return ChoiceChip(
                    selected: active,
                    label: Text(role.label),
                    avatar: Icon(
                      RoleSwitcherPill.iconForRole(role),
                      size: 16,
                      color: active ? Colors.white : RideFlowColors.royalBlue,
                    ),
                    selectedColor: RideFlowColors.royalBlue,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : RideFlowColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedRole = role),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              RideFlowTextField(
                controller: _emailCtrl,
                label: 'Email ID or Mobile Number',
                placeholder: 'you@example.com or +91 98765 43210',
                leadingIcon: Icons.person_outline,
                keyboardType: TextInputType.text,
                onChanged: (_) {
                  if (_emailError != null || _authError != null) {
                    setState(() {
                      _emailError = null;
                      _authError = null;
                    });
                  }
                },
              ),
              if (_emailError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(_emailError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ),
              const SizedBox(height: 16),
              RideFlowTextField(
                controller: _passwordCtrl,
                label: 'Password',
                placeholder: 'Enter password',
                obscureText: _obscure,
                onChanged: (_) {
                  if (_passError != null || _authError != null) {
                    setState(() {
                      _passError = null;
                      _authError = null;
                    });
                  }
                },
                trailing: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, color: RideFlowColors.textMuted),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              if (_passError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(_passError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ),
              if (_authError != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RideFlowColors.dangerRedTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RideFlowColors.dangerRed),
                  ),
                  child: Text(_authError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
              const SizedBox(height: 22),
              RideFlowPrimaryButton(
                text: _loading ? 'Signing In...' : 'Sign In',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: (_loading || _biometricLoading) ? null : _signIn,
              ),
              const SizedBox(height: 10),
              RideFlowOutlinedButton(
                text: _biometricLoading
                    ? 'Verifying Fingerprint / PIN...'
                    : (hasQuickLogin && linkedUser != null
                        ? 'Fingerprint / Device PIN (${linkedUser.email.isNotEmpty ? linkedUser.email : linkedUser.phone})'
                        : 'Login with Fingerprint / Device PIN'),
                icon: Icons.fingerprint_rounded,
                textColor: RideFlowColors.deepNavy,
                onPressed: (_loading || _biometricLoading) ? null : _signInWithBiometrics,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => context.push('/forgot-password'),
                child: const Text('Forgot Password?', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('OR', style: TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SocialCircle(
                    label: 'OTP',
                    semanticsLabel: 'Login with Email OTP',
                    bg: RideFlowColors.royalBlue,
                    fg: Colors.white,
                    onTap: () => context.push('/otp'),
                  ),
                  const SizedBox(width: 20),
                  _SocialCircle(
                    label: 'G',
                    semanticsLabel: 'Sign in with Google',
                    bg: Colors.white,
                    fg: RideFlowColors.textPrimary,
                    bordered: true,
                    onTap: () async {
                      final ctrl = ref.read(rideFlowProvider);
                      await ctrl.signInWithGoogle(role: _selectedRole);
                      if (context.mounted) context.go(ctrl.routeForRole(_selectedRole));
                    },
                  ),
                  const SizedBox(width: 20),
                  _SocialCircle(
                    label: 'PIN',
                    semanticsLabel: 'Login with Device PIN or Fingerprint',
                    bg: RideFlowColors.midnightNavy,
                    fg: Colors.white,
                    onTap: _signInWithBiometrics,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text("Don't have an account? ", style: TextStyle(color: RideFlowColors.textSecondary)),
                  TextButton(
                    onPressed: () => context.push('/register'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Sign Up', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialCircle extends StatelessWidget {
  final String label;
  final String semanticsLabel;
  final Color bg;
  final Color fg;
  final bool bordered;
  final VoidCallback onTap;

  const _SocialCircle({
    required this.label,
    required this.semanticsLabel,
    required this.bg,
    required this.fg,
    this.bordered = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bg,
            border: bordered ? Border.all(color: RideFlowColors.border) : null,
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
      ),
    );
  }
}

/// Screen 06: Registration / Sign Up
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+91 ');
  final _cityCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pubIdCtrl = TextEditingController();
  final _dlCtrl = TextEditingController();
  final _aadhaarCtrl = TextEditingController();
  String? _dlFrontPath;
  String? _dlBackPath;
  String? _aadhaarFrontPath;
  String? _aadhaarBackPath;
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _passError;
  String? _pubIdError;
  String? _submitError;
  bool _isDuplicateError = false;
  bool _submitting = false;
  UserRole _selectedRole = UserRole.passenger;
  bool _agreed = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Registration / Sign Up', subtitle: 'Step 1', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Select Account Role', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: UserRole.values.map((role) {
                      final active = _selectedRole == role;
                      return ChoiceChip(
                        selected: active,
                        label: Text(role.label),
                        selectedColor: RideFlowColors.royalBlue,
                        labelStyle: TextStyle(
                          color: active ? Colors.white : RideFlowColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        onSelected: (_) => setState(() => _selectedRole = role),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  RideFlowTextField(
                    controller: _firstCtrl,
                    label: 'First Name',
                    placeholder: 'Aarav',
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                  ),
                  if (_nameError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(_nameError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  const SizedBox(height: 14),
                  RideFlowTextField(controller: _lastCtrl, label: 'Last Name', placeholder: 'Sharma'),
                  const SizedBox(height: 14),
                  RideFlowTextField(
                    controller: _emailCtrl,
                    label: 'Email ID * (Mandatory • OTP Verification)',
                    placeholder: 'aarav@example.com',
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) {
                      if (_emailError != null || _isDuplicateError) {
                        setState(() {
                          _emailError = null;
                          _isDuplicateError = false;
                        });
                      }
                    },
                  ),
                  if (_emailError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(_emailError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  const SizedBox(height: 14),
                  RideFlowTextField(
                    controller: _phoneCtrl,
                    label: 'Mobile Number * (Mandatory • 10-digit Indian)',
                    placeholder: '+91 98765 43210',
                    keyboardType: TextInputType.phone,
                    onChanged: (_) {
                      if (_phoneError != null || _isDuplicateError) {
                        setState(() {
                          _phoneError = null;
                          _isDuplicateError = false;
                        });
                      }
                    },
                  ),
                  if (_phoneError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(_phoneError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  const SizedBox(height: 14),
                  RideFlowTextField(controller: _cityCtrl, label: 'City', placeholder: 'Mumbai, MH'),
                  if (_selectedRole == UserRole.driver) ...[
                    const SizedBox(height: 14),
                    RideFlowTextField(
                      controller: _pubIdCtrl,
                      label: 'Publisher ID (Required for Drivers)',
                      placeholder: 'Enter Publisher ID (e.g., PUB-1001)',
                      leadingIcon: Icons.business_center_outlined,
                      onChanged: (_) {
                        if (_pubIdError != null) setState(() => _pubIdError = null);
                      },
                    ),
                    if (_pubIdError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(_pubIdError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    const SizedBox(height: 6),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Admin must approve your Driving Licence before you can go online. Only this Publisher can see and assign trips to you.',
                        style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 14),
                    RideFlowTextField(
                      controller: _dlCtrl,
                      label: 'Driving Licence Number',
                      placeholder: 'MH02 20250094812',
                      leadingIcon: Icons.badge_outlined,
                    ),
                    const SizedBox(height: 14),
                    RideFlowTextField(
                      controller: _aadhaarCtrl,
                      label: 'Aadhaar Number (12 Digits)',
                      placeholder: 'XXXX XXXX XXXX',
                      leadingIcon: Icons.credit_card_outlined,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 14),
                    DriverKycDocsUploader(
                      dlFrontPath: _dlFrontPath,
                      dlBackPath: _dlBackPath,
                      aadhaarFrontPath: _aadhaarFrontPath,
                      aadhaarBackPath: _aadhaarBackPath,
                      onDlFrontPicked: (p) => setState(() {
                        _dlFrontPath = p;
                        _pubIdError = null;
                      }),
                      onDlBackPicked: (p) => setState(() {
                        _dlBackPath = p;
                        _pubIdError = null;
                      }),
                      onAadhaarFrontPicked: (p) => setState(() {
                        _aadhaarFrontPath = p;
                        _pubIdError = null;
                      }),
                      onAadhaarBackPicked: (p) => setState(() {
                        _aadhaarBackPath = p;
                        _pubIdError = null;
                      }),
                    ),
                  ],
                  if (_selectedRole == UserRole.publisher) ...[
                    const SizedBox(height: 12),
                    const RideFlowCard(
                      color: RideFlowColors.softBlueTint,
                      borderColor: RideFlowColors.softBlueBorder,
                      padding: EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(Icons.badge_outlined, color: RideFlowColors.royalBlue, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'A unique Publisher ID (PUB-XXXX) will be generated for your fleet. Share it with your drivers so they can register under your account.',
                              style: TextStyle(fontSize: 11, color: RideFlowColors.royalBlueDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  RideFlowTextField(
                    controller: _passCtrl,
                    label: 'Password',
                    placeholder: 'Min 6 characters',
                    obscureText: true,
                    onChanged: (_) {
                      if (_passError != null) setState(() => _passError = null);
                    },
                  ),
                  if (_passError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(_passError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _agreed,
                    onChanged: (v) => setState(() => _agreed = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    activeColor: RideFlowColors.royalBlue,
                    title: const Text(
                      'I agree to RideFlow Terms of Service & Privacy Policy',
                      style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_submitError != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: RideFlowColors.dangerRedTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: RideFlowColors.dangerRed),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _submitError!,
                            style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          if (_isDuplicateError) ...[
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () => context.go('/login'),
                              child: const Text(
                                'Switch to Login ->',
                                style: TextStyle(
                                  color: RideFlowColors.royalBlue,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  RideFlowPrimaryButton(
                    text: _submitting ? 'Syncing to Google Drive...' : 'Sign Up',
                    style: RideFlowButtonStyle.royalBlue,
                    onPressed: _agreed && !_submitting
                        ? () async {
                            final ctrl = ref.read(rideFlowProvider);
                            final fullName = '${_firstCtrl.text.trim()} ${_lastCtrl.text.trim()}'.trim();
                            final nameErr = Validators.validateName(fullName, fieldLabel: 'First / Full name');
                            final emailErr = Validators.validateEmail(_emailCtrl.text);
                            final phoneErr = Validators.validateIndianMobile(_phoneCtrl.text);
                            final passErr = Validators.validatePassword(_passCtrl.text);

                            if (nameErr != null || emailErr != null || phoneErr != null || passErr != null) {
                              setState(() {
                                _nameError = nameErr;
                                _emailError = emailErr;
                                _phoneError = phoneErr;
                                _passError = passErr;
                                _submitError = null;
                                _isDuplicateError = false;
                              });
                              return;
                            }

                            if (_selectedRole == UserRole.driver) {
                              final pub = ctrl.findPublisherById(_pubIdCtrl.text);
                              if (pub == null) {
                                setState(() {
                                  _pubIdError = 'Invalid Publisher ID. Ask your Publisher for their unique Publisher ID.';
                                });
                                return;
                              }
                              final dlErr = Validators.validateIndianDrivingLicense(_dlCtrl.text);
                              if (dlErr != null) {
                                setState(() => _pubIdError = dlErr);
                                return;
                              }
                              final aadErr = Validators.validateIndianAadhaar(_aadhaarCtrl.text);
                              if (aadErr != null) {
                                setState(() => _pubIdError = aadErr);
                                return;
                              }
                              if ((_dlFrontPath ?? '').isEmpty ||
                                  (_dlBackPath ?? '').isEmpty ||
                                  (_aadhaarFrontPath ?? '').isEmpty ||
                                  (_aadhaarBackPath ?? '').isEmpty) {
                                setState(() {
                                  _pubIdError = 'Please upload all 4 KYC photos: Driving Licence (Front & Back) and Aadhaar Card (Front & Back).';
                                });
                                return;
                              }
                            }
                            setState(() {
                              _submitting = true;
                              _nameError = null;
                              _emailError = null;
                              _phoneError = null;
                              _passError = null;
                              _submitError = null;
                              _isDuplicateError = false;
                            });
                            try {
                              final normalizedEmail = Validators.normalizeEmail(_emailCtrl.text);
                              await ctrl.registerUser(
                                firstName: _firstCtrl.text.trim(),
                                lastName: _lastCtrl.text.trim(),
                                email: normalizedEmail,
                                phone: Validators.normalizeIndianMobile(_phoneCtrl.text)!,
                                city: _cityCtrl.text.trim(),
                                password: _passCtrl.text,
                                role: _selectedRole,
                                publisherId: _selectedRole == UserRole.driver ? _pubIdCtrl.text : null,
                                licenseNumber: _selectedRole == UserRole.driver ? _dlCtrl.text : null,
                                aadhaarNumber: _selectedRole == UserRole.driver ? _aadhaarCtrl.text : null,
                                dlFrontImage: _selectedRole == UserRole.driver ? _dlFrontPath : null,
                                dlBackImage: _selectedRole == UserRole.driver ? _dlBackPath : null,
                                aadhaarFrontImage: _selectedRole == UserRole.driver ? _aadhaarFrontPath : null,
                                aadhaarBackImage: _selectedRole == UserRole.driver ? _aadhaarBackPath : null,
                              );
                              // Dispatch 6-digit Email OTP from reneu.ev@gmail.com immediately after registration
                              final otpRes = await ctrl.sendEmailOtp(
                                email: normalizedEmail,
                                fullName: fullName,
                                purpose: 'verification',
                              );
                              if (!mounted) return;
                              setState(() => _submitting = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    otpRes.ok
                                        ? 'Account registered! 6-digit OTP sent from ${otpRes.from} to $normalizedEmail.'
                                        : 'Account registered, but OTP email failed: ${otpRes.error}',
                                  ),
                                  backgroundColor: otpRes.ok ? null : RideFlowColors.amber,
                                ),
                              );
                              context.push('/otp');
                            } on DuplicateEmailException catch (e) {
                              if (!mounted) return;
                              setState(() {
                                _submitting = false;
                                _emailError = e.message;
                                _submitError = e.message;
                                _isDuplicateError = true;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(e.message),
                                  backgroundColor: RideFlowColors.dangerRed,
                                  action: SnackBarAction(
                                    label: 'Log In',
                                    textColor: Colors.white,
                                    onPressed: () => context.go('/login'),
                                  ),
                                ),
                              );
                            } on DuplicatePhoneException catch (e) {
                              if (!mounted) return;
                              setState(() {
                                _submitting = false;
                                _phoneError = e.message;
                                _submitError = e.message;
                                _isDuplicateError = true;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(e.message),
                                  backgroundColor: RideFlowColors.dangerRed,
                                  action: SnackBarAction(
                                    label: 'Log In',
                                    textColor: Colors.white,
                                    onPressed: () => context.go('/login'),
                                  ),
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              final msg = e.toString().replaceFirst('Bad state: ', '');
                              setState(() {
                                _submitting = false;
                                _submitError = msg;
                                _isDuplicateError = false;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(msg), backgroundColor: RideFlowColors.dangerRed),
                              );
                            }
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 07: Forgot Password
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Forgot Password', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Enter your email address to reset your password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  const Text(
                    'We will send a 6-digit password recovery OTP from reneu.ev@gmail.com to your registered RideFlow email.',
                    style: TextStyle(color: RideFlowColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  RideFlowTextField(
                    controller: _emailCtrl,
                    label: 'Email',
                    placeholder: 'you@example.com',
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Back to Login', style: TextStyle(color: RideFlowColors.royalBlue)),
                    ),
                  ),
                  if (_sent) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: RideFlowColors.emeraldTint, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        '6-digit recovery OTP sent from reneu.ev@gmail.com to ${Validators.normalizeEmail(_emailCtrl.text)}! Please check your inbox.',
                        style: const TextStyle(color: Color(0xFF065F46)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: RideFlowPrimaryButton(
                text: _sending ? 'Sending OTP Email...' : 'Send Recovery OTP',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: _sending
                    ? null
                    : () async {
                        final emailErr = Validators.validateEmail(_emailCtrl.text);
                        if (emailErr != null) {
                          setState(() {
                            _error = emailErr;
                            _sent = false;
                          });
                          return;
                        }
                        setState(() {
                          _sending = true;
                          _error = null;
                          _sent = false;
                        });
                        final res = await ref.read(rideFlowProvider).sendPasswordReset(_emailCtrl.text);
                        if (!mounted) return;
                        setState(() {
                          _sending = false;
                          _sent = res.ok;
                          _error = res.ok ? null : (res.error ?? 'Could not send recovery email.');
                        });
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 08: Email OTP Verification (sent from reneu.ev@gmail.com)
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _otpCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  int _seconds = 30;
  bool _sending = false;
  bool _verifying = false;
  String? _statusMessage;
  String? _errorMessage;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final ctrl = ref.read(rideFlowProvider);
    final initialEmail = ctrl.emailForOtp.isNotEmpty ? ctrl.emailForOtp : ctrl.currentUser.email;
    _emailCtrl.text = initialEmail;
    _errorMessage = ctrl.lastOtpError;
    if (ctrl.emailOtpSent && initialEmail.isNotEmpty) {
      _statusMessage = '6-digit code sent from ${ctrl.otpSenderEmail} to $initialEmail';
      _startCountdown();
    } else {
      _seconds = 0;
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _seconds = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_seconds > 0 && mounted) {
        setState(() => _seconds--);
      } else {
        _timer?.cancel();
      }
    });
  }

  Future<void> _sendOrResendOtp() async {
    final ctrl = ref.read(rideFlowProvider);
    final targetEmail = _emailCtrl.text.trim().isNotEmpty
        ? _emailCtrl.text.trim()
        : (ctrl.emailForOtp.isNotEmpty ? ctrl.emailForOtp : ctrl.currentUser.email);

    final emailErr = Validators.validateEmail(targetEmail);
    if (emailErr != null) {
      setState(() {
        _errorMessage = emailErr;
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _sending = true;
      _errorMessage = null;
    });
    final res = await ctrl.sendEmailOtp(email: targetEmail, purpose: 'verification');
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (res.ok) {
        _statusMessage = '6-digit OTP sent from ${res.from} to ${res.email}';
        _errorMessage = null;
      } else {
        _errorMessage = res.error ?? 'Failed to send Email OTP.';
      }
    });
    if (res.ok) {
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification OTP sent from ${res.from} to ${res.email}')),
      );
    } else if (res.retryAfterSeconds != null && res.retryAfterSeconds! > 0) {
      _timer?.cancel();
      setState(() => _seconds = res.retryAfterSeconds!);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_seconds > 0 && mounted) {
          setState(() => _seconds--);
        } else {
          _timer?.cancel();
        }
      });
    }
  }

  Future<void> _verifyCode() async {
    final ctrl = ref.read(rideFlowProvider);
    final targetEmail = _emailCtrl.text.trim().isNotEmpty
        ? _emailCtrl.text.trim()
        : (ctrl.emailForOtp.isNotEmpty ? ctrl.emailForOtp : ctrl.currentUser.email);
    final cleanCode = _otpCtrl.text.replaceAll(RegExp(r'\s+'), '');

    if (cleanCode.length != 6) {
      setState(() => _errorMessage = 'Please enter the 6-digit verification code sent to your email.');
      return;
    }

    setState(() {
      _verifying = true;
      _errorMessage = null;
    });
    final res = await ctrl.verifyEmailOtp(cleanCode, email: targetEmail);
    if (!mounted) return;
    setState(() {
      _verifying = false;
      if (!res.ok || !res.verified) {
        _errorMessage = res.error ?? 'Incorrect or expired OTP. Please try again.';
      }
    });
    if (res.ok && res.verified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Email ${res.email} verified successfully!'),
          backgroundColor: RideFlowColors.emerald,
        ),
      );
      context.push('/phone-email-verification');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final activeEmail = _emailCtrl.text.trim().isNotEmpty
        ? Validators.normalizeEmail(_emailCtrl.text)
        : (ctrl.emailForOtp.isNotEmpty ? ctrl.emailForOtp : ctrl.currentUser.email);
    final code = _otpCtrl.text;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Email OTP Verification', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: RideFlowColors.softBlueTint,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: RideFlowColors.softBlueBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.mark_email_read_outlined, size: 15, color: RideFlowColors.royalBlue),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'From ${ctrl.otpSenderEmail}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Enter Verification Code', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    activeEmail.isNotEmpty
                        ? 'Enter the 6-digit OTP sent to $activeEmail'
                        : 'Enter your email address to receive a 6-digit verification code',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RideFlowColors.textSecondary),
                  ),
                  if (ctrl.emailForOtp.isEmpty && ctrl.currentUser.email.isEmpty) ...[
                    const SizedBox(height: 16),
                    RideFlowTextField(
                      controller: _emailCtrl,
                      label: 'Email ID',
                      placeholder: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        children: List.generate(6, (i) {
                          final char = i < code.length ? code[i] : '';
                          final focused = i == code.length.clamp(0, 5);
                          return Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              height: 54,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: focused ? RideFlowColors.softBlueTint : RideFlowColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: focused ? RideFlowColors.royalBlue : RideFlowColors.border,
                                  width: focused ? 2 : 1,
                                ),
                              ),
                              child: Text(char, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                            ),
                          );
                        }),
                      ),
                      Opacity(
                        opacity: 0.01,
                        child: TextField(
                          controller: _otpCtrl,
                          maxLength: 6,
                          keyboardType: TextInputType.number,
                          onChanged: (_) {
                            setState(() {
                              if (_errorMessage != null) _errorMessage = null;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  if (_statusMessage != null && _errorMessage == null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: RideFlowColors.emeraldTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _statusMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF065F46), fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: RideFlowColors.dangerRedTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: RideFlowColors.dangerRed),
                      ),
                      child: Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: (_seconds == 0 && !_sending) ? _sendOrResendOtp : null,
                    child: Text(
                      _sending
                          ? 'Sending OTP from ${ctrl.otpSenderEmail}...'
                          : (_seconds > 0
                              ? 'Resend Email OTP in ${_seconds}s'
                              : (ctrl.emailOtpSent ? 'Resend Email OTP' : 'Send Email OTP')),
                      style: TextStyle(
                        color: (_seconds == 0 && !_sending) ? RideFlowColors.royalBlue : RideFlowColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Mobile SMS OTP verification will be activated once SMS gateway details are configured.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: RideFlowPrimaryButton(
                text: _verifying ? 'Verifying OTP...' : 'Verify Email OTP',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: _verifying ? null : _verifyCode,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 09: ID Verification (Dark camera viewfinder overlay matching Atlas Screen 09)
class IdVerificationScreen extends ConsumerStatefulWidget {
  const IdVerificationScreen({super.key});

  @override
  ConsumerState<IdVerificationScreen> createState() => _IdVerificationScreenState();
}

class _IdVerificationScreenState extends ConsumerState<IdVerificationScreen> {
  String _docType = 'AADHAAR / ID';
  bool _flash = false;

  Future<void> _capture() async {
    await ref.read(rideFlowProvider).submitIdVerification(_docType);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1F242D),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => context.pop()),
                  const Text('ID Verification', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                  TextButton(
                    onPressed: _capture,
                    child: const Text('Done', style: TextStyle(color: RideFlowColors.skyAccent, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        height: 210,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            children: [
                              Container(
                                width: 68,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: RideFlowColors.deepNavy.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.person, size: 42, color: RideFlowColors.deepNavy),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_docType, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                                    const SizedBox(height: 10),
                                    Container(height: 10, width: double.infinity, color: const Color(0xFFCBD5E1)),
                                    const SizedBox(height: 8),
                                    Container(height: 10, width: 120, color: const Color(0xFFCBD5E1)),
                                    const SizedBox(height: 8),
                                    Container(height: 10, width: 84, color: const Color(0xFFCBD5E1)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Align your Aadhaar, Passport, or Driving Licence inside the white frame',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              color: const Color(0xFF111827),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: ['AADHAAR / ID', 'DRIVING LICENCE', 'PASSPORT'].map((mode) {
                      final active = _docType == mode;
                      return GestureDetector(
                        onTap: () => setState(() => _docType = mode),
                        child: Text(
                          mode,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? RideFlowColors.amber : Colors.white60,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(icon: const Icon(Icons.photo_library_outlined, color: Colors.white), onPressed: _capture),
                      GestureDetector(
                        onTap: _capture,
                        child: Container(
                          width: 72,
                          height: 72,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                          child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                        ),
                      ),
                      IconButton(
                        icon: Icon(_flash ? Icons.flash_on : Icons.flash_off, color: _flash ? RideFlowColors.amber : Colors.white),
                        onPressed: () => setState(() => _flash = !_flash),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 10: Phone & Email Verification
class PhoneEmailVerificationScreen extends ConsumerWidget {
  const PhoneEmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(rideFlowProvider).currentUser;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Phone & Email Verification', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'Verify your phone number and email address to unlock instant booking and driver publishing.',
                    style: TextStyle(color: RideFlowColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  _VerifyRow(
                    icon: Icons.email_outlined,
                    title: 'Email Verification',
                    subtitle: user.email.isNotEmpty ? user.email : 'Verified via OTP from reneu.ev@gmail.com',
                    verified: user.verification.emailVerified,
                    statusLabel: user.verification.emailVerified ? 'Verified' : 'Verify via OTP',
                    onTap: user.verification.emailVerified ? null : () => context.push('/otp'),
                  ),
                  const SizedBox(height: 12),
                  _VerifyRow(
                    icon: Icons.phone_android_rounded,
                    title: 'Mobile Number Verification',
                    subtitle: user.phone.isNotEmpty ? '${user.phone} • SMS OTP coming soon' : 'SMS OTP coming soon',
                    verified: user.verification.phoneVerified,
                    statusLabel: user.verification.phoneVerified ? 'Verified' : 'Coming Soon',
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: RideFlowPrimaryButton(
                text: 'Continue',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: () {
                  final ctrl = ref.read(rideFlowProvider);
                  ctrl.confirmPhoneAndEmailVerification();
                  context.go(ctrl.routeForRole(ctrl.activeRole));
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerifyRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool verified;
  final String? statusLabel;
  final VoidCallback? onTap;

  const _VerifyRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.verified,
    this.statusLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: RideFlowCard(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: RideFlowColors.softBlueTint, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: RideFlowColors.royalBlue),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                  if (statusLabel != null && !verified) ...[
                    const SizedBox(height: 4),
                    Text(
                      statusLabel!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: onTap != null ? RideFlowColors.royalBlue : RideFlowColors.amber,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(shape: BoxShape.circle, color: verified ? RideFlowColors.emerald : RideFlowColors.border),
              child: Icon(verified ? Icons.check : Icons.schedule, color: Colors.white, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}
