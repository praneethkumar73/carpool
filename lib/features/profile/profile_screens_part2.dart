import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../services/whatsapp_helper.dart';
import '../admin/admin_account_sheets.dart';

/// Screen 60: Safety Centre
class SafetyCentreScreen extends ConsumerStatefulWidget {
  const SafetyCentreScreen({super.key});

  @override
  ConsumerState<SafetyCentreScreen> createState() => _SafetyCentreScreenState();
}

class _SafetyCentreScreenState extends ConsumerState<SafetyCentreScreen> {
  bool _showAddContact = false;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+91 ');

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Safety Centre', onBack: () => context.pop()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SafetyTile(
            icon: Icons.contact_phone_outlined,
            tint: RideFlowColors.royalBlue,
            title: 'Emergency Contact (${ctrl.emergencyContacts.length})',
            subtitle: ctrl.emergencyContacts.isEmpty ? 'Tap to add a trusted contact' : ctrl.emergencyContacts.map((e) => e.name).join(', '),
            onTap: () => setState(() => _showAddContact = !_showAddContact),
          ),
          if (_showAddContact)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RideFlowCard(
                child: Column(
                  children: [
                    RideFlowTextField(controller: _nameCtrl, label: 'Contact Name', placeholder: 'Neha Sharma'),
                    const SizedBox(height: 8),
                    RideFlowTextField(controller: _phoneCtrl, label: 'Phone Number', placeholder: '+91 98201 55119', keyboardType: TextInputType.phone),
                    const SizedBox(height: 12),
                    RideFlowPrimaryButton(
                      text: 'Add Contact',
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () {
                        ctrl.addEmergencyContact(_nameCtrl.text, _phoneCtrl.text);
                        _nameCtrl.clear();
                        _phoneCtrl.text = '+91 ';
                        setState(() => _showAddContact = false);
                      },
                    ),
                  ],
                ),
              ),
            ),
          _SafetyTile(
            icon: Icons.sos_rounded,
            tint: RideFlowColors.dangerRed,
            title: 'Emergency Assistance / SOS',
            subtitle: 'Direct 112 Police, 108 Ambulance & RideFlow 24/7 SOS',
            onTap: () => context.push('/emergency'),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RideFlowCard(
              child: SwitchListTile(
                value: ctrl.liveLocationShared,
                onChanged: ctrl.setLiveLocationShared,
                contentPadding: EdgeInsets.zero,
                secondary: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: RideFlowColors.softBlueTint, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.share_location, color: RideFlowColors.royalBlue),
                ),
                title: const Text('Share Live Location', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: const Text('Share live trip GPS with emergency contacts', style: TextStyle(fontSize: 12)),
              ),
            ),
          ),
          _SafetyTile(
            icon: Icons.flag_outlined,
            tint: RideFlowColors.amber,
            title: 'Report User / Ride',
            subtitle: 'Confidential Trust & Safety review desk',
            onTap: () => context.push('/report'),
          ),
          _SafetyTile(
            icon: Icons.support_agent_rounded,
            tint: RideFlowColors.emerald,
            title: 'WhatsApp Support & Admin Help',
            subtitle: 'Direct chat with RideFlow Support (+91 96323 61900)',
            onTap: () => WhatsAppHelper.openSupportChat(
              message: 'Hi RideFlow Support, I need safety/trip assistance.',
            ),
          ),
          _SafetyTile(
            icon: Icons.gpp_good_outlined,
            tint: RideFlowColors.emerald,
            title: 'Safety Guidelines',
            subtitle: 'Verified members, seatbelts & respectful conduct',
            onTap: () {},
          ),
        ],
      ),
    );
  }
}

class _SafetyTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SafetyTile({required this.icon, required this.tint, required this.title, required this.subtitle, required this.onTap});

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
              decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: tint),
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
            const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Screen 61: Emergency Assistance (India 112 / 108 / 24x7 RideFlow SOS)
class EmergencyAssistanceScreen extends ConsumerStatefulWidget {
  const EmergencyAssistanceScreen({super.key});

  @override
  ConsumerState<EmergencyAssistanceScreen> createState() => _EmergencyAssistanceScreenState();
}

class _EmergencyAssistanceScreenState extends ConsumerState<EmergencyAssistanceScreen> {
  bool _sosActive = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Emergency Assistance', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'In case of any emergency during a trip, contact local Indian emergency services or trigger RideFlow SOS below to share your live GPS coordinates.',
                  style: TextStyle(color: RideFlowColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 16),
                const _DialCard(Icons.local_police_outlined, RideFlowColors.royalBlue, 'Police', 'National Emergency • 112'),
                const SizedBox(height: 12),
                const _DialCard(Icons.medical_services_outlined, RideFlowColors.dangerRed, 'Ambulance', 'Emergency Medical • 108'),
                const SizedBox(height: 12),
                const _DialCard(Icons.support_agent_rounded, RideFlowColors.deepNavy, 'RideFlow 24/7 SOS', 'Live Safety Response Team'),
                if (_sosActive) ...[
                  const SizedBox(height: 16),
                  const RideFlowCard(
                    color: RideFlowColors.dangerRedTint,
                    borderColor: RideFlowColors.dangerRed,
                    child: Text(
                      'SOS Alert Activated! Your live GPS coordinates have been shared with your emergency contacts and RideFlow Safety Desk.',
                      style: TextStyle(fontSize: 12, color: RideFlowColors.dangerRed, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: _sosActive ? 'Emergency SOS Active' : 'Emergency SOS',
                icon: Icons.warning_amber_rounded,
                style: RideFlowButtonStyle.dangerRed,
                onPressed: () {
                  ref.read(rideFlowProvider).triggerSos();
                  setState(() => _sosActive = true);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialCard extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  const _DialCard(this.icon, this.tint, this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return RideFlowCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
              ],
            ),
          ),
          Icon(Icons.call, color: tint),
        ],
      ),
    );
  }
}

/// Screen 62: Report User / Ride
class ReportUserRideScreen extends ConsumerStatefulWidget {
  const ReportUserRideScreen({super.key});

  @override
  ConsumerState<ReportUserRideScreen> createState() => _ReportUserRideScreenState();
}

class _ReportUserRideScreenState extends ConsumerState<ReportUserRideScreen> {
  ReportIssueType _issue = ReportIssueType.safetyConcern;
  final _refCtrl = TextEditingController();
  final _evidenceCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();
  bool _submitted = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Report User / Ride', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Issue Type', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...ReportIssueType.values.map(
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableOptionCard(title: i.label, selected: _issue == i, onTap: () => setState(() => _issue = i)),
                  ),
                ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _refCtrl, label: 'Related Ride / Member'),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _evidenceCtrl, label: 'Evidence Note', placeholder: 'Vehicle plate or screenshot note'),
                const SizedBox(height: 12),
                RideFlowTextField(controller: _detailsCtrl, label: 'Submit Report', placeholder: 'Describe what happened...', maxLines: 3),
                if (_submitted) ...[
                  const SizedBox(height: 12),
                  const RideFlowCard(
                    color: RideFlowColors.emeraldTint,
                    child: Text('Report submitted. Our Trust & Safety team will follow up within 2 hours.', style: TextStyle(color: Color(0xFF065F46), fontSize: 12)),
                  ),
                ],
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
                  ref.read(rideFlowProvider).submitSafetyReport(
                        issueType: _issue,
                        rideRef: _refCtrl.text,
                        description: _detailsCtrl.text,
                        evidence: _evidenceCtrl.text,
                      );
                  setState(() => _submitted = true);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 63: Help Centre & FAQ
class HelpCentreFaqScreen extends ConsumerStatefulWidget {
  const HelpCentreFaqScreen({super.key});

  @override
  ConsumerState<HelpCentreFaqScreen> createState() => _HelpCentreFaqScreenState();
}

class _HelpCentreFaqScreenState extends ConsumerState<HelpCentreFaqScreen> {
  final _searchCtrl = TextEditingController();
  String? _expandedId = 'faq_1';

  @override
  Widget build(BuildContext context) {
    final articles = ref.watch(rideFlowProvider).faqArticles;
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = articles.where((a) => q.isEmpty || a.question.toLowerCase().contains(q) || a.answer.toLowerCase().contains(q)).toList();

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Help Centre', onBack: () => context.pop()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RideFlowTextField(
            controller: _searchCtrl,
            placeholder: 'Search help articles...',
            leadingIcon: Icons.search,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          RideFlowCard(
            color: RideFlowColors.emeraldTint,
            borderColor: RideFlowColors.emerald,
            onTap: () => WhatsAppHelper.openSupportChat(),
            child: const Row(
              children: [
                CircleAvatar(
                  backgroundColor: RideFlowColors.emerald,
                  child: Icon(Icons.support_agent_rounded, color: Colors.white),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Chat with Support / Admin on WhatsApp', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: RideFlowColors.deepNavy)),
                      Text('Instant help on +91 96323 61900 via wa.me', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                    ],
                  ),
                ),
                Icon(Icons.open_in_new_rounded, color: RideFlowColors.emerald, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...filtered.map((faq) {
            final open = _expandedId == faq.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RideFlowCard(
                onTap: () => setState(() => _expandedId = open ? null : faq.id),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(faq.category, style: const TextStyle(fontSize: 11, color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(faq.question, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            ],
                          ),
                        ),
                        Icon(open ? Icons.expand_less : Icons.expand_more, color: RideFlowColors.textMuted),
                      ],
                    ),
                    if (open) ...[
                      const SizedBox(height: 10),
                      Text(faq.answer, style: const TextStyle(fontSize: 13, color: RideFlowColors.textSecondary, height: 1.45)),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Screen 64: Settings & Account Deletion
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  void _showInfoDialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(body, style: const TextStyle(height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Settings', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                RideFlowCard(
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: ctrl.pushNotificationsEnabled,
                        onChanged: (v) => ctrl.setPushNotificationsEnabled(v),
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.notifications_outlined, color: RideFlowColors.royalBlue),
                        title: const Text('Push Notifications', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      const Divider(),
                      SwitchListTile(
                        value: ctrl.tripOffersEnabled,
                        onChanged: (v) => ctrl.setTripOffersEnabled(v),
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.campaign_outlined, color: RideFlowColors.royalBlue),
                        title: const Text('Trip Offers & Updates', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      const Divider(),
                      SwitchListTile(
                        value: ctrl.quickLoginEnabled,
                        onChanged: (v) => ctrl.setQuickLoginEnabled(v),
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.fingerprint_rounded, color: RideFlowColors.royalBlue),
                        title: const Text('Fingerprint / Device PIN Login', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: const Text('Unlock RideFlow with your phone fingerprint or screen PIN', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _SettingRow(
                  Icons.password_rounded,
                  'Change Password',
                  ctrl.currentUser.email.isNotEmpty
                      ? 'Update password for ${ctrl.currentUser.email}'
                      : 'Update your account password securely',
                  onTap: () => showChangePasswordSheet(context, ctrl),
                ),
                if (ctrl.isCurrentUserAdmin) ...[
                  const SizedBox(height: 10),
                  _SettingRow(
                    Icons.admin_panel_settings_outlined,
                    'Add New Admin',
                    'Create another Administrator account',
                    onTap: () => showAddAdminSheet(context, ctrl),
                  ),
                ],
                const SizedBox(height: 10),
                _SettingRow(
                  Icons.lock_outline,
                  'Privacy',
                  'Manage permissions & location sharing',
                  onTap: () => _showInfoDialog(
                    'Privacy & Location Sharing',
                    'Live location sharing is currently ${ctrl.liveLocationShared ? "ENABLED" : "DISABLED"}. '
                    'Your Driving Licence, Aadhaar, and RC documents are AES-256-GCM encrypted before upload and never exposed publicly.',
                  ),
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  Icons.language,
                  'Language',
                  'English (India) • ₹ INR',
                  onTap: () => _showInfoDialog(
                    'Language & Currency',
                    'Active Region: India\nLanguage: English (India)\nCurrency: Indian Rupee (₹ INR)',
                  ),
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  Icons.description_outlined,
                  'Terms & Legal',
                  'RideFlow India v1.0.0',
                  onTap: () => _showInfoDialog(
                    'Terms & Legal',
                    'RideFlow India v1.0.0\n\n'
                    '• All Drivers and Vehicles require Admin compliance approval.\n'
                    '• 3-Tier Cancellation Policy applies (>24h: 100%, 4–24h: 50%, <4h: 0%; Driver/Admin cancellation: 100%).\n'
                    '• Support: reneu.ev@gmail.com',
                  ),
                ),
                const SizedBox(height: 18),
                RideFlowOutlinedButton(
                  text: 'Log Out',
                  icon: Icons.logout,
                  onPressed: () async {
                    await ctrl.logout();
                    if (context.mounted) context.go('/login');
                  },
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Delete Account',
                icon: Icons.delete_forever_outlined,
                style: RideFlowButtonStyle.dangerRed,
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Account?'),
                      content: const Text('This permanently deletes your RideFlow profile, vehicles, and trip history. This action cannot be undone.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await ctrl.deleteAccount();
                            if (context.mounted) context.go('/login');
                          },
                          child: const Text('Delete', style: TextStyle(color: RideFlowColors.dangerRed)),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const _SettingRow(this.icon, this.title, this.subtitle, {this.onTap});

  @override
  Widget build(BuildContext context) {
    return RideFlowCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: RideFlowColors.deepNavy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: RideFlowColors.textMuted),
        ],
      ),
    );
  }
}
