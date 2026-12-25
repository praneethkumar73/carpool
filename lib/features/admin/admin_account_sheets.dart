import 'package:flutter/material.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../utils/validators.dart';

/// Opens a modal bottom sheet allowing a signed-in Admin to add another Admin account.
Future<void> showAddAdminSheet(BuildContext context, RideFlowController ctrl) async {
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController(text: '+91 ');
  final cityCtrl = TextEditingController(text: 'India');
  final passCtrl = TextEditingController();
  bool obscure = true;
  bool submitting = false;
  String? errorMsg;

  await showModalBottomSheet<void>(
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
              const Row(
                children: [
                  Icon(Icons.admin_panel_settings_outlined, color: RideFlowColors.royalBlue, size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Add New Admin', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Enter details for the new Administrator. They can log in immediately and manage KYC approvals, live ops, rules, and other admins.',
                style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 14),
              RideFlowTextField(
                controller: nameCtrl,
                label: 'Admin Full Name',
                placeholder: 'e.g., Priya Menon',
                leadingIcon: Icons.person_outline,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
              ),
              const SizedBox(height: 10),
              RideFlowTextField(
                controller: emailCtrl,
                label: 'Admin Email ID',
                placeholder: 'admin@example.com',
                leadingIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
              ),
              const SizedBox(height: 10),
              RideFlowTextField(
                controller: phoneCtrl,
                label: 'Mobile Number (10-digit Indian)',
                placeholder: '+91 98765 43210',
                leadingIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
              ),
              const SizedBox(height: 10),
              RideFlowTextField(
                controller: cityCtrl,
                label: 'City / Office',
                placeholder: 'Hyderabad, TS',
                leadingIcon: Icons.location_city_outlined,
              ),
              const SizedBox(height: 10),
              RideFlowTextField(
                controller: passCtrl,
                label: 'Initial Password (Min 6 characters)',
                placeholder: 'Enter password for new admin',
                leadingIcon: Icons.lock_outline,
                obscureText: obscure,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
                trailing: IconButton(
                  icon: Icon(obscure ? Icons.visibility_off : Icons.visibility, color: RideFlowColors.textMuted),
                  onPressed: () => setModalState(() => obscure = !obscure),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RideFlowColors.dangerRedTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RideFlowColors.dangerRed),
                  ),
                  child: Text(
                    errorMsg!,
                    style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              RideFlowPrimaryButton(
                text: submitting ? 'Adding Admin...' : 'Add Admin Account',
                icon: Icons.person_add_alt_1_outlined,
                style: RideFlowButtonStyle.royalBlue,
                onPressed: submitting
                    ? null
                    : () async {
                        final nameErr = Validators.validateName(nameCtrl.text, fieldLabel: 'Admin name');
                        final emailErr = Validators.validateEmail(emailCtrl.text);
                        final phoneErr = Validators.validateIndianMobile(phoneCtrl.text);
                        final passErr = Validators.validatePassword(passCtrl.text);
                        final firstErr = nameErr ?? emailErr ?? phoneErr ?? passErr;
                        if (firstErr != null) {
                          setModalState(() => errorMsg = firstErr);
                          return;
                        }

                        setModalState(() {
                          submitting = true;
                          errorMsg = null;
                        });
                        try {
                          final added = await ctrl.adminAddAdmin(
                            fullName: nameCtrl.text,
                            email: emailCtrl.text,
                            phone: phoneCtrl.text,
                            city: cityCtrl.text,
                            password: passCtrl.text,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Admin ${added.name} (${added.email}) added & synced to rideflow.rfdb!'),
                                backgroundColor: RideFlowColors.emerald,
                              ),
                            );
                          }
                        } catch (e) {
                          setModalState(() {
                            submitting = false;
                            errorMsg = e.toString().replaceFirst('Bad state: ', '');
                          });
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

/// Opens a modal bottom sheet allowing the signed-in Admin / User to change their password securely.
Future<void> showChangePasswordSheet(BuildContext context, RideFlowController ctrl) async {
  final currentCtrl = TextEditingController();
  final newCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  bool obscureCurrent = true;
  bool obscureNew = true;
  bool obscureConfirm = true;
  bool saving = false;
  String? errorMsg;

  await showModalBottomSheet<void>(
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
              const Row(
                children: [
                  Icon(Icons.password_rounded, color: RideFlowColors.royalBlue, size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Change Password', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                ctrl.currentUser.email.isNotEmpty
                    ? 'Update password for ${ctrl.currentUser.email} (saved as PBKDF2-SHA256 hash in rideflow.rfdb).'
                    : 'Update your account password securely.',
                style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 14),
              RideFlowTextField(
                controller: currentCtrl,
                label: 'Current Password',
                placeholder: 'Enter current password',
                leadingIcon: Icons.lock_outline,
                obscureText: obscureCurrent,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
                trailing: IconButton(
                  icon: Icon(obscureCurrent ? Icons.visibility_off : Icons.visibility, color: RideFlowColors.textMuted),
                  onPressed: () => setModalState(() => obscureCurrent = !obscureCurrent),
                ),
              ),
              const SizedBox(height: 10),
              RideFlowTextField(
                controller: newCtrl,
                label: 'New Password',
                placeholder: 'Min 6 characters',
                leadingIcon: Icons.vpn_key_outlined,
                obscureText: obscureNew,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
                trailing: IconButton(
                  icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility, color: RideFlowColors.textMuted),
                  onPressed: () => setModalState(() => obscureNew = !obscureNew),
                ),
              ),
              const SizedBox(height: 10),
              RideFlowTextField(
                controller: confirmCtrl,
                label: 'Confirm New Password',
                placeholder: 'Re-enter new password',
                leadingIcon: Icons.check_circle_outline,
                obscureText: obscureConfirm,
                onChanged: (_) {
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
                trailing: IconButton(
                  icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility, color: RideFlowColors.textMuted),
                  onPressed: () => setModalState(() => obscureConfirm = !obscureConfirm),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RideFlowColors.dangerRedTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RideFlowColors.dangerRed),
                  ),
                  child: Text(
                    errorMsg!,
                    style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              RideFlowPrimaryButton(
                text: saving ? 'Updating Password...' : 'Update Password',
                icon: Icons.security_rounded,
                style: RideFlowButtonStyle.deepNavy,
                onPressed: saving
                    ? null
                    : () async {
                        if (currentCtrl.text.isEmpty) {
                          setModalState(() => errorMsg = 'Please enter your current password.');
                          return;
                        }
                        final newErr = Validators.validatePassword(newCtrl.text);
                        if (newErr != null) {
                          setModalState(() => errorMsg = newErr);
                          return;
                        }
                        if (newCtrl.text != confirmCtrl.text) {
                          setModalState(() => errorMsg = 'New password and confirmation do not match.');
                          return;
                        }
                        if (currentCtrl.text == newCtrl.text) {
                          setModalState(() => errorMsg = 'New password must be different from your current password.');
                          return;
                        }

                        setModalState(() {
                          saving = true;
                          errorMsg = null;
                        });
                        final res = await ctrl.changePassword(
                          currentPassword: currentCtrl.text,
                          newPassword: newCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (!res.ok) {
                          setModalState(() {
                            saving = false;
                            errorMsg = res.error ?? 'Could not update password.';
                          });
                          return;
                        }
                        Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Password changed successfully & synced to rideflow.rfdb!'),
                              backgroundColor: RideFlowColors.emerald,
                            ),
                          );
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
