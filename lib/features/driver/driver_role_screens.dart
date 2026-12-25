import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../services/whatsapp_helper.dart';
import 'kyc_upload_widget.dart';

/// Dedicated Driver Role Portal (Section 3.2):
/// - Driving Licence upload & Admin Verification Hold (`pending_verification` / `approved` / `rejected` / `suspended`)
/// - 30/15/7-day DL Expiry Reminder Banner
/// - Online / Offline Shift Status Toggle (`isShiftActive`)
/// - Incoming Trip Assignments (`awaiting_driver` -> Accept to `published` or Reject with mandatory reason)
/// - Assigned Live Trips -> Opens Boarding OTP & Discrete Trip Phase Manifest
class DriverPortalScreen extends ConsumerStatefulWidget {
  const DriverPortalScreen({super.key});

  @override
  ConsumerState<DriverPortalScreen> createState() => _DriverPortalScreenState();
}

class _DriverPortalScreenState extends ConsumerState<DriverPortalScreen> {
  void _openResubmitLicenseDialog(RideFlowController ctrl, DriverRecord driver) {
    final dlCtrl = TextEditingController(text: driver.licenseNumber);
    final aadhaarCtrl = TextEditingController(text: driver.aadhaarNumber);
    String? dlFrontPath = driver.dlFrontImage;
    String? dlBackPath = driver.dlBackImage;
    String? aadhaarFrontPath = driver.aadhaarFrontImage;
    String? aadhaarBackPath = driver.aadhaarBackImage;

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
                Text('Re-upload KYC Docs (${driver.fullName})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  'Fix Admin deficiency (${driver.rejectionReason ?? "Document issue"}) and resubmit DL & Aadhaar Front/Back.',
                  style: const TextStyle(fontSize: 12, color: RideFlowColors.dangerRed),
                ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: dlCtrl, label: 'Updated Driving Licence Number', leadingIcon: Icons.badge_outlined),
                const SizedBox(height: 10),
                RideFlowTextField(controller: aadhaarCtrl, label: 'Aadhaar Number', leadingIcon: Icons.credit_card_outlined),
                const SizedBox(height: 12),
                DriverKycDocsUploader(
                  dlFrontPath: dlFrontPath,
                  dlBackPath: dlBackPath,
                  aadhaarFrontPath: aadhaarFrontPath,
                  aadhaarBackPath: aadhaarBackPath,
                  onDlFrontPicked: (p) => setModalState(() => dlFrontPath = p),
                  onDlBackPicked: (p) => setModalState(() => dlBackPath = p),
                  onAadhaarFrontPicked: (p) => setModalState(() => aadhaarFrontPath = p),
                  onAadhaarBackPicked: (p) => setModalState(() => aadhaarBackPath = p),
                ),
                const SizedBox(height: 14),
                RideFlowPrimaryButton(
                  text: 'Resubmit KYC to Admin Queue',
                  style: RideFlowButtonStyle.royalBlue,
                  onPressed: () async {
                    await ctrl.resubmitDriverLicense(
                      driverId: driver.driverId,
                      licenseNumber: dlCtrl.text,
                      aadhaarNumber: aadhaarCtrl.text,
                      expiryDate: DateTime.now().add(const Duration(days: 1095)),
                      dlFrontImage: dlFrontPath,
                      dlBackImage: dlBackPath,
                      aadhaarFrontImage: aadhaarFrontPath,
                      aadhaarBackImage: aadhaarBackPath,
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Updated DL & Aadhaar uploaded — returned to pending_verification!')),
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

  void _openRejectReasonDialog(RideFlowController ctrl, Ride ride) {
    const reasons = [
      'Schedule / shift conflict',
      'Vehicle mismatch or maintenance needed',
      'Health / driver fatigue safety hold',
      'Highway route restriction',
    ];
    String selected = reasons.first;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Reject Trip Assignment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select a mandatory reason to notify the Publisher for ${ride.origin.city} → ${ride.destination.city}:',
                style: const TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 12),
              ...reasons.map(
                (r) => RadioListTile<String>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r, style: const TextStyle(fontSize: 13)),
                  value: r,
                  groupValue: selected,
                  onChanged: (v) {
                    if (v != null) setModalState(() => selected = v);
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: RideFlowColors.dangerRed, foregroundColor: Colors.white),
              onPressed: () {
                ctrl.rejectRideAssignment(ride.id, selected);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Assignment rejected ($selected). Publisher alerted to reassign.')),
                );
              },
              child: const Text('Confirm Reject'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final driver = ctrl.activeDriver;
    final canGoOnline = driver != null && driver.approvalStatus == DriverApprovalStatus.approved && !driver.isExpired;

    final pendingAssignments = driver == null
        ? <Ride>[]
        : ctrl.rides
            .where((r) => r.assignedDriverId == driver.driverId && r.status == RideStatus.awaitingDriver)
            .toList();

    final activeTrips = driver == null
        ? <Ride>[]
        : ctrl.rides
            .where(
              (r) =>
                  r.assignedDriverId == driver.driverId &&
                  (r.status == RideStatus.published || r.status == RideStatus.ongoing),
            )
            .toList();

    final completedTrips = driver == null
        ? <Ride>[]
        : ctrl.rides
            .where((r) => r.assignedDriverId == driver.driverId && r.status == RideStatus.completed)
            .toList();

    final (statusBg, statusFg) = driver == null
        ? (RideFlowColors.surfaceVariant, RideFlowColors.textSecondary)
        : switch (driver.approvalStatus) {
            DriverApprovalStatus.approved => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
            DriverApprovalStatus.pendingVerification => (RideFlowColors.amberTint, RideFlowColors.amber),
            DriverApprovalStatus.rejected || DriverApprovalStatus.suspended => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
          };

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 10, 12, 16),
            decoration: const BoxDecoration(
              color: RideFlowColors.midnightNavy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Driver Portal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Shift, Assignments & Boarding OTP',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    RoleSwitcherPill(
                      activeRole: ctrl.activeRole,
                      onSelectRole: (role) async {
                        await ctrl.switchRole(role);
                        if (context.mounted) context.go(ctrl.routeForRole(role));
                      },
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
                      onPressed: () => context.push('/notifications'),
                    ),
                  ],
                ),
                if (ctrl.drivers.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Registered Drivers:', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: ctrl.drivers.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final d = ctrl.drivers[i];
                        final selected = d.driverId == driver?.driverId;
                        return Semantics(
                          label: 'Select driver ${d.fullName}',
                          button: true,
                          selected: selected,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => ctrl.selectActiveDriver(d.driverId),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: selected ? RideFlowColors.royalBlue : Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(50),
                                    border: Border.all(color: selected ? RideFlowColors.skyAccent : Colors.white24),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        d.approvalStatus == DriverApprovalStatus.approved ? Icons.verified_user : Icons.hourglass_top,
                                        size: 13,
                                        color: d.approvalStatus == DriverApprovalStatus.approved ? RideFlowColors.emerald : RideFlowColors.amber,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        d.fullName.split(' ').first,
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (driver == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: RideFlowCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.badge_outlined, color: RideFlowColors.royalBlue, size: 28),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('No Driver Profile Yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Drivers can only join through a registered Publisher:\n1. Ask a Publisher to add you from Publisher Hub (+ Add Driver), OR\n2. Sign up directly as a Driver using a valid Publisher ID and upload DL & Aadhaar (Front & Back).\n\nEvery driver must be approved by Admin before going online.',
                      style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary, height: 1.45),
                    ),
                    const SizedBox(height: 16),
                    RideFlowPrimaryButton(
                      text: 'Driver Direct Sign-Up (With Publisher ID)',
                      icon: Icons.person_add_alt_1_outlined,
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () => context.push('/register'),
                    ),
                    const SizedBox(height: 10),
                    RideFlowOutlinedButton(
                      text: 'Switch to Publisher Hub to Add Driver',
                      icon: Icons.business_center_outlined,
                      onPressed: () async {
                        await ctrl.switchRole(UserRole.publisher);
                        if (context.mounted) context.go('/driver-dashboard');
                      },
                    ),
                  ],
                ),
              ),
            )
          else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Verification Hold or Expiry Banners
                if (driver.approvalStatus == DriverApprovalStatus.pendingVerification)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RideFlowCard(
                      color: RideFlowColors.amberTint,
                      borderColor: RideFlowColors.amber,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.hourglass_top_rounded, color: RideFlowColors.amber),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Verification Hold (pending_verification)',
                                  style: TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.textPrimary),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Your Driving Licence is queued for Admin KYC review. Online shift toggle and trip assignments unlock upon Admin approval.',
                            style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                          ),
                          const SizedBox(height: 10),
                          RideFlowOutlinedButton(
                            text: 'Open Admin Approval Queue',
                            icon: Icons.admin_panel_settings_outlined,
                            onPressed: () async {
                              await ctrl.switchRole(UserRole.admin);
                              if (context.mounted) context.go('/admin');
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                if (driver.approvalStatus == DriverApprovalStatus.rejected || driver.approvalStatus == DriverApprovalStatus.suspended)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RideFlowCard(
                      color: RideFlowColors.dangerRedTint,
                      borderColor: RideFlowColors.dangerRed,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.gpp_bad_rounded, color: RideFlowColors.dangerRed),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Account ${driver.approvalStatus.label}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.dangerRed),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Admin Reason: ${driver.rejectionReason ?? "Compliance document expired or rejected."}',
                            style: const TextStyle(fontSize: 12, color: RideFlowColors.dangerRed),
                          ),
                          const SizedBox(height: 10),
                          RideFlowPrimaryButton(
                            text: 'Fix & Re-upload Driving Licence',
                            style: RideFlowButtonStyle.dangerRed,
                            onPressed: () => _openResubmitLicenseDialog(ctrl, driver),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (driver.approvalStatus == DriverApprovalStatus.approved && driver.isExpiringSoon)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RideFlowCard(
                      color: RideFlowColors.amberTint,
                      borderColor: RideFlowColors.amber,
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: RideFlowColors.amber, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DL Expiry Alert: ${driver.daysToExpiry} days left',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                ),
                                const Text(
                                  'Re-upload renewed Driving Licence before expiry to avoid automatic suspension.',
                                  style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Driver Profile & Shift Toggle Card
                RideFlowCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          UserAvatarBadge(
                            initials: driver.initials,
                            size: 52,
                            isVerified: driver.approvalStatus == DriverApprovalStatus.approved,
                            isOnline: driver.isShiftActive,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(driver.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                Text('${driver.homeTerminal} • ★ ${driver.rating}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                                const SizedBox(height: 4),
                                Text('DL: ${driver.licenseNumber}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: RideFlowColors.royalBlueDark)),
                                const SizedBox(height: 2),
                                Text(
                                  'Publisher ID: ${driver.assignedPublisherId} (${ctrl.findPublisherById(driver.assignedPublisherId)?.companyName ?? "Fleet"})',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.deepNavy),
                                ),
                              ],
                            ),
                          ),
                          StatusPill(text: driver.approvalStatus.code, backgroundColor: statusBg, textColor: statusFg),
                        ],
                      ),
                      const Divider(height: 22),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: driver.isShiftActive,
                        onChanged: canGoOnline ? (v) => ctrl.toggleDriverShift(driver.driverId, v) : null,
                        secondary: Icon(
                          driver.isShiftActive ? Icons.radio_button_checked : Icons.power_settings_new,
                          color: driver.isShiftActive ? RideFlowColors.emerald : RideFlowColors.textMuted,
                        ),
                        title: Text(
                          driver.isShiftActive ? 'Shift Status: ONLINE' : 'Shift Status: OFFLINE',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: driver.isShiftActive ? RideFlowColors.emerald : RideFlowColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          canGoOnline
                              ? 'Publishers can pair you with upcoming intercity trips.'
                              : 'Requires Admin-approved valid Driving Licence.',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: RideFlowColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Source: ${driver.onboardingSource} • Assignable only by ${driver.assignedPublisherId} after Admin approval.',
                          style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                // Driver Flow Final Node: View Trip Summary & Earnings
                RideFlowCard(
                  color: RideFlowColors.softBlueTint,
                  borderColor: RideFlowColors.softBlueBorder,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Driver Earnings & Ratings Summary', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: RideFlowColors.deepNavy)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Credited Earnings', style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                                Text(InrFormatter.formatWhole(driver.totalEarningsInr), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: RideFlowColors.royalBlueDark)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Trips & Rating', style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                                Text('${driver.completedTrips} • ★ ${driver.rating}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                          StatusPill(
                            text: '${driver.acceptanceRatePercent}% Accept',
                            backgroundColor: RideFlowColors.emeraldTint,
                            textColor: RideFlowColors.emerald,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Incoming Assignments', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      text: '${pendingAssignments.length} awaiting_driver',
                      backgroundColor: RideFlowColors.amberTint,
                      textColor: RideFlowColors.amber,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (pendingAssignments.isEmpty)
                  const RideFlowCard(
                    child: Text(
                      'No pending trip assignments for this driver. Publishers can assign a ride from the Publisher Dashboard.',
                      style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                    ),
                  )
                else
                  ...pendingAssignments.map(
                    (ride) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: RideFlowCard(
                        borderColor: RideFlowColors.amber,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${ride.origin.city} → ${ride.destination.city}',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                  ),
                                ),
                                StatusPill(
                                  text: ride.status.code,
                                  backgroundColor: RideFlowColors.amberTint,
                                  textColor: RideFlowColors.amber,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${ride.departureDate} • ${ride.departureTime} • ${ride.distanceKm} km',
                              style: const TextStyle(fontSize: 13, color: RideFlowColors.royalBlue, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Vehicle: ${ride.vehicle.displayName} (${ride.vehicle.licensePlate}) • ${InrFormatter.formatWhole(ride.pricePerSeat)}/seat',
                              style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: RideFlowPrimaryButton(
                                    text: 'Accept',
                                    icon: Icons.check_circle_outline,
                                    style: RideFlowButtonStyle.emerald,
                                    onPressed: () {
                                      final ok = ctrl.acceptRideAssignment(ride.id);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ok
                                                ? '${ride.origin.city} → ${ride.destination.city} is now PUBLISHED!'
                                                : 'Cannot accept assignment: driver/vehicle ineligible or schedule conflict.',
                                          ),
                                          backgroundColor: ok ? RideFlowColors.emerald : RideFlowColors.dangerRed,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: RideFlowOutlinedButton(
                                    text: 'Reject',
                                    icon: Icons.cancel_outlined,
                                    textColor: RideFlowColors.dangerRed,
                                    onPressed: () => _openRejectReasonDialog(ctrl, ride),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Active & Scheduled Trips', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      text: '${activeTrips.length} Active',
                      backgroundColor: RideFlowColors.emeraldTint,
                      textColor: RideFlowColors.emerald,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (activeTrips.isEmpty)
                  const RideFlowCard(
                    child: Text(
                      'No active trips right now. Accept an incoming assignment above to publish and execute a trip.',
                      style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                    ),
                  )
                else
                  ...activeTrips.map((ride) {
                    final paxCount = ctrl.bookings
                        .where((b) => b.rideId == ride.id && (b.status == BookingStatus.confirmed || b.status == BookingStatus.checkedIn))
                        .length;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: RideFlowCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${ride.origin.city} → ${ride.destination.city}',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                  ),
                                ),
                                StatusPill(
                                  text: ride.status == RideStatus.ongoing ? 'ongoing' : 'published',
                                  backgroundColor: ride.status == RideStatus.ongoing ? RideFlowColors.softBlueTint : RideFlowColors.emeraldTint,
                                  textColor: ride.status == RideStatus.ongoing ? RideFlowColors.royalBlue : RideFlowColors.emerald,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${ride.departureDate} • ${ride.departureTime} • Phase: ${ride.driverPhase.label}',
                              style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${ride.vehicle.displayName} (${ride.vehicle.licensePlate}) • $paxCount passenger booking(s)',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 12),
                            RideFlowPrimaryButton(
                              text: 'Open Manifest, OTP Check-In & GPS',
                              icon: Icons.pin_drop_outlined,
                              style: RideFlowButtonStyle.royalBlue,
                              onPressed: () => context.push('/driver-portal/trip/${ride.id}'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                if (completedTrips.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Completed Trips', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  ...completedTrips.map(
                    (ride) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: RideFlowCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${ride.origin.city} → ${ride.destination.city}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text('${ride.departureDate} • ${ride.vehicle.licensePlate}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const StatusPill(text: 'completed', backgroundColor: RideFlowColors.emeraldTint, textColor: RideFlowColors.emerald),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Driver Trip Execution Screen (Section 3.2):
/// - Live route map
/// - Discrete Trip Phase Controls: Arrived at Pickup -> Start Trip (GPS Telemetry) -> Complete Trip
/// - Passenger Boarding Manifest with 4-Digit Numeric OTP Verification (`confirmed` -> `checked_in`)
/// - Report Breakdown / Mechanical Incident button broadcasting directly to Publisher & Admin Console
class DriverTripManifestScreen extends ConsumerStatefulWidget {
  final String rideId;
  const DriverTripManifestScreen({super.key, required this.rideId});

  @override
  ConsumerState<DriverTripManifestScreen> createState() => _DriverTripManifestScreenState();
}

class _DriverTripManifestScreenState extends ConsumerState<DriverTripManifestScreen> {
  void _showOtpDialog(RideFlowController ctrl, Booking bk) {
    final otpCtrl = TextEditingController();
    String? errorMsg;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Verify 4-Digit Boarding OTP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Passenger: ${bk.passengerName} (Seats: ${bk.seatIds.join(', ')})', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('Ask passenger for their 4-digit boarding OTP from their e-ticket.', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: RideFlowColors.softBlueTint, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  'Demo Ticket OTP: ${bk.boardingOtp}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: otpCtrl,
                maxLength: 4,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 10),
                decoration: InputDecoration(
                  hintText: '0000',
                  counterText: '',
                  errorText: errorMsg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: RideFlowColors.emerald, foregroundColor: Colors.white),
              onPressed: () {
                final ok = ctrl.verifyPassengerBoardingOtp(bk.id, otpCtrl.text);
                if (ok) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${bk.passengerName} verified & checked_in!')),
                  );
                } else {
                  setModalState(() => errorMsg = 'Incorrect 4-digit OTP. Please try again.');
                }
              },
              child: const Text('Check In'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBreakdownDialog(RideFlowController ctrl, Ride ride) {
    final detailCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Breakdown / Incident'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Broadcasts vehicle coordinates & trip ID immediately to the Publisher and Admin SOS / Operations Console.',
              style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
            ),
            const SizedBox(height: 12),
            RideFlowTextField(controller: detailCtrl, label: 'Incident Details', placeholder: 'Describe mechanical issue & location...', maxLines: 3),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: RideFlowColors.dangerRed, foregroundColor: Colors.white),
            onPressed: () {
              ctrl.reportDriverBreakdown(ride.id, detailCtrl.text);
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Breakdown alert transmitted to Publisher & Admin Live Ops Console!')),
              );
            },
            child: const Text('Broadcast Alert'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(widget.rideId);
    final manifest = ctrl.bookings.where((b) => b.rideId == ride.id).toList();

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(
        title: '${ride.origin.city} → ${ride.destination.city}',
        subtitle: '${ride.driverPhase.label} • ${ride.status.code}',
        onBack: () => context.pop(),
        trailing: IconButton(
          icon: const Icon(Icons.warning_amber_rounded, color: RideFlowColors.dangerRed),
          tooltip: 'Report Breakdown',
          onPressed: () => _showBreakdownDialog(ctrl, ride),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          SizedBox(
            height: 220,
            child: Stack(
              children: [
                InteractiveRideMap(
                  originLat: ride.origin.latitude,
                  originLng: ride.origin.longitude,
                  destLat: ride.destination.latitude,
                  destLng: ride.destination.longitude,
                  showRouteLine: true,
                  showLiveNavMarker: true,
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: RideFlowColors.midnightNavy.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.gps_fixed,
                          size: 14,
                          color: ride.status == RideStatus.ongoing ? RideFlowColors.emerald : RideFlowColors.skyAccent,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ride.status == RideStatus.ongoing ? 'GPS Telemetry Streaming' : 'Route Ready',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Exact Driver Flow Sequence: Arrive -> Verify Boarding OTP -> Start Trip & Stream GPS -> Complete Trip
                const Text('Trip Execution Sequence', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                RideFlowCard(
                  child: Column(
                    children: [
                      _PhaseRow(
                        step: '1',
                        title: 'Arrive at Pickup Points',
                        subtitle: '${ride.origin.name} • Passenger status updates',
                        done: ride.driverPhase.index >= DriverTripPhase.arrivedAtPickup.index,
                        active: ride.driverPhase == DriverTripPhase.assigned,
                        onAction: () => ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.arrivedAtPickup),
                      ),
                      const Divider(height: 18),
                      _PhaseRow(
                        step: '2',
                        title: 'Verify Passenger Boarding OTP',
                        subtitle: '${manifest.where((b) => b.status == BookingStatus.checkedIn || b.status == BookingStatus.completed).length}/${manifest.length} passengers verified below',
                        done: manifest.isNotEmpty &&
                            manifest.every((b) => b.status == BookingStatus.checkedIn || b.status == BookingStatus.completed),
                        active: ride.driverPhase == DriverTripPhase.arrivedAtPickup,
                        onAction: () {
                          final nextPending = manifest.where((b) => b.status == BookingStatus.confirmed).firstOrNull;
                          if (nextPending != null) _showOtpDialog(ctrl, nextPending);
                        },
                      ),
                      const Divider(height: 18),
                      _PhaseRow(
                        step: '3',
                        title: 'Start Trip & Stream Location',
                        subtitle: 'Live GPS streamed to Passenger, Publisher & Admin',
                        done: ride.driverPhase.index >= DriverTripPhase.tripStarted.index,
                        active: ride.driverPhase == DriverTripPhase.arrivedAtPickup,
                        onAction: () => ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.tripStarted),
                      ),
                      const Divider(height: 18),
                      _PhaseRow(
                        step: '4',
                        title: 'Arrive & Complete Trip',
                        subtitle: 'Drop-off at ${ride.destination.name} & credit earnings',
                        done: ride.driverPhase == DriverTripPhase.tripCompleted,
                        active: ride.driverPhase == DriverTripPhase.tripStarted,
                        onAction: () {
                          ctrl.advanceDriverTripPhase(ride.id, DriverTripPhase.tripCompleted);
                          context.push('/trip-completed');
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),
                const Text('Passenger Boarding Manifest (4-Digit OTP)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (manifest.isEmpty)
                  const RideFlowCard(
                    child: Text(
                      'No passenger bookings for this trip yet. Passengers who book this ride will appear here with their 4-digit boarding OTP.',
                      style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary),
                    ),
                  ),
                ...manifest.map((bk) {
                  final checkedIn = bk.status == BookingStatus.checkedIn || bk.status == BookingStatus.completed;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: RideFlowCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              UserAvatarBadge(initials: bk.passengerName, size: 44, isVerified: true),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(bk.passengerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text(
                                      'Seat ${bk.seatIds.join(', ')} • ${bk.pickupNote.isEmpty ? ride.origin.name : bk.pickupNote}',
                                      style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              StatusPill(
                                text: bk.status.code,
                                backgroundColor: checkedIn ? RideFlowColors.emeraldTint : RideFlowColors.amberTint,
                                textColor: checkedIn ? RideFlowColors.emerald : RideFlowColors.amber,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: checkedIn
                                    ? const Row(
                                        children: [
                                          Icon(Icons.verified_rounded, color: RideFlowColors.emerald, size: 18),
                                          SizedBox(width: 6),
                                          Text('OTP Verified & Boarded', style: TextStyle(color: RideFlowColors.emerald, fontWeight: FontWeight.w700, fontSize: 13)),
                                        ],
                                      )
                                    : RideFlowPrimaryButton(
                                        text: 'Verify 4-Digit OTP',
                                        icon: Icons.password_rounded,
                                        style: RideFlowButtonStyle.royalBlue,
                                        onPressed: () => _showOtpDialog(ctrl, bk),
                                      ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: 'WhatsApp Passenger (Arrival / OTP)',
                                icon: const Icon(Icons.mark_chat_unread_outlined, color: RideFlowColors.emerald),
                                onPressed: () async {
                                  await WhatsAppHelper.openChat(
                                    phone: bk.passengerPhone.trim().isNotEmpty ? bk.passengerPhone : WhatsAppHelper.supportPhone,
                                    message: 'Hi ${bk.passengerName}, I am your RideFlow driver for ${ride.origin.city} -> ${ride.destination.city} (${ride.vehicle.displayName} • ${ride.vehicle.licensePlate}). I have arrived at ${ride.origin.name}. Please share your 4-digit Boarding OTP to check in!',
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.chat_bubble_outline, color: RideFlowColors.royalBlue),
                                onPressed: () {
                                  final th = ctrl.openOrCreateThread(
                                    bk.passengerId,
                                    bk.passengerName,
                                    '${ride.origin.city} → ${ride.destination.city}',
                                  );
                                  context.push('/chat/${th.id}');
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 14),
                RideFlowPrimaryButton(
                  text: 'Report Breakdown / Mechanical Incident',
                  icon: Icons.report_problem_outlined,
                  style: RideFlowButtonStyle.dangerRed,
                  onPressed: () => _showBreakdownDialog(ctrl, ride),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseRow extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;
  final bool done;
  final bool active;
  final VoidCallback onAction;

  const _PhaseRow({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.active,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: done
              ? RideFlowColors.emerald
              : active
                  ? RideFlowColors.royalBlue
                  : RideFlowColors.surfaceVariant,
          child: done
              ? const Icon(Icons.check, color: Colors.white, size: 16)
              : Text(
                  step,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : RideFlowColors.textSecondary,
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(subtitle, style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
            ],
          ),
        ),
        if (!done)
          ElevatedButton(
            onPressed: onAction,
            style: ElevatedButton.styleFrom(
              backgroundColor: active ? RideFlowColors.royalBlue : RideFlowColors.deepNavy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Update', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          )
        else
          const StatusPill(text: 'Done', backgroundColor: RideFlowColors.emeraldTint, textColor: RideFlowColors.emerald),
      ],
    );
  }
}
