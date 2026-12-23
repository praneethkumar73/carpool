import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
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
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      final ctrl = ref.read(rideFlowProvider);
      if (ctrl.isAuthenticated) {
        context.go(ctrl.routeForRole(ctrl.activeRole));
      } else if (ctrl.hasCompletedOnboarding) {
        context.go('/login');
      } else {
        context.go('/onboarding');
      }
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
  String? _authError;

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _authError = null;
    });
    final ctrl = ref.read(rideFlowProvider);
    try {
      await ctrl.signInWithEmail(_emailCtrl.text, _passwordCtrl.text, role: _selectedRole);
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

  @override
  Widget build(BuildContext context) {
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
                label: 'Email',
                placeholder: 'you@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              RideFlowTextField(
                controller: _passwordCtrl,
                label: 'Password / Phone',
                placeholder: 'Enter password',
                obscureText: _obscure,
                trailing: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, color: RideFlowColors.textMuted),
                  onPressed: () => setState(() => _obscure = !_obscure),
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
                onPressed: _loading ? null : _signIn,
              ),
              const SizedBox(height: 12),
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
                    bg: RideFlowColors.royalBlue,
                    fg: Colors.white,
                    onTap: () => context.push('/otp'),
                  ),
                  const SizedBox(width: 20),
                  _SocialCircle(
                    label: 'G',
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
                    label: 'ID',
                    bg: RideFlowColors.midnightNavy,
                    fg: Colors.white,
                    onTap: () async {
                      final ctrl = ref.read(rideFlowProvider);
                      await ctrl.signInWithGoogle(role: _selectedRole);
                      if (context.mounted) context.go(ctrl.routeForRole(_selectedRole));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text("Don't have an account? ", style: TextStyle(color: RideFlowColors.textSecondary)),
                  GestureDetector(
                    onTap: () => context.push('/register'),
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
  final Color bg;
  final Color fg;
  final bool bordered;
  final VoidCallback onTap;

  const _SocialCircle({required this.label, required this.bg, required this.fg, this.bordered = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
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
  String? _pubIdError;
  String? _submitError;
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
                  RideFlowTextField(controller: _firstCtrl, label: 'First Name', placeholder: 'Aarav'),
                  const SizedBox(height: 14),
                  RideFlowTextField(controller: _lastCtrl, label: 'Last Name', placeholder: 'Sharma'),
                  const SizedBox(height: 14),
                  RideFlowTextField(controller: _emailCtrl, label: 'Email', placeholder: 'aarav@example.com', keyboardType: TextInputType.emailAddress),
                  const SizedBox(height: 14),
                  RideFlowTextField(controller: _phoneCtrl, label: 'Mobile Number', placeholder: '+91 98765 43210', keyboardType: TextInputType.phone),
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
                  RideFlowTextField(controller: _passCtrl, label: 'Password', placeholder: 'Min 8 characters', obscureText: true),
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
                      child: Text(
                        _submitError!,
                        style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  RideFlowPrimaryButton(
                    text: _submitting ? 'Syncing to Google Drive...' : 'Sign Up',
                    style: RideFlowButtonStyle.royalBlue,
                    onPressed: _agreed && !_submitting
                        ? () async {
                            final ctrl = ref.read(rideFlowProvider);
                            if (_firstCtrl.text.trim().isEmpty || _emailCtrl.text.trim().isEmpty) {
                              setState(() => _submitError = 'Please enter your First Name and Email.');
                              return;
                            }
                            if (_passCtrl.text.trim().length < 6) {
                              setState(() => _submitError = 'Password must be at least 6 characters.');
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
                              _submitError = null;
                            });
                            try {
                              await ctrl.registerUser(
                                firstName: _firstCtrl.text,
                                lastName: _lastCtrl.text,
                                email: _emailCtrl.text,
                                phone: _phoneCtrl.text,
                                city: _cityCtrl.text,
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
                              if (!mounted) return;
                              setState(() => _submitting = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Account registered & synced to encrypted rideflow.rfdb!')),
                              );
                              context.push('/otp');
                            } catch (e) {
                              if (!mounted) return;
                              final msg = e.toString().replaceFirst('Bad state: ', '');
                              setState(() {
                                _submitting = false;
                                _submitError = msg;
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
  bool _sent = false;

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
                    'We will send a secure password recovery link to your registered RideFlow email.',
                    style: TextStyle(color: RideFlowColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  RideFlowTextField(controller: _emailCtrl, label: 'Email', placeholder: 'you@example.com', keyboardType: TextInputType.emailAddress),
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
                      child: const Text('Password reset link sent! Please check your inbox.', style: TextStyle(color: Color(0xFF065F46))),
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
                text: 'Submit',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: () async {
                  await ref.read(rideFlowProvider).sendPasswordReset(_emailCtrl.text);
                  setState(() => _sent = true);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 08: OTP Verification
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _otpCtrl = TextEditingController();
  int _seconds = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_seconds > 0 && mounted) setState(() => _seconds--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(rideFlowProvider).phoneForOtp;
    final code = _otpCtrl.text;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'OTP Verification', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  const Text('Enter Verification Code', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Enter the 6-digit code sent to $phone', textAlign: TextAlign.center, style: const TextStyle(color: RideFlowColors.textSecondary)),
                  const SizedBox(height: 28),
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
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: _seconds == 0 ? () => setState(() => _seconds = 30) : null,
                    child: Text(
                      _seconds > 0 ? 'Resend Code in ${_seconds}s' : 'Resend Code',
                      style: TextStyle(color: _seconds == 0 ? RideFlowColors.royalBlue : RideFlowColors.textMuted),
                    ),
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
                text: 'Next',
                style: RideFlowButtonStyle.royalBlue,
                onPressed: () async {
                  final ok = await ref.read(rideFlowProvider).verifyOtp(_otpCtrl.text);
                  if (ok && context.mounted) context.push('/phone-email-verification');
                },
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
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'Verify your phone number and email address to unlock instant booking and driver publishing.',
                    style: TextStyle(color: RideFlowColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  _VerifyRow(
                    icon: Icons.phone_android_rounded,
                    title: 'Phone Verification',
                    subtitle: user.phone,
                    verified: user.verification.phoneVerified,
                  ),
                  const SizedBox(height: 12),
                  _VerifyRow(
                    icon: Icons.email_outlined,
                    title: 'Email Verification',
                    subtitle: user.email,
                    verified: user.verification.emailVerified,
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

  const _VerifyRow({required this.icon, required this.title, required this.subtitle, required this.verified});

  @override
  Widget build(BuildContext context) {
    return RideFlowCard(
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
              ],
            ),
          ),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(shape: BoxShape.circle, color: verified ? RideFlowColors.emerald : RideFlowColors.border),
            child: const Icon(Icons.check, color: Colors.white, size: 16),
          ),
        ],
      ),
    );
  }
}
