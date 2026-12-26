import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_visuals.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../services/whatsapp_helper.dart';
import '../search/search_screens_part1.dart';
import 'kyc_upload_widget.dart';

/// Screen 36: Publisher Dashboard (Fleet, Earnings & Payout Ledger in ₹, Trip Dispatch & Driver Reassignment)
class DriverDashboardScreen extends ConsumerWidget {
  const DriverDashboardScreen({super.key});

  void _openCreatePublisherSheet(BuildContext context, RideFlowController ctrl) {
    final companyCtrl = TextEditingController();
    final ownerCtrl = TextEditingController(text: ctrl.currentUser.fullName);
    final cityCtrl = TextEditingController(text: ctrl.currentUser.city);
    final phoneCtrl = TextEditingController(text: ctrl.currentUser.phone.isNotEmpty ? ctrl.currentUser.phone : '+91 ');
    String? err;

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
                const Text('Create Publisher Fleet Account', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                  'Generates a unique Publisher ID (e.g., PUB-1001) to manage your fleet vehicles and exclusively assign your drivers.',
                  style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: companyCtrl, label: 'Fleet / Publisher Name', placeholder: 'e.g., Highway Express Fleet', leadingIcon: Icons.business_outlined),
                const SizedBox(height: 10),
                RideFlowTextField(controller: ownerCtrl, label: 'Owner Full Name', placeholder: 'Enter owner name', leadingIcon: Icons.person_outline),
                const SizedBox(height: 10),
                RideFlowTextField(controller: cityCtrl, label: 'Operating City', placeholder: 'e.g., Hyderabad, TS', leadingIcon: Icons.location_city_outlined),
                const SizedBox(height: 10),
                RideFlowTextField(controller: phoneCtrl, label: 'Contact Mobile', placeholder: '+91 98765 43210', leadingIcon: Icons.phone_outlined, keyboardType: TextInputType.phone),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 14),
                RideFlowPrimaryButton(
                  text: 'Create Publisher & Generate ID',
                  icon: Icons.add_business_outlined,
                  style: RideFlowButtonStyle.royalBlue,
                  onPressed: () {
                    if (companyCtrl.text.trim().isEmpty) {
                      setModalState(() => err = 'Please enter a fleet or publisher name.');
                      return;
                    }
                    final created = ctrl.createPublisherAccount(
                      companyName: companyCtrl.text,
                      ownerName: ownerCtrl.text,
                      city: cityCtrl.text,
                      phone: phoneCtrl.text,
                    );
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Publisher created! Your unique Publisher ID is ${created.publisherId}.')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openAddDriverSheet(BuildContext context, RideFlowController ctrl) {
    final pub = ctrl.activePublisher;
    if (pub == null) {
      _openCreatePublisherSheet(context, ctrl);
      return;
    }
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+91 ');
    final terminalCtrl = TextEditingController(text: pub.city);
    final dlCtrl = TextEditingController();
    final aadhaarCtrl = TextEditingController();
    String? dlFrontPath;
    String? dlBackPath;
    String? aadhaarFrontPath;
    String? aadhaarBackPath;
    String? errorMsg;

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
                Text('Add Driver to ${pub.companyName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'Linked exclusively to Publisher ID ${pub.publisherId}. Upload DL & Aadhaar (Front & Back) for Admin approval.',
                  style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                ),
                const SizedBox(height: 12),
                RideFlowTextField(controller: nameCtrl, label: 'Driver Full Name', placeholder: 'e.g., Arjun Deshpande', leadingIcon: Icons.person_outline),
                const SizedBox(height: 10),
                RideFlowTextField(controller: phoneCtrl, label: 'Mobile Number', placeholder: '+91 98765 43210', leadingIcon: Icons.phone_outlined, keyboardType: TextInputType.phone),
                const SizedBox(height: 10),
                RideFlowTextField(controller: terminalCtrl, label: 'Home Terminal / City', leadingIcon: Icons.location_city_outlined),
                const SizedBox(height: 10),
                RideFlowTextField(controller: dlCtrl, label: 'Driving Licence Number', placeholder: 'e.g., MH02 20260088120', leadingIcon: Icons.badge_outlined),
                const SizedBox(height: 10),
                RideFlowTextField(
                  controller: aadhaarCtrl,
                  label: 'Aadhaar Number (12 Digits)',
                  placeholder: 'XXXX XXXX XXXX',
                  leadingIcon: Icons.credit_card_outlined,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 14),
                DriverKycDocsUploader(
                  dlFrontPath: dlFrontPath,
                  dlBackPath: dlBackPath,
                  aadhaarFrontPath: aadhaarFrontPath,
                  aadhaarBackPath: aadhaarBackPath,
                  onDlFrontPicked: (p) => setModalState(() {
                    dlFrontPath = p;
                    errorMsg = null;
                  }),
                  onDlBackPicked: (p) => setModalState(() {
                    dlBackPath = p;
                    errorMsg = null;
                  }),
                  onAadhaarFrontPicked: (p) => setModalState(() {
                    aadhaarFrontPath = p;
                    errorMsg = null;
                  }),
                  onAadhaarBackPicked: (p) => setModalState(() {
                    aadhaarBackPath = p;
                    errorMsg = null;
                  }),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RideFlowColors.amberTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RideFlowColors.amber.withValues(alpha: 0.5)),
                  ),
                  child: const Text(
                    'Status will start as pending_verification until Admin audits all 4 KYC photos (DL & Aadhaar Front/Back).',
                    style: TextStyle(fontSize: 11, color: RideFlowColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 14),
                RideFlowPrimaryButton(
                  text: 'Add Driver (Send for Admin Approval)',
                  icon: Icons.person_add_alt_1_outlined,
                  style: RideFlowButtonStyle.royalBlue,
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) {
                      setModalState(() => errorMsg = 'Please enter the driver\'s full name.');
                      return;
                    }
                    if (dlCtrl.text.trim().isEmpty || aadhaarCtrl.text.trim().isEmpty) {
                      setModalState(() => errorMsg = 'Please enter both Driving Licence and Aadhaar numbers.');
                      return;
                    }
                    final err = await ctrl.addDriverByPublisher(
                      fullName: nameCtrl.text,
                      phone: phoneCtrl.text,
                      homeTerminal: terminalCtrl.text,
                      licenseNumber: dlCtrl.text,
                      aadhaarNumber: aadhaarCtrl.text,
                      expiryDate: DateTime.now().add(const Duration(days: 1095)),
                      dlFrontImage: dlFrontPath ?? '',
                      dlBackImage: dlBackPath ?? '',
                      aadhaarFrontImage: aadhaarFrontPath ?? '',
                      aadhaarBackImage: aadhaarBackPath ?? '',
                    );
                    if (err != null) {
                      setModalState(() => errorMsg = err);
                      return;
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Driver + 4 KYC photos uploaded under ${pub.publisherId} — awaiting Admin approval!')),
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

  void _openReassignDialog(BuildContext context, RideFlowController ctrl, Ride ride) {
    final available = ctrl.approvedDriversForActivePublisher;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RideFlowColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ride.assignedDriverId.isEmpty ? 'Assign Approved Driver' : 'Reassign Approved Driver',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Route: ${ride.origin.city} → ${ride.destination.city} (${ride.departureDate})',
                style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (available.isEmpty)
                const Text('No Admin-approved drivers registered under your Publisher ID yet.', style: TextStyle(color: RideFlowColors.dangerRed))
              else
                ...available.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableOptionCard(
                      title: d.fullName,
                      subtitle: '${d.isShiftActive ? "Online" : "Offline"} • ${d.homeTerminal} • DL Verified • ★ ${d.rating}',
                      selected: d.driverId == ride.assignedDriverId,
                      icon: Icons.verified_user_outlined,
                      onTap: () {
                        final ok = ctrl.reassignDriverToRide(ride.id, d.driverId);
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Assigned ${d.fullName} (${d.assignedPublisherId}) — ride remains live for bookings.'
                                  : 'Cannot assign driver outside your Publisher ID.',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final e = ctrl.driverEarnings;
    final pub = ctrl.activePublisher;
    final publisherRides = ctrl.ridesForActivePublisher;
    final myDrivers = ctrl.driversForActivePublisher;
    final myVehicles = ctrl.vehiclesForActivePublisher;

    if (pub == null) {
      return Scaffold(
        backgroundColor: RideFlowColors.background,
        bottomNavigationBar: RideFlowBottomBar(
          selectedTab: RideFlowTab.home,
          useNavyFab: true,
          showPublishFab: true,
          onSelectTab: (tab) => handleBottomTabNav(context, tab, activeRole: ctrl.activeRole),
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 14, 16, 22),
              decoration: const BoxDecoration(
                color: RideFlowColors.midnightNavy,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Publisher Hub', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                        Text('Fleet, Vehicles & Drivers', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white70, fontSize: 11)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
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
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: RideFlowCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.business_center_outlined, color: RideFlowColors.royalBlue, size: 28),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('Set Up Your Publisher Account', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create your Publisher Fleet Account to generate a unique Publisher ID (e.g., PUB-1001). Then you can:\n• Add vehicles from the Indian car catalog (Admin approves RC/Insurance/PUC)\n• Add drivers with Driving Licence & Aadhaar (Front & Back) or share your Publisher ID for Driver Sign-Up\n• Publish rides and assign only your own approved drivers',
                      style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary, height: 1.45),
                    ),
                    const SizedBox(height: 16),
                    RideFlowPrimaryButton(
                      text: 'Create Publisher Fleet Account',
                      icon: Icons.add_business_outlined,
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () => _openCreatePublisherSheet(context, ctrl),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      bottomNavigationBar: RideFlowBottomBar(
        selectedTab: RideFlowTab.home,
        useNavyFab: true,
        showPublishFab: true,
        onSelectTab: (tab) => handleBottomTabNav(context, tab, activeRole: ctrl.activeRole),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 10, 12, 130),
                decoration: const BoxDecoration(
                  color: RideFlowColors.midnightNavy,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            label: 'Copy Publisher ID ${pub.publisherId}',
                            button: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: pub.publisherId));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Copied Publisher ID ${pub.publisherId} — share with your drivers!')),
                                );
                              },
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 48),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(pub.companyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'ID: ${pub.publisherId}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: RideFlowColors.skyAccent, fontSize: 12, fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Icon(Icons.copy_rounded, color: Colors.white70, size: 14),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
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
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 48,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: ctrl.publishers.length + 1,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          if (i == ctrl.publishers.length) {
                            return Semantics(
                              label: 'Create new publisher fleet account',
                              button: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _openCreatePublisherSheet(context, ctrl),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: RideFlowColors.emerald.withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(50),
                                        border: Border.all(color: RideFlowColors.emerald),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.add, size: 13, color: Colors.white),
                                          SizedBox(width: 4),
                                          Text('New Publisher', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }
                          final p = ctrl.publishers[i];
                          final active = p.publisherId == pub.publisherId;
                          return Semantics(
                            label: 'Select publisher ${p.publisherId}, ${p.companyName}',
                            button: true,
                            selected: active,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => ctrl.selectActivePublisher(p.publisherId),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: active ? RideFlowColors.royalBlue : Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(50),
                                      border: Border.all(color: active ? RideFlowColors.skyAccent : Colors.white24),
                                    ),
                                    child: Text(
                                      '${p.publisherId} • ${p.companyName.split(' ').first}',
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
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
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 124, 20, 0),
                child: RideFlowCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Net Fleet Earnings (INR)', style: TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                                Text(InrFormatter.format(e.totalEarnings), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusPill(text: '+${e.growthPercent}%', backgroundColor: RideFlowColors.emeraldTint, textColor: RideFlowColors.emerald),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: RideFlowColors.surfaceVariant, borderRadius: BorderRadius.circular(10)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Commission Deducted', style: TextStyle(fontSize: 10, color: RideFlowColors.textMuted)),
                                  Text(InrFormatter.format(e.commissionDeducted), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: RideFlowColors.softBlueTint, borderRadius: BorderRadius.circular(10)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Pending Bank Payout', style: TextStyle(fontSize: 10, color: RideFlowColors.royalBlue)),
                                  Text(InrFormatter.format(e.pendingPayout), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlueDark)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      EarningsAreaChart(points: e.chartPoints),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: RideFlowPrimaryButton(
                    text: 'Publish Trip',
                    icon: Icons.add_road_rounded,
                    style: RideFlowButtonStyle.royalBlue,
                    onPressed: () => context.push('/publish/step1'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RideFlowOutlinedButton(
                    text: 'Fleet (${ctrl.approvedVehicles.length}/${myVehicles.length})',
                    icon: Icons.directions_car_outlined,
                    onPressed: () => context.push('/vehicles'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: RideFlowCard(
                    onTap: () => context.push('/driver/requests'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Booking Requests', style: TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                        const SizedBox(height: 4),
                        Text('${ctrl.bookings.where((b) => b.status == BookingStatus.pendingPayment).length} Pending', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RideFlowCard(
                    onTap: () => context.push('/driver/passengers'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Live Manifest', style: TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                        const SizedBox(height: 4),
                        Text('${ctrl.bookings.where((b) => b.status == BookingStatus.confirmed || b.status == BookingStatus.checkedIn).length} Riders', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: RideFlowColors.emerald)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text('My Drivers (${pub.publisherId})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _openAddDriverSheet(context, ctrl),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RideFlowColors.royalBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                  ),
                  icon: const Icon(Icons.person_add_alt_1, size: 15),
                  label: const Text('Add Driver', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Only drivers added by you or signed up with your Publisher ID appear here. Admin approval is required before assignment.',
              style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
            ),
          ),
          const SizedBox(height: 10),
          if (myDrivers.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: RideFlowCard(
                child: Text(
                  'No drivers registered under ${pub.publisherId} yet. Share your Publisher ID (${pub.publisherId}) with your drivers during registration.',
                  style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                ),
              ),
            )
          else
            ...myDrivers.map((d) {
              final (dBg, dFg) = switch (d.approvalStatus) {
                DriverApprovalStatus.approved => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
                DriverApprovalStatus.pendingVerification => (RideFlowColors.amberTint, RideFlowColors.amber),
                DriverApprovalStatus.rejected || DriverApprovalStatus.suspended => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
              };
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: RideFlowCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      UserAvatarBadge(
                        initials: d.initials,
                        size: 40,
                        isVerified: d.approvalStatus == DriverApprovalStatus.approved,
                        isOnline: d.isShiftActive,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            Text(
                              '${d.isShiftActive ? "Online" : "Offline"} • ${d.homeTerminal} • ★ ${d.rating}',
                              style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(text: d.approvalStatus.code, backgroundColor: dBg, textColor: dFg),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('Fleet Trips & Driver Dispatch', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 10),
          if (publisherRides.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: RideFlowCard(
                child: Text(
                  'No trips published yet. Add & approve a vehicle and driver first, then tap Publish Trip above.',
                  style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                ),
              ),
            ),
          ...publisherRides.map((myRide) {
            final (rBg, rFg) = switch (myRide.status) {
              RideStatus.published || RideStatus.ongoing || RideStatus.completed => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
              RideStatus.awaitingDriver => (RideFlowColors.amberTint, RideFlowColors.amber),
              RideStatus.draft || RideStatus.cancelled => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
            };
            final needsReassign = myRide.assignedDriverId.isEmpty ||
                myRide.status == RideStatus.draft ||
                myRide.status == RideStatus.awaitingDriver;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: RideFlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text('${myRide.origin.city} → ${myRide.destination.city}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        ),
                        StatusPill(text: myRide.status.code, backgroundColor: rBg, textColor: rFg),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${myRide.departureDate} • ${myRide.departureTime} • ${InrFormatter.formatWhole(myRide.pricePerSeat)}/seat',
                      style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Driver: ${myRide.driver.fullName} • ${myRide.vehicle.displayName} (${myRide.vehicle.licensePlate})',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    if (myRide.driverRejectionReason != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: RideFlowColors.dangerRedTint, borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          'Driver Rejected: ${myRide.driverRejectionReason} — Reassign backup driver!',
                          style: const TextStyle(fontSize: 11, color: RideFlowColors.dangerRed, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (myRide.status == RideStatus.cancelled)
                      RideFlowPrimaryButton(
                        text: 'Republish as New Ride',
                        icon: Icons.replay_rounded,
                        style: RideFlowButtonStyle.royalBlue,
                        onPressed: () {
                          ctrl.prepareRepublishFromCancelledRide(myRide.id);
                          context.push('/publish/step2');
                        },
                      )
                    else if (myRide.status == RideStatus.completed)
                      const Text(
                        'Trip completed — locked for audit & payout settlement.',
                        style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary, fontWeight: FontWeight.w600),
                      )
                    else ...[
                      if (needsReassign)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: RideFlowPrimaryButton(
                            text: myRide.assignedDriverId.isEmpty ? 'Assign Approved Driver' : 'Assign Backup Approved Driver',
                            icon: Icons.swap_horiz_rounded,
                            style: RideFlowButtonStyle.royalBlue,
                            onPressed: () => _openReassignDialog(context, ctrl, myRide),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: RideFlowOutlinedButton(
                              text: 'Live Map',
                              onPressed: () => context.push('/driver/active-trip/${myRide.id}'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RideFlowOutlinedButton(
                              text: 'Edit',
                              onPressed: () => context.push('/driver/edit-ride/${myRide.id}'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RideFlowOutlinedButton(
                              text: 'Cancel',
                              textColor: RideFlowColors.dangerRed,
                              onPressed: () => context.push('/driver/cancel-ride/${myRide.id}'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('Fleet & Performance Analytics', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: RideFlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Live Operation Tracking', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _OpMetricPill(
                          label: 'Scheduled',
                          count: publisherRides.where((r) => r.status == RideStatus.published || r.status == RideStatus.awaitingDriver).length,
                          color: RideFlowColors.royalBlue,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _OpMetricPill(
                          label: 'Ongoing',
                          count: publisherRides.where((r) => r.status == RideStatus.ongoing).length,
                          color: RideFlowColors.emerald,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _OpMetricPill(
                          label: 'Completed',
                          count: publisherRides.where((r) => r.status == RideStatus.completed).length,
                          color: RideFlowColors.deepNavy,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  const Text('Vehicle Utilization', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ...ctrl.approvedVehicles.take(3).toList().asMap().entries.map((entry) {
                    final v = entry.value;
                    final util = [0.88, 0.76, 0.92][entry.key % 3];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('${v.displayName} (${v.licensePlate})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ),
                              const SizedBox(width: 8),
                              Text('${(util * 100).round()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: util,
                              minHeight: 6,
                              color: RideFlowColors.royalBlue,
                              backgroundColor: RideFlowColors.softBlueTint,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 18),
                  Text('Driver Metrics (${pub.publisherId})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ...myDrivers.where((d) => d.approvalStatus == DriverApprovalStatus.approved).map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text('${d.fullName} • ${d.completedTrips} trips', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ),
                              Text('★ ${d.rating} • ${d.acceptanceRatePercent}% accept', style: const TextStyle(fontSize: 11, color: RideFlowColors.emerald, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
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

class _OpMetricPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _OpMetricPill({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text('$count', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

/// Screen 44: Booking Requests Management
class BookingRequestsScreen extends ConsumerWidget {
  const BookingRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final list = ctrl.bookings;
    final firstPending = list.where((b) => b.status == BookingStatus.pendingPayment).firstOrNull;

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Booking Requests', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Incoming Requests', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (list.isEmpty)
                  const RideFlowCard(
                    child: Text('No booking requests yet.', style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary)),
                  ),
                ...list.map((bk) {
                  final (bg, fg) = switch (bk.status) {
                    BookingStatus.confirmed || BookingStatus.checkedIn || BookingStatus.completed => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
                    BookingStatus.declined || BookingStatus.cancelledRefundRequested || BookingStatus.refundProcessing => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
                    _ => (RideFlowColors.amberTint, RideFlowColors.amber),
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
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
                                    Text('Seats: ${bk.seatIds.join(', ')} • ${bk.pickupNote}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                                  ],
                                ),
                              ),
                              StatusPill(text: bk.status.label, backgroundColor: bg, textColor: fg),
                            ],
                          ),
                          if (bk.status == BookingStatus.pendingPayment) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(child: RideFlowPrimaryButton(text: 'Accept', style: RideFlowButtonStyle.emerald, onPressed: () => ctrl.approveBooking(bk.id))),
                                const SizedBox(width: 10),
                                Expanded(child: RideFlowPrimaryButton(text: 'Decline', style: RideFlowButtonStyle.dangerRed, onPressed: () => ctrl.declineBooking(bk.id))),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          if (firstPending != null)
            SafeArea(
              top: false,
              child: Container(
                color: RideFlowColors.surface,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                child: Row(
                  children: [
                    Expanded(child: RideFlowPrimaryButton(text: 'Accept', style: RideFlowButtonStyle.emerald, onPressed: () => ctrl.approveBooking(firstPending.id))),
                    const SizedBox(width: 12),
                    Expanded(child: RideFlowPrimaryButton(text: 'Decline', style: RideFlowButtonStyle.dangerRed, onPressed: () => ctrl.declineBooking(firstPending.id))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Screen 45: Passenger List
class PassengerListScreen extends ConsumerWidget {
  const PassengerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final active = ctrl.bookings
        .where((b) =>
            b.status == BookingStatus.confirmed ||
            b.status == BookingStatus.checkedIn ||
            b.status == BookingStatus.pendingPayment)
        .toList();

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Passenger List', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Active Manifest', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (active.isEmpty)
                  const RideFlowCard(
                    child: Text('No passengers booked on active trips yet.', style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary)),
                  ),
                ...active.map(
                  (bk) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RideFlowCard(
                      child: Row(
                        children: [
                          UserAvatarBadge(initials: bk.passengerName, size: 44, isVerified: true),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(bk.passengerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('Seat ${bk.seatIds.join(', ')} • ${bk.pickupNote}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chat_bubble_outline, color: RideFlowColors.royalBlue),
                            onPressed: () {
                              final th = ctrl.openOrCreateThread(
                                bk.passengerId,
                                bk.passengerName,
                                '${bk.ride.origin.city} → ${bk.ride.destination.city} • Active Ride',
                              );
                              context.push('/chat/${th.id}');
                            },
                          ),
                          IconButton(
                            tooltip: 'WhatsApp Passenger',
                            icon: const Icon(Icons.mark_chat_unread_outlined, color: RideFlowColors.emerald),
                            onPressed: () async {
                              await WhatsAppHelper.openChat(
                                phone: bk.passengerPhone.trim().isNotEmpty ? bk.passengerPhone : WhatsAppHelper.supportPhone,
                                message: 'Hi ${bk.passengerName}, updating you on your RideFlow trip (${bk.ride.origin.city} -> ${bk.ride.destination.city}). Please keep your 4-digit Boarding OTP ready at pickup.',
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: RideFlowColors.surface,
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Row(
                children: [
                  Expanded(child: RideFlowOutlinedButton(text: 'Call', icon: Icons.phone, onPressed: () {})),
                  const SizedBox(width: 12),
                  Expanded(
                    child: RideFlowPrimaryButton(
                      text: 'Contact',
                      icon: Icons.chat_bubble_outline,
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () {
                        if (active.isNotEmpty) {
                          final th = ctrl.openOrCreateThread(
                            active.first.passengerId,
                            active.first.passengerName,
                            '${active.first.ride.origin.city} → ${active.first.ride.destination.city} • Active Ride',
                          );
                          context.push('/chat/${th.id}');
                        }
                      },
                    ),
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

/// Screen 46: Edit Ride Details
class EditRideDetailsScreen extends ConsumerStatefulWidget {
  final String rideId;
  const EditRideDetailsScreen({super.key, required this.rideId});

  @override
  ConsumerState<EditRideDetailsScreen> createState() => _EditRideDetailsScreenState();
}

class _EditRideDetailsScreenState extends ConsumerState<EditRideDetailsScreen> {
  late final TextEditingController _dateCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _priceCtrl;
  late bool _instant;
  late int _offeredSeats;
  String? _priceError;

  @override
  void initState() {
    super.initState();
    final r = ref.read(rideFlowProvider).getRideById(widget.rideId);
    _dateCtrl = TextEditingController(text: r.departureDate);
    _timeCtrl = TextEditingController(text: r.departureTime);
    // SRC-033: Preserve exact decimal fares (do not silently round ₹550.50 -> 551!)
    _priceCtrl = TextEditingController(
      text: r.pricePerSeat == r.pricePerSeat.roundToDouble()
          ? r.pricePerSeat.round().toString()
          : r.pricePerSeat.toStringAsFixed(2),
    );
    _instant = r.bookingMode == BookingMode.instant;
    _offeredSeats = r.totalSeats;
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(widget.rideId);
    final isTerminal = ride.status == RideStatus.cancelled || ride.status == RideStatus.completed;
    final bookedCount = ride.seats.where((s) => s.status == SeatStatus.booked).length;
    final maxVehicleSeats = ride.vehicle.totalPassengerSeats.clamp(1, 7);
    final minAllowedSeats = bookedCount < 1 ? 1 : bookedCount;
    final displayOfferedSeats = _offeredSeats.clamp(minAllowedSeats, maxVehicleSeats);

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Edit Ride Details', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (isTerminal)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: RideFlowCard(
                      color: RideFlowColors.dangerRedTint,
                      borderColor: RideFlowColors.dangerRed,
                      child: Text(
                        'This ride is ${ride.status.code} and cannot be edited. Republish it as a new ride from the Publisher Hub.',
                        style: const TextStyle(fontSize: 12, color: RideFlowColors.dangerRed, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                RideFlowTextField(controller: _dateCtrl, label: 'Date', leadingIcon: Icons.calendar_today),
                const SizedBox(height: 14),
                RideFlowTextField(controller: _timeCtrl, label: 'Departure Time', leadingIcon: Icons.schedule),
                const SizedBox(height: 14),
                RideFlowTextField(
                  controller: _priceCtrl,
                  label: 'Price per Seat (₹)',
                  leadingIcon: Icons.currency_rupee,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) {
                    if (_priceError != null) setState(() => _priceError = null);
                  },
                ),
                if (_priceError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_priceError!, style: const TextStyle(color: RideFlowColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                const SizedBox(height: 14),
                // REQ-OWNER-11: Editable offered seats (bounded by bookedCount..vehicleCapacity)
                RideFlowCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Offered Seats', style: TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                              'Booked: $bookedCount • Max vehicle seats: $maxVehicleSeats',
                              style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Decrease seats',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: (!isTerminal && displayOfferedSeats > minAllowedSeats)
                            ? () => setState(() => _offeredSeats = displayOfferedSeats - 1)
                            : null,
                      ),
                      Text('$displayOfferedSeats', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      IconButton(
                        tooltip: 'Increase seats',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: (!isTerminal && displayOfferedSeats < maxVehicleSeats)
                            ? () => setState(() => _offeredSeats = displayOfferedSeats + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // SRC-034: Clear accurate label & dynamic subtitle matching the actual toggle state
                RideFlowCard(
                  child: SwitchListTile(
                    value: _instant,
                    onChanged: isTerminal ? null : (v) => setState(() => _instant = v),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Instant Confirmation', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      _instant
                          ? 'Instant confirmation enabled — bookings auto-confirm on payment'
                          : 'Manual approval required (disabled)',
                      style: const TextStyle(fontSize: 12),
                    ),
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
                text: 'Save',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: isTerminal
                    ? null
                    : () {
                        final parsedPrice = double.tryParse(_priceCtrl.text.trim());
                        if (parsedPrice == null || !parsedPrice.isFinite || parsedPrice <= 0) {
                          setState(() => _priceError = 'Please enter a valid positive fare per seat in ₹.');
                          return;
                        }
                        try {
                          ctrl.updateRide(ride.copyWith(
                            departureDate: _dateCtrl.text.trim(),
                            departureTime: _timeCtrl.text.trim(),
                            pricePerSeat: parsedPrice,
                            totalSeats: displayOfferedSeats,
                            bookingMode: _instant ? BookingMode.instant : BookingMode.manual,
                          ));
                          safePopOrGo(context, fallback: '/driver-dashboard');
                        } catch (e) {
                          final msg = e.toString().replaceFirst('Bad state: ', '');
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg), backgroundColor: RideFlowColors.dangerRed),
                          );
                        }
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 47: Cancel Ride Form
class CancelRideFormScreen extends ConsumerStatefulWidget {
  final String rideId;
  const CancelRideFormScreen({super.key, required this.rideId});

  @override
  ConsumerState<CancelRideFormScreen> createState() => _CancelRideFormScreenState();
}

class _CancelRideFormScreenState extends ConsumerState<CancelRideFormScreen> {
  static const _reasons = [
    'Vehicle mechanical issue',
    'Unexpected schedule change',
    'Heavy weather / highway closure',
    'Personal emergency',
  ];
  String _selected = _reasons.first;
  final _msgCtrl = TextEditingController(text: 'Apologies for the inconvenience. All booked seats will be refunded 100% in ₹ automatically.');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Cancel Ride', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RideFlowCard(
                  color: RideFlowColors.dangerRedTint,
                  borderColor: RideFlowColors.dangerRed.withValues(alpha: 0.3),
                  child: const Text(
                    'Cancelling this ride immediately notifies confirmed passengers and initiates automatic 100% INR refunds.',
                    style: TextStyle(fontSize: 12, color: RideFlowColors.dangerRed),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Choose Reason', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ..._reasons.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SelectableOptionCard(title: r, selected: _selected == r, onTap: () => setState(() => _selected = r)),
                  ),
                ),
                const SizedBox(height: 8),
                RideFlowTextField(controller: _msgCtrl, label: 'Passenger Notification Message', maxLines: 3),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Cancel',
                style: RideFlowButtonStyle.dangerRed,
                onPressed: () {
                  ref.read(rideFlowProvider).cancelRide(widget.rideId, _selected);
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

/// Screen 48: Active Trip Map View (Live flutter_map + ETA Banner + SOS Call Button)
class ActiveTripMapScreen extends ConsumerWidget {
  final String rideId;
  const ActiveTripMapScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(rideId);
    final myBooking = ctrl.bookings.where((b) => b.rideId == ride.id).firstOrNull ?? ctrl.activeBooking;
    final isPassenger = ctrl.activeRole == UserRole.passenger;

    return Scaffold(
      body: Stack(
        children: [
          InteractiveRideMap(
            originLat: ride.origin.latitude,
            originLng: ride.origin.longitude,
            destLat: ride.destination.latitude,
            destLng: ride.destination.longitude,
            showRouteLine: true,
            showLiveNavMarker: true,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: Colors.white,
                elevation: 5,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      GestureDetector(onTap: () => safePopOrGo(context), child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${ride.destination.city} • ${ride.destination.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                              '${ride.driverPhase.label} • 24 min remaining • 18.4 km',
                              style: const TextStyle(fontSize: 12, color: RideFlowColors.emerald),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.navigation_rounded, color: RideFlowColors.royalBlue),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, -4))],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isPassenger && myBooking != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: RideFlowColors.softBlueTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RideFlowColors.softBlueBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Your 4-Digit Boarding OTP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark)),
                            Text(myBooking.boardingOtp, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 4, color: RideFlowColors.deepNavy)),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(isPassenger ? 'Driver: ${ride.driver.fullName}' : 'Passenger Stops', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              Text(
                                isPassenger
                                    ? '${ride.vehicle.displayName} (${ride.vehicle.licensePlate}) • Masked Chat'
                                    : 'Destination: ${ride.destination.name}',
                                style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'WhatsApp Driver',
                          icon: const Icon(Icons.mark_chat_unread_outlined, color: RideFlowColors.emerald),
                          onPressed: () async {
                            await WhatsAppHelper.openChat(
                              phone: ride.driver.phone.trim().isNotEmpty ? ride.driver.phone : WhatsAppHelper.supportPhone,
                              message: isPassenger
                                  ? 'Hi ${ride.driver.fullName}, I am tracking our RideFlow ride (${ride.origin.city} -> ${ride.destination.city}).${myBooking != null ? " My Boarding OTP is ${myBooking.boardingOtp}." : ""}'
                                  : 'RideFlow trip update (${ride.origin.city} -> ${ride.destination.city}): ${ride.driverPhase.label}.',
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Masked Chat',
                          icon: const Icon(Icons.chat_bubble_outline_rounded, color: RideFlowColors.royalBlue),
                          onPressed: () {
                            final th = ctrl.openOrCreateThread(
                              ride.driver.id,
                              ride.driver.fullName,
                              '${ride.origin.city} → ${ride.destination.city}',
                            );
                            context.push('/chat/${th.id}');
                          },
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () {
                            ctrl.triggerSos(rideId: ride.id);
                            context.push('/emergency');
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.dangerRed),
                            child: const Center(
                              child: Text('SOS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // SRC-030 & SRC-010: Only allow completing an actively started (`ongoing`) trip with an assigned driver!
                    Builder(builder: (_) {
                      final canCompleteTrip = ride.assignedDriverId.trim().isNotEmpty &&
                          ride.status == RideStatus.ongoing &&
                          ride.driverPhase == DriverTripPhase.tripStarted;
                      if (isPassenger) {
                        final canReview = ride.assignedDriverId.trim().isNotEmpty;
                        return RideFlowPrimaryButton(
                          text: canReview ? 'Safe Arrival • Rate Driver & Trip' : 'Driver Not Assigned Yet',
                          style: RideFlowButtonStyle.deepNavy,
                          onPressed: canReview ? () => context.push('/write-review') : null,
                        );
                      }
                      return RideFlowPrimaryButton(
                        text: canCompleteTrip
                            ? 'Arrive & Complete Trip'
                            : (ride.assignedDriverId.trim().isEmpty
                                ? 'Assign Driver & Start Trip First'
                                : 'Start Trip Before Completing'),
                        style: RideFlowButtonStyle.deepNavy,
                        onPressed: canCompleteTrip
                            ? () {
                                final ok = ctrl.completeRide(ride.id);
                                if (ok) {
                                  context.push('/trip-completed');
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Trip cannot be completed until an eligible driver has started it.'),
                                      backgroundColor: RideFlowColors.dangerRed,
                                    ),
                                  );
                                }
                              }
                            : null,
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 49: Trip Completed
class TripCompletedScreen extends ConsumerWidget {
  const TripCompletedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final completedRide = ctrl.rides.where((r) => r.status == RideStatus.completed).firstOrNull ?? ctrl.rides.firstOrNull;
    final destTitle = completedRide != null ? '${completedRide.destination.name}, ${completedRide.destination.city}' : 'Trip Completed';
    final distText = completedRide != null ? '${completedRide.distanceKm} km' : '-';
    final arrivalText = completedRide?.arrivalTime.isNotEmpty == true ? completedRide!.arrivalTime : 'Arrived';
    final netEarn = completedRide != null
        ? completedRide.pricePerSeat * (completedRide.totalSeats - completedRide.availableSeats).clamp(1, 4)
        : ctrl.driverEarnings.totalEarnings;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            height: 210,
            color: RideFlowColors.softBlueTint,
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
            alignment: Alignment.center,
            child: const VehicleShowcaseGraphic(width: 230, height: 130),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    const CircleAvatar(radius: 14, backgroundColor: RideFlowColors.emerald, child: Icon(Icons.check, color: Colors.white, size: 16)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Arrival', style: TextStyle(color: RideFlowColors.emerald, fontWeight: FontWeight.w700)),
                          Text(destTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                RideFlowCard(
                  child: Column(
                    children: [
                      _TripStat('Arrival Time', arrivalText),
                      const SizedBox(height: 8),
                      _TripStat('Total Distance', distText),
                      const Divider(height: 20),
                      _TripStat('Trip Total', InrFormatter.format(netEarn), bold: true),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                RideFlowCard(
                  onTap: () => context.push('/write-review'),
                  color: RideFlowColors.softBlueTint,
                  borderColor: RideFlowColors.softBlueBorder,
                  child: const Row(
                    children: [
                      Icon(Icons.rate_review_outlined, color: RideFlowColors.royalBlue),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Leave Feedback', style: TextStyle(fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark)),
                            Text('Rate your co-travelers to strengthen RideFlow trust', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: RideFlowColors.royalBlue),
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
                text: 'Completed',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () => context.go(ctrl.routeForRole(ctrl.activeRole)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TripStat extends StatelessWidget {
  final String label;
  final String val;
  final bool bold;
  const _TripStat(this.label, this.val, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(color: RideFlowColors.textSecondary))),
        const SizedBox(width: 8),
        Text(val, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 18 : 14)),
      ],
    );
  }
}
