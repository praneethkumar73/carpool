import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/data/indian_car_catalog.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../utils/validators.dart';
import '../search/search_screens_part1.dart';

/// Screen 54: User Profile
class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final user = ctrl.currentUser;

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      bottomNavigationBar: RideFlowBottomBar(
        selectedTab: RideFlowTab.profile,
        useNavyFab: true,
        showPublishFab: ctrl.activeRole == UserRole.publisher,
        onSelectTab: (tab) => handleBottomTabNav(context, tab, activeRole: ctrl.activeRole),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            color: RideFlowColors.surface,
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              children: [
                Container(
                  height: MediaQuery.of(context).padding.top + 74,
                  width: double.infinity,
                  color: RideFlowColors.softBlueTint,
                ),
                Transform.translate(
                  offset: const Offset(0, -42),
                  child: Column(
                    children: [
                      UserAvatarBadge(initials: user.initials, size: 86, isVerified: user.verification.isFullyVerified),
                      const SizedBox(height: 10),
                      Text(user.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(user.handle, style: const TextStyle(fontSize: 12, color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(child: _StatCol('${user.ridesTaken}', 'Rides Taken')),
                      Expanded(child: _StatCol('${user.ridesPublished}', 'Published')),
                      Expanded(child: _StatCol('${user.rating} ★', 'Rating')),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _MenuTile(Icons.confirmation_number_outlined, 'My Trips & Boarding OTP', 'Upcoming, Completed & Cancelled trips', () => context.push('/passenger-trips')),
                _MenuTile(Icons.directions_car_filled_outlined, 'Driver Portal (Shift & OTP)', 'DL status, shift toggle & boarding check-in', () async {
                  await ref.read(rideFlowProvider).switchRole(UserRole.driver);
                  if (context.mounted) context.go('/driver-portal');
                }),
                _MenuTile(Icons.business_center_outlined, 'Publisher Dashboard & ₹ Ledger', 'Fleet, trip publishing & INR payouts', () async {
                  await ref.read(rideFlowProvider).switchRole(UserRole.publisher);
                  if (context.mounted) context.go('/driver-dashboard');
                }),
                _MenuTile(Icons.admin_panel_settings_outlined, 'Admin Operations & KYC Console', 'Approve Drivers/Vehicles, SOS & Rules', () async {
                  await ref.read(rideFlowProvider).switchRole(UserRole.admin);
                  if (context.mounted) context.go('/admin');
                }),
                _MenuTile(Icons.edit_outlined, 'Edit Profile', 'Photo, bio & preferences', () => context.push('/edit-profile')),
                _MenuTile(Icons.verified_user_outlined, 'Verification Centre', 'Aadhaar, licence, phone & email', () => context.push('/verification-centre')),
                _MenuTile(Icons.directions_car_outlined, 'Vehicle Compliance & Fleet', 'RC, Insurance, PUC & approval status', () => context.push('/vehicles')),
                _MenuTile(Icons.receipt_long_outlined, 'Transaction History', 'INR payments & refund receipts', () => context.push('/transactions')),
                _MenuTile(Icons.star_outline_rounded, 'Ratings & Reviews', 'Feedback from co-travelers', () => context.push('/ratings')),
                _MenuTile(Icons.notifications_active_outlined, 'Ride Alerts', 'Route watch & ₹ price alerts', () => context.push('/ride-alerts')),
                _MenuTile(Icons.shield_outlined, 'Safety Centre', 'Emergency contacts, 112/108 SOS & reports', () => context.push('/safety')),
                _MenuTile(Icons.help_outline_rounded, 'Help Centre & FAQ', 'Policies & customer support', () => context.push('/help')),
                _MenuTile(Icons.settings_outlined, 'Settings', 'Notifications, privacy & account', () => context.push('/settings')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final String value;
  final String label;
  const _StatCol(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _MenuTile(this.icon, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RideFlowCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: RideFlowColors.softBlueTint, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: RideFlowColors.royalBlue, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Screen 55: Edit Profile
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _cityCtrl;
  late bool _music;
  late bool _pets;
  bool _photoUploaded = false;
  String? _pickedPhotoPath;
  bool _saving = false;
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _saveError;

  static final ImagePicker _photoPicker = ImagePicker();

  /// SRC-046: Opens a real Camera/Gallery picker and only marks photo uploaded when an image file is selected.
  Future<void> _pickProfilePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Update Profile Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: RideFlowColors.softBlueTint,
                  child: Icon(Icons.camera_alt_outlined, color: RideFlowColors.royalBlue),
                ),
                title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: RideFlowColors.emeraldTint,
                  child: Icon(Icons.photo_library_outlined, color: RideFlowColors.emerald),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final XFile? picked = await _photoPicker.pickImage(source: source, imageQuality: 80, maxWidth: 800);
      if (picked != null && picked.path.trim().isNotEmpty && mounted) {
        setState(() {
          _pickedPhotoPath = picked.path;
          _photoUploaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access Camera/Gallery. Please check permissions.')),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final u = ref.read(rideFlowProvider).currentUser;
    _firstCtrl = TextEditingController(text: u.firstName);
    _lastCtrl = TextEditingController(text: u.lastName);
    _bioCtrl = TextEditingController(text: u.bio);
    _emailCtrl = TextEditingController(text: u.email);
    _phoneCtrl = TextEditingController(text: u.phone);
    _cityCtrl = TextEditingController(text: u.city);
    _music = u.preferences.music;
    _pets = u.preferences.petsAllowed;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final u = ctrl.currentUser;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Edit Profile', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          UserAvatarBadge(initials: u.initials, size: 82),
                          GestureDetector(
                            onTap: _pickProfilePhoto,
                            child: const CircleAvatar(
                              radius: 15,
                              backgroundColor: RideFlowColors.royalBlue,
                              child: Icon(Icons.camera_alt, color: Colors.white, size: 15),
                            ),
                          ),
                        ],
                      ),
                      if (_photoUploaded)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text('Profile photo updated', style: TextStyle(fontSize: 12, color: RideFlowColors.emerald)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                RideFlowTextField(
                  controller: _firstCtrl,
                  label: 'First Name',
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                ),
                if (_nameError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_nameError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _lastCtrl, label: 'Last Name'),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _bioCtrl, label: 'Bio', maxLines: 3),
                const SizedBox(height: 12),
                RideFlowTextField(
                  controller: _emailCtrl,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  onChanged: (_) {
                    if (_emailError != null) setState(() => _emailError = null);
                  },
                ),
                if (_emailError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_emailError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 12),
                RideFlowTextField(
                  controller: _phoneCtrl,
                  label: 'Phone (10-digit Indian)',
                  keyboardType: TextInputType.phone,
                  onChanged: (_) {
                    if (_phoneError != null) setState(() => _phoneError = null);
                  },
                ),
                if (_phoneError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_phoneError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _cityCtrl, label: 'City'),
                const SizedBox(height: 16),
                const Text('Preferences', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                RideFlowCard(
                  child: Column(
                    children: [
                      SwitchListTile(value: _music, onChanged: (v) => setState(() => _music = v), contentPadding: EdgeInsets.zero, title: const Text('Music Onboard')),
                      const Divider(),
                      SwitchListTile(value: _pets, onChanged: (v) => setState(() => _pets = v), contentPadding: EdgeInsets.zero, title: const Text('Pets Welcome')),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_saveError != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: RideFlowColors.dangerRedTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: RideFlowColors.dangerRed),
                      ),
                      child: Text(_saveError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  RideFlowPrimaryButton(
                    text: _saving ? 'Saving...' : 'Save',
                    style: RideFlowButtonStyle.deepNavy,
                    onPressed: _saving
                        ? null
                        : () async {
                            final fullName = '${_firstCtrl.text.trim()} ${_lastCtrl.text.trim()}'.trim();
                            final nameErr = Validators.validateName(fullName, fieldLabel: 'Full name');
                            final emailErr = Validators.validateEmail(_emailCtrl.text);
                            final phoneErr = Validators.validateIndianMobile(_phoneCtrl.text);
                            if (nameErr != null || emailErr != null || phoneErr != null) {
                              setState(() {
                                _nameError = nameErr;
                                _emailError = emailErr;
                                _phoneError = phoneErr;
                                _saveError = null;
                              });
                              return;
                            }
                            setState(() {
                              _saving = true;
                              _saveError = null;
                            });
                            try {
                              await ctrl.updateProfile(u.copyWith(
                                firstName: _firstCtrl.text.trim(),
                                lastName: _lastCtrl.text.trim(),
                                bio: _bioCtrl.text.trim(),
                                email: Validators.normalizeEmail(_emailCtrl.text),
                                phone: Validators.normalizeIndianMobile(_phoneCtrl.text)!,
                                city: _cityCtrl.text.trim(),
                                photoUrl: _pickedPhotoPath ?? u.photoUrl,
                                preferences: u.preferences.copyWith(music: _music, petsAllowed: _pets),
                              ));
                              if (context.mounted) safePopOrGo(context, fallback: '/profile');
                            } on DuplicateEmailException catch (e) {
                              if (!mounted) return;
                              setState(() {
                                _saving = false;
                                _emailError = e.message;
                                _saveError = e.message;
                              });
                            } on DuplicatePhoneException catch (e) {
                              if (!mounted) return;
                              setState(() {
                                _saving = false;
                                _phoneError = e.message;
                                _saveError = e.message;
                              });
                            } catch (e) {
                              if (!mounted) return;
                              setState(() {
                                _saving = false;
                                _saveError = e.toString();
                              });
                            }
                          },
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

/// Screen 56: Verification Centre
class VerificationCentreScreen extends ConsumerWidget {
  const VerificationCentreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(rideFlowProvider).currentUser;
    final ver = user.verification;

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Verification Centre', onBack: () => context.pop()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _VerCard(Icons.badge_outlined, 'Government ID (Aadhaar / PAN)', 'Verify your government photo ID', ver.governmentIdStatus == VerificationStatus.verified, () => context.push('/id-verification')),
          _VerCard(Icons.drive_eta_outlined, 'Driving License', 'Required to publish intercity rides', ver.driverLicenseStatus == VerificationStatus.verified, () => context.push('/id-verification')),
          _VerCard(Icons.phone_android_rounded, 'Phone', user.phone, ver.phoneVerified, () => context.push('/phone-email-verification')),
          _VerCard(Icons.email_outlined, 'Email', user.email, ver.emailVerified, () => context.push(ver.emailVerified ? '/phone-email-verification' : '/otp')),
          _VerCard(Icons.face_retouching_natural, 'Selfie Liveness Check', 'Quick facial match with your ID', ver.selfieStatus == VerificationStatus.verified, () => context.push('/id-verification')),
        ],
      ),
    );
  }
}

class _VerCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool verified;
  final VoidCallback onTap;

  const _VerCard(this.icon, this.title, this.subtitle, this.verified, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: RideFlowCard(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: RideFlowColors.softBlueTint, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: RideFlowColors.royalBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                ],
              ),
            ),
            StatusPill(
              text: verified ? 'Verified' : 'Verify',
              backgroundColor: verified ? RideFlowColors.emeraldTint : RideFlowColors.amberTint,
              textColor: verified ? RideFlowColors.emerald : RideFlowColors.amber,
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 57: Vehicle Management
class VehicleManagementScreen extends ConsumerStatefulWidget {
  const VehicleManagementScreen({super.key});

  @override
  ConsumerState<VehicleManagementScreen> createState() => _VehicleManagementScreenState();
}

class _VehicleManagementScreenState extends ConsumerState<VehicleManagementScreen> {
  bool _showForm = false;
  String? _selectedBrand;
  IndianCarModelSpec? _selectedModel;
  int _selectedYear = 2025;
  final _colorCtrl = TextEditingController();
  final _plateCtrl = TextEditingController();
  final _rcCtrl = TextEditingController();
  final _insCtrl = TextEditingController();
  final _pucCtrl = TextEditingController();

  void _openBrandPicker() {
    String query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = IndianCarCatalog.brands
              .where((b) => b.toLowerCase().contains(query.toLowerCase()))
              .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.9,
            minChildSize: 0.45,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: RideFlowColors.border, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Select Car Brand (${IndianCarCatalog.brands.length} Brands in India)',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    autofocus: false,
                    onChanged: (v) => setModalState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Search brand (e.g., Maruti, Tata, Hyundai, Mahindra...)',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      filled: true,
                      fillColor: RideFlowColors.background,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: RideFlowColors.border)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final brand = filtered[i];
                        final models = IndianCarCatalog.modelsForBrand(brand);
                        final selected = brand == _selectedBrand;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          leading: CircleAvatar(
                            backgroundColor: selected ? RideFlowColors.royalBlue : RideFlowColors.softBlueTint,
                            child: Text(
                              brand.substring(0, 1),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: selected ? Colors.white : RideFlowColors.royalBlueDark,
                              ),
                            ),
                          ),
                          title: Text(brand, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Text('${models.length} models available', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          trailing: selected
                              ? const Icon(Icons.check_circle, color: RideFlowColors.royalBlue)
                              : const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            setState(() {
                              _selectedBrand = brand;
                              _selectedModel = models.isNotEmpty ? models.first : null;
                            });
                            // Immediately open the models list for the chosen brand!
                            Future.microtask(_openModelPicker);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openModelPicker() {
    if (_selectedBrand == null) {
      _openBrandPicker();
      return;
    }
    final brand = _selectedBrand!;
    final allModels = IndianCarCatalog.modelsForBrand(brand);
    String query = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = allModels
              .where((m) => m.name.toLowerCase().contains(query.toLowerCase()) || m.carType.label.toLowerCase().contains(query.toLowerCase()))
              .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.65,
            maxChildSize: 0.88,
            minChildSize: 0.4,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: RideFlowColors.border, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$brand Models (${allModels.length} Available)',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    autofocus: false,
                    onChanged: (v) => setModalState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Search $brand models...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      filled: true,
                      fillColor: RideFlowColors.background,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: RideFlowColors.border)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final m = filtered[i];
                        final selected = _selectedModel?.name == m.name;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: selected ? RideFlowColors.royalBlue : RideFlowColors.softBlueTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.directions_car_rounded, size: 20, color: selected ? Colors.white : RideFlowColors.royalBlue),
                          ),
                          title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Text('${m.carType.label} • Up to ${m.passengerSeats} passenger seats', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          trailing: selected
                              ? const Icon(Icons.check_circle, color: RideFlowColors.royalBlue)
                              : const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
                          onTap: () {
                            setState(() => _selectedModel = m);
                            Navigator.of(ctx).pop();
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// REQ-OWNER-05: Allows Publishers to edit existing vehicle details (colour, model, capacity, compliance).
  void _openEditVehicleModal(RideFlowController ctrl, Vehicle v) {
    final makeCtrl = TextEditingController(text: v.make);
    final modelCtrl = TextEditingController(text: v.model);
    final colorCtrl = TextEditingController(text: v.color);
    final plateCtrl = TextEditingController(text: v.licensePlate);
    final rcCtrl = TextEditingController(text: v.rcNumber);
    final insCtrl = TextEditingController(text: v.insuranceExpiry);
    final pucCtrl = TextEditingController(text: v.pucExpiry);
    int seats = v.totalPassengerSeats.clamp(1, 7);
    String? modalErr;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit Vehicle (${v.licensePlate})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                  'Cosmetic changes (colour) keep approval intact; changing plate, model, capacity, or compliance docs queues Admin re-approval.',
                  style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: makeCtrl, label: 'Make'),
                const SizedBox(height: 8),
                RideFlowTextField(controller: modelCtrl, label: 'Model'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: RideFlowTextField(controller: colorCtrl, label: 'Colour')),
                    const SizedBox(width: 8),
                    Expanded(child: RideFlowTextField(controller: plateCtrl, label: 'License Plate')),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(child: Text('Passenger Capacity', style: TextStyle(fontWeight: FontWeight.w700))),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: seats > 1 ? () => setModalState(() => seats--) : null,
                    ),
                    Text('$seats seats', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: seats < 7 ? () => setModalState(() => seats++) : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                RideFlowTextField(controller: rcCtrl, label: 'RC Number'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: RideFlowTextField(controller: insCtrl, label: 'Insurance Expiry')),
                    const SizedBox(width: 8),
                    Expanded(child: RideFlowTextField(controller: pucCtrl, label: 'PUC Expiry')),
                  ],
                ),
                if (modalErr != null) ...[
                  const SizedBox(height: 8),
                  Text(modalErr!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 14),
                RideFlowPrimaryButton(
                  text: 'Save Vehicle Changes',
                  style: RideFlowButtonStyle.royalBlue,
                  onPressed: () {
                    try {
                      final updated = ctrl.editVehicleDetails(
                        vehicleId: v.id,
                        make: makeCtrl.text,
                        model: modelCtrl.text,
                        color: colorCtrl.text,
                        licensePlate: plateCtrl.text,
                        totalPassengerSeats: seats,
                        rcNumber: rcCtrl.text,
                        insuranceExpiry: insCtrl.text,
                        pucExpiry: pucCtrl.text,
                      );
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${updated.displayName} updated (${updated.approvalStatus.code}).')),
                      );
                    } catch (e) {
                      setModalState(() => modalErr = e.toString().replaceFirst('Bad state: ', ''));
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// REQ-OWNER-06: Lets Publishers configure which seats are enabled/blocked in the India RHD cabin layout.
  void _openVehicleSeatLayoutModal(RideFlowController ctrl, Vehicle v) {
    final fullLayout = defaultSeatLayout(totalPassengerSeats: v.totalPassengerSeats, bookedCount: 0);
    final disabled = v.disabledSeatIds.map((e) => e.toUpperCase()).toSet();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final enabledIds = fullLayout
              .where((s) => s.status != SeatStatus.driver && !disabled.contains(s.seatId.toUpperCase()))
              .map((s) => s.seatId)
              .toSet();
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Seat Layout • ${v.displayName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                    'India RHD (Driver on right). Tap seats to toggle bookable (${enabledIds.length}/${v.totalPassengerSeats} enabled).',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  TopDownSeatSelector(
                    seats: fullLayout,
                    selectedSeatIds: enabledIds,
                    onToggleSeat: (seatId) {
                      final key = seatId.toUpperCase();
                      setModalState(() {
                        if (disabled.contains(key)) {
                          disabled.remove(key);
                        } else if (enabledIds.length > 1) {
                          disabled.add(key);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  RideFlowPrimaryButton(
                    text: 'Save Cabin Seat Map',
                    style: RideFlowButtonStyle.royalBlue,
                    onPressed: () {
                      ctrl.updateVehicleSeatLayout(v.id, disabled.toList());
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Saved seat map for ${v.displayName} (${enabledIds.length} bookable seats).')),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openResubmitVehicleModal(RideFlowController ctrl, Vehicle v) {
    final rcCtrl = TextEditingController(text: v.rcNumber);
    final insCtrl = TextEditingController(text: v.insuranceExpiry);
    final pucCtrl = TextEditingController(text: v.pucExpiry);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Re-submit Compliance Docs (${v.licensePlate})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              'Fix Admin rejection (${v.rejectionReason ?? "Document issue"}) and return to pending_approval queue.',
              style: const TextStyle(fontSize: 12, color: RideFlowColors.dangerRed),
            ),
            const SizedBox(height: 12),
            RideFlowTextField(controller: rcCtrl, label: 'RC Certificate Number'),
            const SizedBox(height: 8),
            RideFlowTextField(controller: insCtrl, label: 'Commercial Insurance Expiry'),
            const SizedBox(height: 8),
            RideFlowTextField(controller: pucCtrl, label: 'PUC Certificate Expiry'),
            const SizedBox(height: 14),
            RideFlowPrimaryButton(
              text: 'Re-submit to Admin Audit Queue',
              style: RideFlowButtonStyle.royalBlue,
              onPressed: () {
                ctrl.resubmitVehicleCompliance(
                  vehicleId: v.id,
                  rcNumber: rcCtrl.text,
                  insuranceExpiry: insCtrl.text,
                  pucExpiry: pucCtrl.text,
                );
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${v.displayName} resubmitted — status is now pending_approval!')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final pub = ctrl.activePublisher;

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(
        title: 'Fleet Vehicles',
        subtitle: pub != null ? 'Publisher ID: ${pub.publisherId}' : 'Create Publisher first',
        onBack: () => context.pop(),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (pub == null)
                  RideFlowCard(
                    color: RideFlowColors.amberTint,
                    borderColor: RideFlowColors.amber,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Publisher Account Required', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 6),
                        const Text(
                          'Create a Publisher Fleet Account on the Publisher Hub first to get your Publisher ID and register vehicles.',
                          style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                        ),
                        const SizedBox(height: 10),
                        RideFlowPrimaryButton(
                          text: 'Open Publisher Hub',
                          style: RideFlowButtonStyle.royalBlue,
                          onPressed: () async {
                            await ctrl.switchRole(UserRole.publisher);
                            if (context.mounted) context.go('/driver-dashboard');
                          },
                        ),
                      ],
                    ),
                  )
                else ...[
                  Text('Fleet Cars (${pub.companyName})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  if (ctrl.vehiclesForActivePublisher.isEmpty && !_showForm)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: RideFlowCard(
                        child: Text(
                          'No vehicles added yet. Tap "Add Vehicle" below to select from 26 Indian car brands & 180+ models and submit RC/Insurance/PUC for Admin approval.',
                          style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                        ),
                      ),
                    ),
                ],
                ...ctrl.vehiclesForActivePublisher.map((v) {
                  final (vBg, vFg) = switch (v.approvalStatus) {
                    VehicleApprovalStatus.approved => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
                    VehicleApprovalStatus.pendingApproval => (RideFlowColors.amberTint, RideFlowColors.amber),
                    VehicleApprovalStatus.rejected || VehicleApprovalStatus.inactive => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RideFlowCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const VehicleShowcaseGraphic(width: 72, height: 44),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${v.displayName} (${v.year})', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('${v.color} • ${v.licensePlate}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                                  ],
                                ),
                              ),
                              StatusPill(text: v.approvalStatus.code, backgroundColor: vBg, textColor: vFg),
                            ],
                          ),
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'RC: ${v.rcNumber} • Ins: ${v.insuranceExpiry} • PUC: ${v.pucExpiry}',
                                  style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                                ),
                              ),
                              if (v.isDefault)
                                const StatusPill(text: 'Default', backgroundColor: RideFlowColors.softBlueTint, textColor: RideFlowColors.royalBlue)
                              else if (v.isVerified)
                                TextButton(onPressed: () => ctrl.setDefaultVehicle(v.id), child: const Text('Default', style: TextStyle(fontSize: 12))),
                            ],
                          ),
                          if (v.rejectionReason != null) ...[
                            const SizedBox(height: 6),
                            Text('Admin Rejection: ${v.rejectionReason}', style: const TextStyle(fontSize: 11, color: RideFlowColors.dangerRed, fontWeight: FontWeight.w600)),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: RideFlowOutlinedButton(
                                  text: 'Edit Details',
                                  icon: Icons.edit_outlined,
                                  onPressed: () => _openEditVehicleModal(ctrl, v),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: RideFlowOutlinedButton(
                                  text: 'Seat Map',
                                  icon: Icons.event_seat_outlined,
                                  onPressed: () => _openVehicleSeatLayoutModal(ctrl, v),
                                ),
                              ),
                            ],
                          ),
                          if (v.approvalStatus == VehicleApprovalStatus.rejected) ...[
                            const SizedBox(height: 10),
                            RideFlowPrimaryButton(
                              text: 'Fix & Re-submit RC / Insurance / PUC',
                              icon: Icons.upload_file_outlined,
                              style: RideFlowButtonStyle.dangerRed,
                              onPressed: () => _openResubmitVehicleModal(ctrl, v),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                if (_showForm)
                  RideFlowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Add Vehicle with Compliance Docs', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 4),
                        const Text(
                          'New vehicles enter pending_approval until Admin verifies RC, Commercial Insurance & PUC.',
                          style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        const Text('Car Brand (India)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: RideFlowColors.textPrimary)),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _openBrandPicker,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: RideFlowColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _selectedBrand != null ? RideFlowColors.royalBlue : RideFlowColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.directions_car_filled_outlined, color: RideFlowColors.royalBlue, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _selectedBrand ?? 'Select Car Brand (${IndianCarCatalog.brands.length} Indian brands)',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: _selectedBrand != null ? FontWeight.w700 : FontWeight.w400,
                                      color: _selectedBrand != null ? RideFlowColors.textPrimary : RideFlowColors.textMuted,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: RideFlowColors.textSecondary),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedBrand != null ? 'Available $_selectedBrand Models' : 'Car Model (Select Brand First)',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: RideFlowColors.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _openModelPicker,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: _selectedBrand != null ? RideFlowColors.surface : RideFlowColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _selectedModel != null ? RideFlowColors.royalBlue : RideFlowColors.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.commute_outlined,
                                  color: _selectedBrand != null ? RideFlowColors.royalBlue : RideFlowColors.textMuted,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _selectedModel != null
                                        ? '${_selectedModel!.name} (${_selectedModel!.carType.label} • ${_selectedModel!.passengerSeats} seats)'
                                        : (_selectedBrand != null
                                            ? 'Tap to pick from ${IndianCarCatalog.modelsForBrand(_selectedBrand!).length} $_selectedBrand models'
                                            : 'Choose a brand above first'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: _selectedModel != null ? FontWeight.w700 : FontWeight.w400,
                                      color: _selectedModel != null ? RideFlowColors.textPrimary : RideFlowColors.textMuted,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, color: RideFlowColors.textSecondary),
                              ],
                            ),
                          ),
                        ),
                        if (_selectedBrand != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 36,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: IndianCarCatalog.modelsForBrand(_selectedBrand!).length,
                              separatorBuilder: (_, __) => const SizedBox(width: 6),
                              itemBuilder: (_, idx) {
                                final spec = IndianCarCatalog.modelsForBrand(_selectedBrand!)[idx];
                                final isPicked = _selectedModel?.name == spec.name;
                                return ChoiceChip(
                                  label: Text(spec.name, style: const TextStyle(fontSize: 12)),
                                  selected: isPicked,
                                  selectedColor: RideFlowColors.royalBlue,
                                  labelStyle: TextStyle(
                                    color: isPicked ? Colors.white : RideFlowColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (_) => setState(() => _selectedModel = spec),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: RideFlowTextField(controller: _colorCtrl, label: 'Color', placeholder: 'Pearl White'),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 104,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Year', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  DropdownButtonFormField<int>(
                                    initialValue: _selectedYear,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: RideFlowColors.surface,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: RideFlowColors.border)),
                                    ),
                                    items: List.generate(12, (i) => 2026 - i)
                                        .map((y) => DropdownMenuItem(value: y, child: Text('$y', style: const TextStyle(fontSize: 13))))
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) setState(() => _selectedYear = v);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: IndianCarCatalog.commonColors.map((c) {
                            return ActionChip(
                              label: Text(c, style: const TextStyle(fontSize: 11)),
                              onPressed: () => setState(() => _colorCtrl.text = c),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        RideFlowTextField(controller: _plateCtrl, label: 'License Plate', placeholder: 'MH 02 AB 1234'),
                        const SizedBox(height: 8),
                        RideFlowTextField(controller: _rcCtrl, label: 'RC Certificate Number', placeholder: 'RC-MH02-2025-8810'),
                        const SizedBox(height: 8),
                        RideFlowTextField(controller: _insCtrl, label: 'Commercial Insurance Expiry', placeholder: '2027-12-31'),
                        const SizedBox(height: 8),
                        RideFlowTextField(controller: _pucCtrl, label: 'PUC Certificate Expiry', placeholder: '2027-06-30'),
                        const SizedBox(height: 12),
                        RideFlowPrimaryButton(
                          text: 'Submit Vehicle for Admin Approval',
                          style: RideFlowButtonStyle.royalBlue,
                          onPressed: () {
                            if (_selectedBrand == null || _selectedModel == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Please select a Car Brand and Model first.')),
                              );
                              return;
                            }
                            try {
                              ctrl.addVehicleWithCompliance(
                                make: _selectedBrand!,
                                model: _selectedModel!.name,
                                color: _colorCtrl.text,
                                plate: _plateCtrl.text,
                                rcNumber: _rcCtrl.text,
                                insuranceExpiry: _insCtrl.text,
                                pucExpiry: _pucCtrl.text,
                                carType: _selectedModel!.carType,
                                totalPassengerSeats: _selectedModel!.passengerSeats,
                                year: _selectedYear,
                              );
                            } on DuplicateVehiclePlateException catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.message), backgroundColor: RideFlowColors.dangerRed),
                              );
                              return;
                            }
                            _plateCtrl.clear();
                            setState(() {
                              _selectedBrand = null;
                              _selectedModel = null;
                              _showForm = false;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Vehicle submitted! Status: pending_approval in Admin Queue.')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: _showForm ? 'Close Form' : 'Add Vehicle',
                icon: _showForm ? Icons.close : Icons.add,
                style: RideFlowButtonStyle.deepNavy,
                onPressed: pub == null ? null : () => setState(() => _showForm = !_showForm),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 58: Ratings & Reviews List
class RatingsReviewsListScreen extends ConsumerWidget {
  const RatingsReviewsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(rideFlowProvider).reviews;

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(
        title: 'Ratings',
        onBack: () => context.pop(),
        trailing: TextButton(
          onPressed: () => context.push('/write-review'),
          child: const Text('Write', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
        ),
      ),
      body: reviews.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No ratings or reviews yet. Complete a trip to leave a review.', textAlign: TextAlign.center, style: TextStyle(color: RideFlowColors.textSecondary)),
              ),
            )
          : ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: reviews.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, idx) {
          final rev = reviews[idx];
          return RideFlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatarBadge(initials: rev.reviewerInitials, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rev.reviewerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Row(
                            children: List.generate(rev.rating, (_) => const Icon(Icons.star_rounded, color: RideFlowColors.amber, size: 15)),
                          ),
                        ],
                      ),
                    ),
                    Text(rev.dateLabel, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(rev.comment, style: const TextStyle(color: RideFlowColors.textSecondary, height: 1.4)),
                if (rev.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: rev.tags
                        .map((t) => StatusPill(text: t, backgroundColor: RideFlowColors.softBlueTint, textColor: RideFlowColors.royalBlue))
                        .toList(),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Screen 59: Write a Review
class WriteReviewScreen extends ConsumerStatefulWidget {
  const WriteReviewScreen({super.key});

  @override
  ConsumerState<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends ConsumerState<WriteReviewScreen> {
  int _stars = 5;
  final _tags = ['Punctual', 'Safe Driver', 'Clean Car', 'Friendly', 'Comfortable'];
  final _selectedTags = {'Punctual', 'Clean Car'};
  final _feedbackCtrl = TextEditingController();
  final _privateCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Write a Review', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Center(child: Text('Rate your trip experience', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final s = i + 1;
                    return IconButton(
                      icon: Icon(Icons.star_rounded, size: 40, color: s <= _stars ? RideFlowColors.amber : RideFlowColors.border),
                      onPressed: () => setState(() => _stars = s),
                    );
                  }),
                ),
                const SizedBox(height: 16),
                const Text('Tags', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _tags.map((t) {
                    final active = _selectedTags.contains(t);
                    return FilterChip(
                      selected: active,
                      label: Text(t),
                      onSelected: (sel) => setState(() => sel ? _selectedTags.add(t) : _selectedTags.remove(t)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                RideFlowTextField(controller: _feedbackCtrl, label: 'Text Feedback', placeholder: 'Share how the ride went...', maxLines: 3),
                const SizedBox(height: 14),
                RideFlowTextField(controller: _privateCtrl, label: 'Private Driver Note', placeholder: 'Only visible to the driver', maxLines: 2),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Submit',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  ref.read(rideFlowProvider).submitReview(
                        rating: _stars,
                        tags: _selectedTags.toList(),
                        comment: _feedbackCtrl.text,
                        privateNote: _privateCtrl.text,
                      );
                  context.pop();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
