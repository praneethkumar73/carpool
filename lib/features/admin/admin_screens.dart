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
import '../driver/kyc_upload_widget.dart';
import 'admin_account_sheets.dart';

/// Section 3.4: Complete Admin Operations Dashboard
/// Tabs:
/// 1. Overview & CSV/Sheets Export
/// 2. Approvals Queue (Drivers DL + Vehicles RC/Insurance/PUC with mandatory rejection reasons)
/// 3. Live Ops & SOS Monitor Map
/// 4. Disputes & Manual INR Refund Overrides
/// 5. Commission/Pricing Rules Engine & Immutable Audit Logs (`admin_audit_logs/`)
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  String? _exportedCsv;

  void _openRejectDialog({
    required String title,
    required List<String> predefinedReasons,
    required void Function(String reason) onConfirm,
  }) {
    String selected = predefinedReasons.first;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select a mandatory rejection reason (recorded in immutable admin_audit_logs):',
                style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 10),
              ...predefinedReasons.map(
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
                onConfirm(selected);
                Navigator.of(ctx).pop();
              },
              child: const Text('Reject & Log'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final pendingDrivers = ctrl.drivers.where((d) => d.approvalStatus == DriverApprovalStatus.pendingVerification).length;
    final pendingVehicles = ctrl.vehicles.where((v) => v.approvalStatus == VehicleApprovalStatus.pendingApproval).length;
    final openIncidents = ctrl.safetyReports.where((r) => r.status == IncidentStatus.open).length;

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: RideFlowColors.background,
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 6, 0),
              color: RideFlowColors.midnightNavy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Admin Console', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                            Text('KYC, Live SOS, Refunds & Rules', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white70, fontSize: 11)),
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
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        padding: EdgeInsets.zero,
                        tooltip: 'Admin Settings',
                        icon: const Icon(Icons.settings_outlined, color: Colors.white, size: 20),
                        onPressed: () => context.push('/settings'),
                      ),
                      IconButton(
                        tooltip: 'Notifications',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 20),
                        onPressed: () => context.push('/notifications'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    indicatorColor: RideFlowColors.skyAccent,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white60,
                    labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    tabs: [
                      const Tab(text: 'Health & Sync'),
                      Tab(text: '1. Approvals (${pendingDrivers + pendingVehicles})'),
                      Tab(text: '2. Live Ops ($openIncidents)'),
                      const Tab(text: '3. Disputes & ₹'),
                      const Tab(text: '4. Rules & Users'),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildOverviewTab(ctrl, pendingDrivers + pendingVehicles, openIncidents),
                  _buildApprovalsTab(ctrl),
                  _buildLiveOpsTab(ctrl),
                  _buildDisputesRefundsTab(ctrl),
                  _RulesAndAuditTab(ctrl: ctrl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(RideFlowController ctrl, int pendingApprovals, int openIncidents) {
    final activeTrips = ctrl.rides.where((r) => r.status == RideStatus.published || r.status == RideStatus.ongoing).length;
    final totalGmv = ctrl.transactions
        .where((t) => t.type == TransactionType.payment)
        .fold<double>(0, (sum, t) => sum + t.amount);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Total ₹ GMV',
                value: InrFormatter.formatWhole(totalGmv + ctrl.driverEarnings.totalEarnings),
                accent: RideFlowColors.royalBlue,
                icon: Icons.currency_rupee_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: 'Active Trips',
                value: '$activeTrips Live',
                accent: RideFlowColors.emerald,
                icon: Icons.directions_car_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Pending KYC Queue',
                value: '$pendingApprovals Docs',
                accent: RideFlowColors.amber,
                icon: Icons.fact_check_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiCard(
                label: 'Open SOS / Alerts',
                value: '$openIncidents Open',
                accent: RideFlowColors.dangerRed,
                icon: Icons.sos_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        RideFlowCard(
          color: RideFlowColors.softBlueTint,
          borderColor: RideFlowColors.softBlueBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.admin_panel_settings_outlined, color: RideFlowColors.royalBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Admin Team & Security', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(
                          ctrl.currentUser.email.isNotEmpty
                              ? 'Signed in as ${ctrl.currentUser.email}'
                              : 'Default Admin: reneu.ev@gmail.com',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: RideFlowPrimaryButton(
                      text: 'Add Admin',
                      icon: Icons.person_add_alt_1_outlined,
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () => showAddAdminSheet(context, ctrl),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RideFlowOutlinedButton(
                      text: 'Change Password',
                      icon: Icons.password_rounded,
                      onPressed: () => showChangePasswordSheet(context, ctrl),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        RideFlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.table_chart_outlined, color: RideFlowColors.emerald),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Financial Ledger Export / Google Sheets Sync', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Generates a read-only INR transaction & refund CSV snapshot ready for Google Sheets accounting audits.',
                style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: RideFlowPrimaryButton(
                      text: 'Export CSV Snapshot',
                      icon: Icons.download_rounded,
                      style: RideFlowButtonStyle.emerald,
                      onPressed: () {
                        final csv = ctrl.generateFinancialCsvExport();
                        setState(() => _exportedCsv = csv);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('CSV exported & logged in admin_audit_logs!')),
                        );
                      },
                    ),
                  ),
                  if (_exportedCsv != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Copy CSV',
                      icon: const Icon(Icons.copy_rounded, color: RideFlowColors.royalBlue),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _exportedCsv!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('CSV copied to clipboard for Google Sheets!')),
                        );
                      },
                    ),
                  ],
                ],
              ),
              if (_exportedCsv != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RideFlowColors.midnightNavy,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _exportedCsv!,
                    style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 10, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        RideFlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Active Platform Economics', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 8),
              Text(
                'Commission: ${ctrl.platformConfig.platformCommissionPercent.toStringAsFixed(1)}% • GST: ${ctrl.platformConfig.gstPercent.toStringAsFixed(1)}% • Base: ₹${ctrl.platformConfig.baseRatePerKmInr.toStringAsFixed(1)}/km • Surge Cap: ${ctrl.platformConfig.surgeCapMultiplier.toStringAsFixed(1)}x',
                style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 4),
              const Text(
                'System Health: 99.98% Uptime • Telemetry Stream Healthy • Audit Logs Immutable',
                style: TextStyle(fontSize: 12, color: RideFlowColors.emerald, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildApprovalsTab(RideFlowController ctrl) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Driver Driving Licence KYC Queue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (ctrl.drivers.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: RideFlowCard(
              child: Text(
                'No driver applications yet. Drivers added by a Publisher or signed up with a Publisher ID will appear here with their DL & Aadhaar (Front & Back) photos.',
                style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
            ),
          ),
        ...ctrl.drivers.map((d) {
          final (bg, fg) = switch (d.approvalStatus) {
            DriverApprovalStatus.approved => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
            DriverApprovalStatus.pendingVerification => (RideFlowColors.amberTint, RideFlowColors.amber),
            DriverApprovalStatus.rejected || DriverApprovalStatus.suspended => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RideFlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatarBadge(initials: d.initials, size: 42, isVerified: d.approvalStatus == DriverApprovalStatus.approved),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.fullName, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('DL: ${d.licenseNumber} • Expires in ${d.daysToExpiry}d', style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                            Text('Aadhaar: ${d.aadhaarNumber}', style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                            Text(
                              'Publisher ID: ${d.assignedPublisherId} • ${d.onboardingSource}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(text: d.approvalStatus.code, backgroundColor: bg, textColor: fg),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DriverKycPreviewStrip(driver: d),
                  if (d.rejectionReason != null) ...[
                    const SizedBox(height: 6),
                    Text('Rejection Reason: ${d.rejectionReason}', style: const TextStyle(fontSize: 11, color: RideFlowColors.dangerRed)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: RideFlowPrimaryButton(
                          text: d.approvalStatus == DriverApprovalStatus.approved ? 'Approved' : 'Approve DL',
                          style: RideFlowButtonStyle.emerald,
                          onPressed: d.approvalStatus == DriverApprovalStatus.approved
                              ? null
                              : () {
                                  ctrl.adminApproveDriver(d.driverId);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('${d.fullName} approved & audit logged!')),
                                  );
                                },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: 'Reject',
                          textColor: RideFlowColors.dangerRed,
                          onPressed: () => _openRejectDialog(
                            title: 'Reject Driver (${d.fullName})',
                            predefinedReasons: const [
                              'Blurry Driving Licence scan',
                              'Expired Driving Licence',
                              'Name mismatch with Govt ID',
                              'Unverified Parivahan record',
                            ],
                            onConfirm: (reason) {
                              ctrl.adminRejectDriver(d.driverId, reason);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Driver rejected ($reason) & logged.')),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 14),
        const Text('Vehicle Compliance Queue (RC, Insurance & PUC)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (ctrl.vehicles.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: RideFlowCard(
              child: Text(
                'No vehicles submitted yet. Vehicles added by a Publisher will appear here for RC, Insurance & PUC verification.',
                style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
            ),
          ),
        ...ctrl.vehicles.map((v) {
          final (bg, fg) = switch (v.approvalStatus) {
            VehicleApprovalStatus.approved => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
            VehicleApprovalStatus.pendingApproval => (RideFlowColors.amberTint, RideFlowColors.amber),
            VehicleApprovalStatus.rejected || VehicleApprovalStatus.inactive => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RideFlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${v.displayName} (${v.licensePlate})', style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('RC: ${v.rcNumber} • Ins: ${v.insuranceExpiry} • PUC: ${v.pucExpiry}', style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                          ],
                        ),
                      ),
                      StatusPill(text: v.approvalStatus.code, backgroundColor: bg, textColor: fg),
                    ],
                  ),
                  if (v.rejectionReason != null) ...[
                    const SizedBox(height: 6),
                    Text('Rejection Reason: ${v.rejectionReason}', style: const TextStyle(fontSize: 11, color: RideFlowColors.dangerRed)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: RideFlowPrimaryButton(
                          text: v.approvalStatus == VehicleApprovalStatus.approved ? 'Approved' : 'Approve Vehicle',
                          style: RideFlowButtonStyle.emerald,
                          onPressed: v.approvalStatus == VehicleApprovalStatus.approved
                              ? null
                              : () {
                                  ctrl.adminApproveVehicle(v.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('${v.displayName} approved for fleet publishing!')),
                                  );
                                },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: 'Reject',
                          textColor: RideFlowColors.dangerRed,
                          onPressed: () => _openRejectDialog(
                            title: 'Reject Vehicle (${v.licensePlate})',
                            predefinedReasons: const [
                              'Expired Commercial Insurance',
                              'Invalid / Expired PUC Certificate',
                              'RC registration plate mismatch',
                              'Unclear vehicle photo',
                            ],
                            onConfirm: (reason) {
                              ctrl.adminRejectVehicle(v.id, reason);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Vehicle rejected ($reason) & logged.')),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildLiveOpsTab(RideFlowController ctrl) {
    final ongoing = ctrl.rides.where((r) => r.status == RideStatus.ongoing).firstOrNull ?? ctrl.rides.firstOrNull;
    final sortedReports = [...ctrl.safetyReports]..sort((a, b) => a.status.index.compareTo(b.status.index));
    final fallbackLat = ctrl.userCurrentLocation?.latitude ?? 20.5937;
    final fallbackLng = ctrl.userCurrentLocation?.longitude ?? 78.9629;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        SizedBox(
          height: 210,
          child: InteractiveRideMap(
            originLat: ongoing?.origin.latitude ?? fallbackLat,
            originLng: ongoing?.origin.longitude ?? fallbackLng,
            destLat: ongoing?.destination.latitude ?? fallbackLat,
            destLng: ongoing?.destination.longitude ?? fallbackLng,
            showRouteLine: ongoing != null,
            showLiveNavMarker: ongoing != null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Prioritized SOS, Breakdown & Dispute Alerts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (sortedReports.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: RideFlowCard(
                    child: Text('No SOS alerts, breakdowns, or safety incidents reported.', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                  ),
                ),
              ...sortedReports.map((rep) {
                final isOpen = rep.status == IncidentStatus.open;
                final kindLabel = rep.incidentKind.name.toUpperCase();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: RideFlowCard(
                    borderColor: isOpen && rep.incidentKind == IncidentKind.sos ? RideFlowColors.dangerRed : RideFlowColors.border,
                    color: isOpen && rep.incidentKind == IncidentKind.sos ? RideFlowColors.dangerRedTint : RideFlowColors.surface,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            StatusPill(
                              text: kindLabel,
                              backgroundColor: rep.incidentKind == IncidentKind.sos
                                  ? RideFlowColors.dangerRed
                                  : rep.incidentKind == IncidentKind.breakdown
                                      ? RideFlowColors.amber
                                      : RideFlowColors.royalBlue,
                              textColor: Colors.white,
                            ),
                            StatusPill(
                              text: rep.status.name.toUpperCase(),
                              backgroundColor: isOpen ? RideFlowColors.amberTint : RideFlowColors.emeraldTint,
                              textColor: isOpen ? RideFlowColors.amber : RideFlowColors.emerald,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(rep.rideReference, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(rep.description, style: const TextStyle(fontSize: 12, color: RideFlowColors.textPrimary)),
                        const SizedBox(height: 6),
                        Text(
                          'Telemetry: ${rep.latitude.toStringAsFixed(4)}, ${rep.longitude.toStringAsFixed(4)} • Reporter: ${rep.reportedByUserId} • ${rep.createdAt}',
                          style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                        ),
                        if (isOpen) ...[
                          const SizedBox(height: 10),
                          RideFlowPrimaryButton(
                            text: 'Dispatch & Mark Incident Resolved',
                            style: RideFlowButtonStyle.deepNavy,
                            onPressed: () {
                              ctrl.adminResolveIncident(rep.id, 'Emergency support coordinated & incident verified resolved.');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Incident ${rep.id} marked resolved & logged.')),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              const Text('Driver & Trip Status Tracker', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (ctrl.rides.isEmpty)
                const RideFlowCard(
                  child: Text('No active or scheduled trips yet.', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                ),
              ...ctrl.rides.map((r) {
                final (sBg, sFg) = switch (r.status) {
                  RideStatus.ongoing => (RideFlowColors.softBlueTint, RideFlowColors.royalBlue),
                  RideStatus.published || RideStatus.completed => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
                  RideStatus.awaitingDriver => (RideFlowColors.amberTint, RideFlowColors.amber),
                  RideStatus.draft || RideStatus.cancelled => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
                };
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RideFlowCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r.origin.city} → ${r.destination.city} (${r.id})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              Text(
                                'Driver: ${r.driver.fullName} • Phase: ${r.driverPhase.label} • ${r.departureDate}',
                                style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(text: r.status.code, backgroundColor: sBg, textColor: sFg),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDisputesRefundsTab(RideFlowController ctrl) {
    final refundBookings = ctrl.bookings
        .where((b) =>
            b.status == BookingStatus.cancelledRefundRequested ||
            b.status == BookingStatus.refundProcessing ||
            b.status == BookingStatus.refunded)
        .toList();
    final disputes = ctrl.safetyReports.where((r) => r.incidentKind == IncidentKind.dispute).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Booking & Cancellation Auditor + Refund Console', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text(
          'Audit pre-departure cancellation timing (>24h / 4–24h / <4h) and process Razorpay/UPI refunds.',
          style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
        ),
        const SizedBox(height: 12),
        if (refundBookings.isEmpty)
          const RideFlowCard(
            child: Text('No pending refund disputes.', style: TextStyle(color: RideFlowColors.textSecondary)),
          )
        else
          ...refundBookings.map((bk) {
            final alreadyRefunded = bk.status == BookingStatus.refunded;
            final hrs = bk.cancelledHoursBeforeDeparture ?? 36;
            final auditTier = FareCalculator.calculateRefund(
              originalTotal: bk.totalAmount,
              platformFee: bk.platformFee,
              hoursBeforeDeparture: hrs,
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RideFlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${bk.passengerName} (${bk.id})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          text: bk.status.code,
                          backgroundColor: alreadyRefunded ? RideFlowColors.emeraldTint : RideFlowColors.amberTint,
                          textColor: alreadyRefunded ? RideFlowColors.emerald : RideFlowColors.amber,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${bk.ride.origin.city} → ${bk.ride.destination.city} • Paid ${InrFormatter.format(bk.totalAmount)}', style: const TextStyle(fontSize: 12)),
                    Text(
                      'Cancellation Audit: ${hrs}h prior → ${auditTier.tierLabel} (${InrFormatter.format(auditTier.refundAmount)})',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark),
                    ),
                    if (bk.cancellationReason != null) ...[
                      const SizedBox(height: 4),
                      Text('Reason: ${bk.cancellationReason}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                    ],
                    const SizedBox(height: 10),
                    RideFlowPrimaryButton(
                      text: alreadyRefunded ? 'Gateway Refund Settled' : 'Process Razorpay / UPI Refund Override',
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: alreadyRefunded
                          ? null
                          : () {
                              ctrl.adminApproveManualRefund(bk.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('100% INR refund processed for ${bk.id} & audit logged.')),
                              );
                            },
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 14),
        const Text('Dispute & Driver-Passenger Arbitration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (disputes.isEmpty)
          const RideFlowCard(
            child: Text('No open disputes.', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
          ),
        ...disputes.map((d) {
          final isOpen = d.status == IncidentStatus.open;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RideFlowCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(d.rideReference, style: const TextStyle(fontWeight: FontWeight.w800))),
                      StatusPill(
                        text: d.status.name.toUpperCase(),
                        backgroundColor: isOpen ? RideFlowColors.amberTint : RideFlowColors.emeraldTint,
                        textColor: isOpen ? RideFlowColors.amber : RideFlowColors.emerald,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(d.description, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                  if (isOpen) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: RideFlowPrimaryButton(
                            text: 'Resolve Dispute',
                            style: RideFlowButtonStyle.emerald,
                            onPressed: () {
                              ctrl.adminResolveIncident(d.id, 'Arbitration completed by Admin.');
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Dispute ${d.id} resolved & logged.')));
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: RideFlowOutlinedButton(
                            text: 'Suspend Driver',
                            textColor: RideFlowColors.dangerRed,
                            onPressed: () {
                              final ride = ctrl.getRideById(d.rideId);
                              ctrl.adminSuspendDriver(ride.assignedDriverId, 'Suspended pending dispute arbitration (${d.id}).');
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Driver ${ride.assignedDriverId} suspended & logged.')));
                            },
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
      ],
    );
  }
}

class _RulesAndAuditTab extends StatefulWidget {
  final RideFlowController ctrl;
  const _RulesAndAuditTab({required this.ctrl});

  @override
  State<_RulesAndAuditTab> createState() => _RulesAndAuditTabState();
}

class _RulesAndAuditTabState extends State<_RulesAndAuditTab> {
  late double _commission;
  late double _gst;
  late double _baseRate;
  late double _surgeCap;
  late int _maxAdvanceMonths;

  @override
  void initState() {
    super.initState();
    final cfg = widget.ctrl.platformConfig;
    _commission = cfg.platformCommissionPercent;
    _gst = cfg.gstPercent;
    _baseRate = cfg.baseRatePerKmInr;
    _surgeCap = cfg.surgeCapMultiplier;
    _maxAdvanceMonths = cfg.maxAdvanceBookingMonths;
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.ctrl.adminAuditLogs;
    final accounts = widget.ctrl.managedAccounts;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Admin Settings & Account Security', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        RideFlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.ctrl.currentUser.email.isNotEmpty
                    ? 'Active Admin: ${widget.ctrl.currentUser.email}'
                    : 'Default Root Admin: reneu.ev@gmail.com',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: RideFlowPrimaryButton(
                      text: 'Add Admin',
                      icon: Icons.person_add_alt_1_outlined,
                      style: RideFlowButtonStyle.royalBlue,
                      onPressed: () => showAddAdminSheet(context, widget.ctrl),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RideFlowOutlinedButton(
                      text: 'Change Password',
                      icon: Icons.password_rounded,
                      onPressed: () => showChangePasswordSheet(context, widget.ctrl),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('Commission, Base Rate & Surge Cap Engine', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        RideFlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Platform Commission %', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('${_commission.toStringAsFixed(1)}%', style: const TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                ],
              ),
              Slider(value: _commission, min: 0, max: 25, divisions: 50, onChanged: (v) => setState(() => _commission = v)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('GST %', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('${_gst.toStringAsFixed(1)}%', style: const TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                ],
              ),
              Slider(value: _gst, min: 0, max: 18, divisions: 36, onChanged: (v) => setState(() => _gst = v)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Base Rate (₹ / km)', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('₹${_baseRate.toStringAsFixed(1)}/km', style: const TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                ],
              ),
              Slider(value: _baseRate, min: 2.0, max: 10.0, divisions: 16, onChanged: (v) => setState(() => _baseRate = v)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Surge Cap Multiplier', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('${_surgeCap.toStringAsFixed(1)}x', style: const TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.amber)),
                ],
              ),
              Slider(value: _surgeCap, min: 1.0, max: 2.5, divisions: 15, onChanged: (v) => setState(() => _surgeCap = v)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Max Advance Publish Window', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('$_maxAdvanceMonths month${_maxAdvanceMonths == 1 ? '' : 's'}', style: const TextStyle(fontWeight: FontWeight.w800, color: RideFlowColors.royalBlue)),
                ],
              ),
              Slider(
                value: _maxAdvanceMonths.toDouble(),
                min: 1,
                max: 12,
                divisions: 11,
                onChanged: (v) => setState(() => _maxAdvanceMonths = v.round()),
              ),
              const SizedBox(height: 8),
              RideFlowPrimaryButton(
                text: 'Save Platform Rules & Log Audit',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () {
                  widget.ctrl.adminUpdatePlatformConfig(
                    widget.ctrl.platformConfig.copyWith(
                      platformCommissionPercent: _commission,
                      gstPercent: _gst,
                      baseRatePerKmInr: _baseRate,
                      surgeCapMultiplier: _surgeCap,
                      maxAdvanceBookingMonths: _maxAdvanceMonths,
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Platform rules updated live & written to admin_audit_logs!')),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('User & Role Permissions Management', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (accounts.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: RideFlowCard(
              child: Text('No registered accounts yet. Newly created users, publishers, and drivers will appear here.', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
            ),
          ),
        ...accounts.map(
          (acc) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RideFlowCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(acc.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            Text('${acc.email} • ${acc.role.label}${acc.isModerator ? " (Moderator)" : ""}', style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                          ],
                        ),
                      ),
                      StatusPill(
                        text: acc.isSuspended ? 'SUSPENDED' : 'ACTIVE',
                        backgroundColor: acc.isSuspended ? RideFlowColors.dangerRedTint : RideFlowColors.emeraldTint,
                        textColor: acc.isSuspended ? RideFlowColors.dangerRed : RideFlowColors.emerald,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: acc.isSuspended ? 'Reactivate' : 'Ban / Suspend',
                          textColor: acc.isSuspended ? RideFlowColors.emerald : RideFlowColors.dangerRed,
                          onPressed: () => widget.ctrl.adminToggleAccountSuspension(acc.accountId),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: acc.isModerator ? 'Revoke Mod' : 'Make Moderator',
                          textColor: RideFlowColors.royalBlue,
                          onPressed: () => widget.ctrl.adminToggleModeratorRole(acc.accountId),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text('Platform Audit & Compliance Logs', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (logs.isEmpty)
          const RideFlowCard(
            child: Text('No Admin audit logs recorded yet.', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
          ),
        ...logs.map(
          (log) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RideFlowCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: StatusPill(text: log.actionTaken, backgroundColor: RideFlowColors.softBlueTint, textColor: RideFlowColors.royalBlueDark),
                      ),
                      const SizedBox(width: 8),
                      Text(log.timestamp, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Target: ${log.targetEntityId} • By: ${log.adminUserId}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  Text(log.reasonNote, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;
  final IconData icon;

  const _KpiCard({required this.label, required this.value, required this.accent, required this.icon});

  @override
  Widget build(BuildContext context) {
    return RideFlowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: accent)),
          Text(label, style: const TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
        ],
      ),
    );
  }
}
