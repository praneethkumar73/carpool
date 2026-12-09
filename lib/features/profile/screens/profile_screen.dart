import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/user_profile.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploading = false;

  Future<void> _pickAndUploadAvatar(String uid) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final url = await ref.read(storageServiceProvider).uploadProfilePhoto(
            uid: uid,
            file: File(picked.path),
          );
      await ref.read(authRepositoryProvider).updateProfileFields(uid, {'photoUrl': url});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated!')),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _uploadKycDocument({
    required String uid,
    required String docType,
    required String title,
  }) async {
    final docNumCtrl = TextEditingController();
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Submit $title'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Your document is encrypted and stored in a private Firebase Storage bucket accessible only to RideFlow compliance reviewers.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: docNumCtrl,
              decoration: const InputDecoration(
                labelText: 'Last 4 digits / Document ID',
                hintText: 'e.g. XXXX-4821',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Upload & Submit')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _uploading = true);
    try {
      final storagePath = await ref.read(storageServiceProvider).uploadVerificationDocument(
            uid: uid,
            docType: docType,
            file: File(picked.path),
          );
      await ref.read(authRepositoryProvider).submitVerificationDocument(
            docType: docType,
            storagePath: storagePath,
            documentNumberMasked: docNumCtrl.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$title submitted for verification!'),
          backgroundColor: AppColors.tealAccent,
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _editPersonalInfo(UserProfile profile) async {
    final nameCtrl = TextEditingController(text: profile.fullName);
    final bioCtrl = TextEditingController(text: profile.aboutMe);
    final langCtrl = TextEditingController(text: profile.languages.join(', '));
    String? gender = profile.gender;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: gender,
                decoration: const InputDecoration(labelText: 'Gender (optional)'),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (v) => gender = v,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: langCtrl,
                decoration: const InputDecoration(
                  labelText: 'Languages Spoken',
                  hintText: 'English, Hindi, Kannada, Telugu',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'About Me'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (saved == true) {
      final langs = langCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      await ref.read(authRepositoryProvider).updateProfileFields(profile.uid, {
        'fullName': nameCtrl.text.trim(),
        'aboutMe': bioCtrl.text.trim(),
        'gender': gender,
        'languages': langs,
      });
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete RideFlow Account?'),
        content: const Text(
          'This permanently deletes your login credentials and personal profile. Completed financial invoices are retained strictly for statutory Indian tax compliance.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(authRepositoryProvider).deleteAccount();
      if (mounted) context.go('/login');
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = ref.watch(firebaseAuthStateProvider).valueOrNull;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final vehiclesAsync = ref.watch(userVehiclesProvider);

    if (authUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: AppEmptyState(
          icon: Icons.person_outline,
          title: 'Welcome to RideFlow',
          subtitle: 'Create an account or sign in to verify your profile, manage vehicles, and book rides.',
          actionLabel: 'Sign In / Register',
          onAction: () => context.push('/login'),
        ),
      );
    }

    return profileAsync.when(
      loading: () => const Scaffold(body: AppLoadingView()),
      error: (e, _) => Scaffold(body: AppErrorState(message: e.toString())),
      data: (profile) {
        if (profile == null) {
          return const Scaffold(body: AppLoadingView(message: 'Setting up profile...'));
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Profile & Trust'),
            actions: [
              IconButton(
                tooltip: 'Emergency 112',
                icon: const Icon(Icons.sos, color: AppColors.error),
                onPressed: () => launchUrl(Uri.parse('tel:${AppConstants.emergencyHelpline}')),
              ),
              IconButton(
                tooltip: 'Edit Profile',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _editPersonalInfo(profile),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_uploading) const LinearProgressIndicator(),
              // Profile Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _pickAndUploadAvatar(profile.uid),
                            child: Stack(
                              children: [
                                CircleAvatar(
                                  radius: 34,
                                  backgroundColor: AppColors.navyPrimary,
                                  backgroundImage: profile.photoUrl != null
                                      ? NetworkImage(profile.photoUrl!)
                                      : null,
                                  child: profile.photoUrl == null
                                      ? Text(
                                          Formatters.initials(profile.fullName),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        )
                                      : null,
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: AppColors.tealAccent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        profile.fullName,
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    if (profile.isVerifiedBadgeEligible) ...[
                                      const SizedBox(width: 6),
                                      const VerifiedBadge(),
                                    ],
                                  ],
                                ),
                                Text(profile.email, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                                Text(
                                  profile.phone.isEmpty ? 'Phone not added' : profile.phone,
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (profile.aboutMe.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(profile.aboutMe, style: const TextStyle(color: AppColors.textSecondary)),
                        ),
                      ],
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _StatTile(
                            label: 'Driver Rating',
                            value: profile.driverRating > 0
                                ? '${profile.driverRating.toStringAsFixed(1)} ★'
                                : 'New',
                          ),
                          _StatTile(
                            label: 'Passenger Rating',
                            value: profile.passengerRating > 0
                                ? '${profile.passengerRating.toStringAsFixed(1)} ★'
                                : 'New',
                          ),
                          _StatTile(
                            label: 'Completed Trips',
                            value: '${profile.totalCompletedRides}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Trust & KYC Verification Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Identity & Driver Verification',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          profile.phoneVerified ? Icons.check_circle : Icons.phone_android,
                          color: profile.phoneVerified ? AppColors.success : AppColors.warning,
                        ),
                        title: const Text('Mobile Number (OTP)'),
                        subtitle: Text(profile.phoneVerified ? 'Verified' : 'Tap to verify +91 number'),
                        trailing: profile.phoneVerified
                            ? null
                            : TextButton(
                                onPressed: () => context.push(
                                  '/verify-phone?phone=${Uri.encodeComponent(profile.phone)}',
                                ),
                                child: const Text('Verify'),
                              ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          profile.emailVerified ? Icons.check_circle : Icons.mark_email_unread_outlined,
                          color: profile.emailVerified ? AppColors.success : AppColors.warning,
                        ),
                        title: const Text('Email Address'),
                        subtitle: Text(profile.emailVerified ? 'Verified' : 'Check inbox or resend link'),
                        trailing: profile.emailVerified
                            ? null
                            : TextButton(
                                onPressed: () async {
                                  final ok = await ref
                                      .read(authRepositoryProvider)
                                      .refreshEmailVerificationStatus();
                                  if (!ok) {
                                    await ref.read(authRepositoryProvider).sendEmailVerification();
                                  }
                                },
                                child: const Text('Verify'),
                              ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          profile.idVerificationStatus == VerificationState.verified
                              ? Icons.verified_user
                              : Icons.badge_outlined,
                          color: profile.idVerificationStatus == VerificationState.verified
                              ? AppColors.success
                              : AppColors.navyPrimary,
                        ),
                        title: const Text('Government ID (Aadhaar / PAN / Passport)'),
                        subtitle: Text('Status: ${profile.idVerificationStatus.name.toUpperCase()}'),
                        trailing: TextButton(
                          onPressed: () => _uploadKycDocument(
                            uid: profile.uid,
                            docType: 'government_id',
                            title: 'Government ID',
                          ),
                          child: const Text('Upload'),
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          profile.licenseVerificationStatus == VerificationState.verified
                              ? Icons.verified
                              : Icons.drive_eta_outlined,
                          color: profile.licenseVerificationStatus == VerificationState.verified
                              ? AppColors.success
                              : AppColors.navyPrimary,
                        ),
                        title: const Text('Indian Driving Licence (DL)'),
                        subtitle: Text('Status: ${profile.licenseVerificationStatus.name.toUpperCase()}'),
                        trailing: TextButton(
                          onPressed: () => _uploadKycDocument(
                            uid: profile.uid,
                            docType: 'driving_licence',
                            title: 'Driving Licence',
                          ),
                          child: const Text('Upload'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Registered Vehicles
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('My Vehicles', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      vehiclesAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('Error: $e'),
                        data: (vehicles) {
                          if (vehicles.isEmpty) {
                            return const Text(
                              'No vehicles registered yet. Add one when publishing your first ride.',
                              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                            );
                          }
                          return Column(
                            children: vehicles
                                .map((v) => ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(Icons.directions_car),
                                      title: Text(v.displayName),
                                      subtitle: Text(v.registrationNumber),
                                    ))
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Settings, Support & Account Actions
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.notifications_outlined),
                      title: const Text('Notifications & Ride Alerts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/notifications'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.support_agent_outlined),
                      title: const Text('Help Centre & Support Tickets'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/support'),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.location_searching),
                      title: const Text('Share Live GPS During Active Trips'),
                      value: profile.privacyPrefs['shareLiveLocationOnTrip'] ?? true,
                      onChanged: (v) {
                        final updated = Map<String, bool>.from(profile.privacyPrefs)
                          ..['shareLiveLocationOnTrip'] = v;
                        ref.read(authRepositoryProvider).updateProfileFields(
                          profile.uid,
                          {'privacyPrefs': updated},
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout, color: AppColors.navyPrimary),
                      title: const Text('Sign Out'),
                      onTap: () async {
                        await ref.read(authRepositoryProvider).signOut();
                        if (context.mounted) context.go('/login');
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.delete_forever, color: AppColors.error),
                      title: const Text(
                        'Delete Account',
                        style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                      ),
                      onTap: _confirmDeleteAccount,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ],
    );
  }
}
