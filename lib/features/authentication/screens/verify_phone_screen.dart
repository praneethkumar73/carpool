import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/validators.dart';
import '../providers/auth_providers.dart';

class VerifyPhoneScreen extends ConsumerStatefulWidget {
  const VerifyPhoneScreen({super.key, this.initialPhone = ''});
  final String initialPhone;

  @override
  ConsumerState<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends ConsumerState<VerifyPhoneScreen> {
  late final TextEditingController _phoneController;
  final _otpController = TextEditingController();
  String? _verificationId;
  int? _resendToken;
  bool _sending = false;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.initialPhone);
    if (widget.initialPhone.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sendOtp());
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final err = Validators.indianPhone(_phoneController.text);
    if (err != null) {
      _showSnack(err, isError: true);
      return;
    }
    final normalized = Validators.normalizeIndianPhone(_phoneController.text);
    setState(() => _sending = true);

    await ref.read(authRepositoryProvider).startPhoneVerification(
          phoneNumber: normalized,
          forceResendingToken: _resendToken,
          onCodeSent: (verificationId, resendToken) {
            if (!mounted) return;
            setState(() {
              _verificationId = verificationId;
              _resendToken = resendToken;
              _sending = false;
            });
            _showSnack('OTP sent to $normalized');
          },
          onAutoVerified: (cred) async {
            if (!mounted) return;
            setState(() => _sending = false);
            _showSnack('Phone verified automatically!');
            context.go('/');
          },
          onFailed: (failure) {
            if (!mounted) return;
            setState(() => _sending = false);
            _showSnack(failure.message, isError: true);
          },
        );
  }

  Future<void> _verifyOtp() async {
    if (_verificationId == null || _otpController.text.trim().length < 6) {
      _showSnack('Enter the 6-digit OTP sent to your phone.', isError: true);
      return;
    }
    setState(() => _verifying = true);
    try {
      final normalized = Validators.normalizeIndianPhone(_phoneController.text);
      await ref.read(authRepositoryProvider).linkOrVerifyPhoneOtp(
            verificationId: _verificationId!,
            smsCode: _otpController.text,
            normalizedPhone: normalized,
          );
      if (!mounted) return;
      _showSnack('Mobile number verified successfully!');
      context.go('/');
    } on AppFailure catch (e) {
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : AppColors.tealAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phone Verification'),
        actions: [
          TextButton(
            onPressed: () => context.go('/'),
            child: const Text('Later'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Verify your mobile number',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'A verified Indian phone number builds trust and is required before publishing rides or booking seats.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Indian Mobile Number',
                hintText: '+91 9876543210',
                prefixIcon: Icon(Icons.phone_android),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _sending ? null : _sendOtp,
              child: Text(_sending
                  ? 'Sending OTP...'
                  : (_verificationId == null ? 'Send 6-Digit OTP' : 'Resend OTP')),
            ),
            if (_verificationId != null) ...[
              const SizedBox(height: 24),
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Enter 6-Digit OTP',
                  prefixIcon: Icon(Icons.sms_outlined),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _verifying ? null : _verifyOtp,
                child: Text(_verifying ? 'Verifying...' : 'Verify OTP & Continue'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
