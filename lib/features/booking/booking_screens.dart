import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/rideflow_models.dart';
import '../../core/services/fare_calculator.dart';
import '../../core/state/rideflow_controller.dart';
import '../../core/theme/rideflow_theme.dart';
import '../../core/theme/rideflow_widgets.dart';
import '../../services/whatsapp_helper.dart';

/// Screen 25: Booking Request Form
class BookingRequestFormScreen extends ConsumerStatefulWidget {
  final String rideId;
  final List<String> seatIds;

  const BookingRequestFormScreen({super.key, required this.rideId, required this.seatIds});

  @override
  ConsumerState<BookingRequestFormScreen> createState() => _BookingRequestFormScreenState();
}

class _BookingRequestFormScreenState extends ConsumerState<BookingRequestFormScreen> {
  final _noteCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  bool _agreed = true;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final ride = ctrl.getRideById(widget.rideId);
    final seats = widget.seatIds.isEmpty ? ['P1'] : widget.seatIds;
    final fare = FareCalculator.calculate(
      pricePerSeat: ride.pricePerSeat,
      seatCount: seats.length,
      commissionPercent: ctrl.platformConfig.platformCommissionPercent,
      gstPercent: ctrl.platformConfig.gstPercent,
    );

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Booking Request Form', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RideFlowTextField(controller: _noteCtrl, label: 'Preferences Note', placeholder: 'Pickup landmark or instructions'),
                const SizedBox(height: 16),
                RideFlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Review Details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text('${ride.origin.city} → ${ride.destination.city}', style: const TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                      Text('${ride.departureDate} • ${ride.departureTime}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                      const SizedBox(height: 6),
                      Text('Driver: ${ride.driver.fullName} • Seats: ${seats.join(', ')}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                      const Divider(height: 20),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Estimated Total', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 8),
                          Text(InrFormatter.format(fare.totalAmount), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RideFlowTextField(controller: _msgCtrl, label: 'Trip & Luggage Details', placeholder: 'Message to driver...', maxLines: 3),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: _agreed,
                  onChanged: (v) => setState(() => _agreed = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  activeColor: RideFlowColors.royalBlue,
                  title: const Text('I agree to RideFlow Terms and Privacy Policy', style: TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: 'Proceed to Checkout & Payment',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: _agreed
                    ? () async {
                        try {
                          await ctrl.createBooking(
                            rideId: ride.id,
                            seatIds: seats,
                            pickupNote: _noteCtrl.text,
                            messageToDriver: _msgCtrl.text,
                          );
                          if (!context.mounted) return;
                          context.push('/payment-method');
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(e.toString().replaceFirst('Bad state: ', '')),
                              backgroundColor: RideFlowColors.dangerRed,
                            ),
                          );
                        }
                      }
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 26: Booking Status Pending
class BookingStatusPendingScreen extends ConsumerStatefulWidget {
  const BookingStatusPendingScreen({super.key});

  @override
  ConsumerState<BookingStatusPendingScreen> createState() => _BookingStatusPendingScreenState();
}

class _BookingStatusPendingScreenState extends ConsumerState<BookingStatusPendingScreen> {
  int _secs = 20 * 3600 + 5 * 60 + 40;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secs > 0 && mounted) setState(() => _secs--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = (_secs ~/ 3600).toString().padLeft(2, '0');
    final m = ((_secs % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (_secs % 60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(height: 16),
                  Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.softBlueTint),
                        child: const Icon(Icons.hourglass_top_rounded, color: RideFlowColors.royalBlue, size: 36),
                      ),
                      const SizedBox(height: 20),
                      const Text('Waiting for Driver', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      const Text(
                        'Waiting for driver confirmation on your booking request.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: RideFlowColors.textSecondary),
                      ),
                      const SizedBox(height: 28),
                      Text('$h:${m}h ${s}s', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: RideFlowColors.deepNavy)),
                      const Text('Time remaining', style: TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Column(
                    children: [
                      RideFlowPrimaryButton(
                        text: 'Simulate Driver Approval',
                        style: RideFlowButtonStyle.royalBlue,
                        onPressed: () {
                          final active = ref.read(rideFlowProvider).activeBooking;
                          if (active != null) ref.read(rideFlowProvider).approveBooking(active.id);
                          context.push('/booking-confirmed');
                        },
                      ),
                      const SizedBox(height: 10),
                      RideFlowOutlinedButton(
                        text: 'Cancel Request',
                        textColor: RideFlowColors.textSecondary,
                        onPressed: () => context.push('/booking-cancellation'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 27: Booking Confirmed
class BookingConfirmedScreen extends ConsumerStatefulWidget {
  const BookingConfirmedScreen({super.key});

  @override
  ConsumerState<BookingConfirmedScreen> createState() => _BookingConfirmedScreenState();
}

class _BookingConfirmedScreenState extends ConsumerState<BookingConfirmedScreen> {
  bool _shared = false;

  @override
  Widget build(BuildContext context) {
    final bk = ref.watch(rideFlowProvider).activeBooking;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 16),
              Column(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.emerald),
                    child: const Icon(Icons.check, color: Colors.white, size: 46),
                  ),
                  const SizedBox(height: 22),
                  const Text('Booking Confirmed', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    bk != null ? 'Your seat on ${bk.ride.origin.city} → ${bk.ride.destination.city} is confirmed.' : 'Your seat booking is confirmed.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RideFlowColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  RideFlowCard(
                    color: RideFlowColors.background,
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        children: [
                          const Text('4-DIGIT BOARDING OTP (SHOW TO DRIVER)', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                            decoration: BoxDecoration(
                              color: RideFlowColors.softBlueTint,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: RideFlowColors.royalBlue),
                            ),
                            child: Text(
                              bk?.boardingOtp ?? '----',
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 8, color: RideFlowColors.royalBlueDark),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text('TICKET / PASS CODE', style: TextStyle(fontSize: 11, color: RideFlowColors.textMuted, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                            bk?.passCode ?? '-',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 2, color: RideFlowColors.deepNavy),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: _shared ? 'Shared!' : 'Share Ride',
                          icon: Icons.share_outlined,
                          onPressed: () async {
                            final msg = bk != null
                                ? 'RideFlow Trip: ${bk.ride.origin.city} -> ${bk.ride.destination.city} on ${bk.ride.departureDate} at ${bk.ride.departureTime} with ${bk.ride.driver.fullName} (${bk.ride.vehicle.displayName} • ${bk.ride.vehicle.licensePlate}). Pass: ${bk.passCode}.'
                                : 'Join my carpool trip on RideFlow!';
                            await WhatsAppHelper.shareText(msg);
                            if (mounted) setState(() => _shared = true);
                          },
                        ),
                      ),
                      if (bk != null && bk.ride.driver.phone.trim().isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: RideFlowPrimaryButton(
                            text: 'WhatsApp Driver',
                            icon: Icons.chat_outlined,
                            style: RideFlowButtonStyle.emerald,
                            onPressed: () async {
                              await WhatsAppHelper.openChat(
                                phone: bk.ride.driver.phone,
                                message: 'Hi ${bk.ride.driver.fullName}, I booked ${bk.seatIds.length} seat(s) on your RideFlow trip (${bk.ride.origin.city} -> ${bk.ride.destination.city}, ${bk.ride.departureTime}). Pickup note: ${bk.pickupNote.isEmpty ? bk.ride.origin.name : bk.pickupNote}. My Boarding OTP is ${bk.boardingOtp}.',
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Column(
                children: [
                  RideFlowPrimaryButton(
                    text: 'Live Tracking, Chat & SOS',
                    icon: Icons.navigation_outlined,
                    style: RideFlowButtonStyle.royalBlue,
                    onPressed: bk == null ? null : () => context.push('/driver/active-trip/${bk.rideId}'),
                  ),
                  const SizedBox(height: 8),
                  RideFlowOutlinedButton(
                    text: 'My Trips & Boarding OTP',
                    onPressed: () => context.push('/passenger-trips'),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: TextButton(
                          onPressed: () => context.push('/booking-cancellation'),
                          child: const Text('Cancel Ride Request', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: RideFlowColors.dangerRed)),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/home'),
                        child: const Text('Home', style: TextStyle(color: RideFlowColors.textSecondary)),
                      ),
                    ],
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

/// Screen 28: Payment Method Selection
class PaymentMethodSelectionScreen extends ConsumerWidget {
  const PaymentMethodSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final selected = ctrl.selectedPaymentMethod;
    final icons = {
      PaymentMethodType.creditCard: Icons.credit_card_rounded,
      PaymentMethodType.upi: Icons.qr_code_2_rounded,
      PaymentMethodType.googlePay: Icons.account_balance_wallet_outlined,
      PaymentMethodType.wallet: Icons.wallet_rounded,
      PaymentMethodType.cash: Icons.payments_outlined,
    };

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Payment Method', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Select Payment Method', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                ...PaymentMethodType.values.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SelectableOptionCard(
                      title: m.label,
                      subtitle: m.subtitle,
                      selected: selected == m,
                      icon: icons[m],
                      onTap: () => ctrl.setPaymentMethod(m),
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
                text: 'Continue to Checkout',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: () => context.push('/payment-checkout'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 29: Payment Checkout (in ₹)
class PaymentCheckoutScreen extends ConsumerWidget {
  const PaymentCheckoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final bk = ctrl.activeBooking;
    final subtotal = bk?.seatPriceTotal ?? 0.0;
    final fee = bk?.platformFee ?? 0.0;
    final tax = bk?.taxAmount ?? 0.0;
    final total = bk?.totalAmount ?? 0.0;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Payment Checkout', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                RideFlowCard(
                  child: Column(
                    children: [
                      _CheckRow('Ride Fare', InrFormatter.format(subtotal)),
                      const SizedBox(height: 10),
                      _CheckRow('Platform Fee', InrFormatter.format(fee)),
                      const SizedBox(height: 10),
                      const _CheckRow('Discount Code', '-₹0.00'),
                      const Divider(height: 22),
                      _CheckRow('Total', InrFormatter.format(subtotal + fee), bold: true),
                      const SizedBox(height: 10),
                      _CheckRow('GST & Rider Protection', InrFormatter.format(tax)),
                      const Divider(height: 22),
                      _CheckRow('Total Amount', InrFormatter.format(total), bold: true, highlight: true),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                RideFlowCard(
                  onTap: () => context.pop(),
                  child: Row(
                    children: [
                      const Icon(Icons.credit_card, color: RideFlowColors.royalBlue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ctrl.selectedPaymentMethod.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(ctrl.selectedPaymentMethod.subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                          ],
                        ),
                      ),
                      const Text('Change', style: TextStyle(color: RideFlowColors.royalBlue, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: ctrl.simulatePaymentFailure,
                  onChanged: ctrl.setSimulatePaymentFailure,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Simulate declined UPI/card (test failure screen)', style: TextStyle(fontSize: 12, color: RideFlowColors.textMuted)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: RideFlowPrimaryButton(
                text: bk != null && bk.status != BookingStatus.pendingPayment
                    ? 'Already Paid (${bk.status.label})'
                    : 'Payment  •  ${InrFormatter.format(total)}',
                style: RideFlowButtonStyle.deepNavy,
                onPressed: (bk == null || bk.status != BookingStatus.pendingPayment)
                    ? null
                    : () => context.push('/payment-processing'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  final String label;
  final String val;
  final bool bold;
  final bool highlight;
  const _CheckRow(this.label, this.val, {this.bold = false, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: bold ? RideFlowColors.textPrimary : RideFlowColors.textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            val,
            textAlign: TextAlign.end,
            style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: highlight ? 18 : 14, color: highlight ? RideFlowColors.deepNavy : RideFlowColors.textPrimary),
          ),
        ),
      ],
    );
  }
}

/// Screen 30: Payment Processing (Deep Navy Dark Screen + Glowing Ring)
class PaymentProcessingScreen extends ConsumerStatefulWidget {
  const PaymentProcessingScreen({super.key});

  @override
  ConsumerState<PaymentProcessingScreen> createState() => _PaymentProcessingScreenState();
}

class _PaymentProcessingScreenState extends ConsumerState<PaymentProcessingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
    Future.microtask(() async {
      final ok = await ref.read(rideFlowProvider).processPayment();
      if (!mounted) return;
      context.pushReplacement(ok ? '/payment-success' : '/payment-failure');
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RideFlowColors.midnightNavy,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _anim,
                      builder: (_, __) => CustomPaint(
                        size: const Size(116, 116),
                        painter: _RingPainter(_anim.value * 2 * pi),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text('Payment Processing', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(
                      'Please wait while we securely authorize your ₹ transaction...',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 34),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_user, color: RideFlowColors.emerald, size: 18),
                    const SizedBox(width: 8),
                    Text('Secure Payment', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double angle;
  _RingPainter(this.angle);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawArc(rect, 0, 2 * pi, false, Paint()..color = RideFlowColors.royalBlue.withValues(alpha: 0.2)..style = PaintingStyle.stroke..strokeWidth = 10);
    canvas.drawArc(rect, angle, 4.1, false, Paint()..color = RideFlowColors.skyAccent..style = PaintingStyle.stroke..strokeWidth = 10..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => true;
}

/// Screen 31: Payment Success
class PaymentSuccessScreen extends ConsumerWidget {
  const PaymentSuccessScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final res = ctrl.lastPaymentResult;
    final bk = ctrl.activeBooking;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.emerald),
                    child: const Icon(Icons.check, color: Colors.white, size: 44),
                  ),
                  const SizedBox(height: 18),
                  const Text('Payment Success', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text('Your INR payment succeeded and your 4-digit Boarding OTP has been issued.', textAlign: TextAlign.center, style: TextStyle(color: RideFlowColors.textSecondary)),
                  const SizedBox(height: 18),
                  RideFlowCard(
                    color: RideFlowColors.softBlueTint,
                    borderColor: RideFlowColors.royalBlue,
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BOARDING OTP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlue)),
                              Text('Share with Driver at pickup', style: TextStyle(fontSize: 11, color: RideFlowColors.textSecondary)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          bk?.boardingOtp ?? '----',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 5, color: RideFlowColors.deepNavy),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  RideFlowCard(
                    child: Column(
                      children: [
                        _CheckRow('Amount Paid', InrFormatter.format(res?.amount ?? 0.0), bold: true),
                        const SizedBox(height: 8),
                        _CheckRow('Transaction ID', res?.transactionId ?? '-'),
                        const SizedBox(height: 8),
                        _CheckRow('Method', res?.method.label ?? 'UPI / Razorpay'),
                        const SizedBox(height: 8),
                        _CheckRow('Date', res?.timestamp ?? '-'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Column(
                children: [
                  RideFlowPrimaryButton(
                    text: 'View E-Ticket & Live Tracking',
                    icon: Icons.confirmation_number_outlined,
                    style: RideFlowButtonStyle.royalBlue,
                    onPressed: () => context.push('/booking-confirmed'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: 'Cancel Ride',
                          textColor: RideFlowColors.dangerRed,
                          onPressed: () => context.push('/booking-cancellation'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RideFlowOutlinedButton(
                          text: 'Transactions',
                          onPressed: () => context.push('/transactions'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TextButton(onPressed: () => context.go('/home'), child: const Text('Back to Home')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen 32: Payment Failure
class PaymentFailureScreen extends ConsumerWidget {
  const PaymentFailureScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res = ref.watch(rideFlowProvider).lastPaymentResult;

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: RideFlowColors.dangerRed),
                    child: const Icon(Icons.close, color: Colors.white, size: 46),
                  ),
                  const SizedBox(height: 24),
                  const Text('Payment Failure', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    res?.errorMessage ?? 'Transaction declined. Please retry or choose another UPI/card option.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RideFlowColors.textSecondary),
                  ),
                  const SizedBox(height: 32),
                  RideFlowPrimaryButton(text: 'Retry', style: RideFlowButtonStyle.royalBlue, onPressed: () => context.pop()),
                  const SizedBox(height: 12),
                  RideFlowOutlinedButton(text: 'Support Shortcut', onPressed: () => context.push('/help')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 33: Transaction History
class TransactionHistoryScreen extends ConsumerWidget {
  const TransactionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txns = ref.watch(rideFlowProvider).transactions;
    final payments = txns.where((t) => t.type != TransactionType.refund).toList();
    final refunds = txns.where((t) => t.type == TransactionType.refund).toList();

    return Scaffold(
      backgroundColor: RideFlowColors.background,
      appBar: RideFlowAppBar(title: 'Transaction History', onBack: () => context.pop()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Past Payments', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          if (payments.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: RideFlowCard(
                child: Text('No payment transactions yet.', style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary)),
              ),
            ),
          ...payments.map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _TxnCard(txn: t, onTap: () => context.push('/refund/${t.id}')),
              )),
          const SizedBox(height: 12),
          const Text('Refunds', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          if (refunds.isEmpty)
            const RideFlowCard(
              child: Text('No refunds processed yet.', style: TextStyle(fontSize: 13, color: RideFlowColors.textSecondary)),
            ),
          ...refunds.map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _TxnCard(txn: t, onTap: () => context.push('/refund/${t.id}')),
              )),
        ],
      ),
    );
  }
}

class _TxnCard extends StatelessWidget {
  final PaymentTransaction txn;
  final VoidCallback onTap;
  const _TxnCard({required this.txn, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isRefund = txn.type == TransactionType.refund;
    return RideFlowCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: isRefund ? RideFlowColors.softBlueTint : RideFlowColors.surfaceVariant,
            child: Icon(isRefund ? Icons.replay : Icons.receipt_long, color: isRefund ? RideFlowColors.royalBlue : RideFlowColors.deepNavy, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(txn.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('${txn.subtitle} • ${txn.date}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isRefund ? '+' : ''}${InrFormatter.format(txn.amount)}',
                style: TextStyle(fontWeight: FontWeight.w800, color: isRefund ? RideFlowColors.emerald : RideFlowColors.textPrimary),
              ),
              Text(txn.status.label, style: TextStyle(fontSize: 11, color: isRefund ? RideFlowColors.royalBlue : RideFlowColors.emerald)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Screen 34: Refund Details
class RefundDetailsScreen extends ConsumerWidget {
  final String txnId;
  const RefundDetailsScreen({super.key, required this.txnId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refund = ref.watch(rideFlowProvider).getRefundDetail(txnId);

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Refund Details', onBack: () => context.pop()),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          RideFlowCard(
            child: Column(
              children: [
                _CheckRow('Policy Tier', refund.policyTierLabel),
                const SizedBox(height: 8),
                _CheckRow('Original Fare', InrFormatter.format(refund.originalFare)),
                const SizedBox(height: 8),
                _CheckRow('Cancellation Fee', '-${InrFormatter.format(refund.cancellationFee)}'),
                const Divider(height: 20),
                _CheckRow('Total Refund', InrFormatter.format(refund.refundAmount), bold: true, highlight: true),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('Timeline', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          RideFlowCard(
            child: Column(
              children: List.generate(refund.timeline.length, (i) {
                final step = refund.timeline[i];
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        CircleAvatar(radius: 7, backgroundColor: step.isCompleted ? RideFlowColors.emerald : RideFlowColors.royalBlue),
                        if (i < refund.timeline.length - 1) Container(width: 2, height: 42, color: RideFlowColors.border),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(step.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(step.subtitle, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                            Text(step.timestamp, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          RideFlowCard(
            child: Row(
              children: [
                const Icon(Icons.credit_card, color: RideFlowColors.deepNavy),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Original Payment Method', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(refund.paymentMethodLabel, style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 35: Booking Cancellation
class BookingCancellationScreen extends ConsumerStatefulWidget {
  const BookingCancellationScreen({super.key});

  @override
  ConsumerState<BookingCancellationScreen> createState() => _BookingCancellationScreenState();
}

class _BookingCancellationScreenState extends ConsumerState<BookingCancellationScreen> {
  CancellationReason _reason = CancellationReason.changeOfPlans;
  int _hoursBeforeDeparture = 36;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(rideFlowProvider);
    final bk = ctrl.activeBooking ?? ctrl.bookings.firstOrNull;
    if (bk == null) {
      return Scaffold(
        backgroundColor: RideFlowColors.surface,
        appBar: RideFlowAppBar(title: 'Booking Cancellation', onBack: () => context.pop()),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('No active booking to cancel.', style: TextStyle(color: RideFlowColors.textSecondary)),
          ),
        ),
      );
    }
    final preview = FareCalculator.calculateRefund(
      originalTotal: bk.totalAmount,
      platformFee: bk.platformFee,
      hoursBeforeDeparture: _hoursBeforeDeparture,
    );

    return Scaffold(
      backgroundColor: RideFlowColors.surface,
      appBar: RideFlowAppBar(title: 'Booking Cancellation', onBack: () => context.pop()),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Select a reason for cancelling your booking.', style: TextStyle(color: RideFlowColors.textSecondary)),
                const SizedBox(height: 14),
                const Text('Cancellation Reason', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...CancellationReason.values.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SelectableOptionCard(
                      title: r.label,
                      selected: _reason == r,
                      onTap: () => setState(() => _reason = r),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('3-Tier Cancellation Window', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('>24h prior (100% - fee)'),
                      selected: _hoursBeforeDeparture == 36,
                      onSelected: (_) => setState(() => _hoursBeforeDeparture = 36),
                    ),
                    ChoiceChip(
                      label: const Text('4–24h prior (50%)'),
                      selected: _hoursBeforeDeparture == 12,
                      onSelected: (_) => setState(() => _hoursBeforeDeparture = 12),
                    ),
                    ChoiceChip(
                      label: const Text('<4h prior (0%)'),
                      selected: _hoursBeforeDeparture == 2,
                      onSelected: (_) => setState(() => _hoursBeforeDeparture = 2),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                RideFlowCard(
                  color: RideFlowColors.background,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Refund Preview (${preview.tierLabel})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const SizedBox(height: 8),
                      _CheckRow('Original Paid', InrFormatter.format(bk.totalAmount)),
                      const SizedBox(height: 4),
                      _CheckRow('Deduction / Fee', '-${InrFormatter.format(preview.cancellationFee)}'),
                      const Divider(height: 16),
                      _CheckRow('Estimated Refund', InrFormatter.format(preview.refundAmount), bold: true, highlight: true),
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
                text: 'Confirm Cancellation (${InrFormatter.format(preview.refundAmount)} Refund)',
                style: RideFlowButtonStyle.dangerRed,
                onPressed: () {
                  final refund = ref.read(rideFlowProvider).cancelActiveBooking(
                        _reason,
                        hoursBeforeDeparture: _hoursBeforeDeparture,
                      );
                  if (refund != null) {
                    context.push('/refund/${refund.transactionId}');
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

/// Section 3.1: Segmented Passenger Trip History (Upcoming, Completed, Cancelled)
/// Displays 4-Digit Boarding OTP, Live Map Tracking, Floating SOS Alert & Refund/Review shortcuts.
class PassengerTripHistoryScreen extends ConsumerWidget {
  const PassengerTripHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(rideFlowProvider);
    final upcoming = ctrl.bookings
        .where((b) => b.status == BookingStatus.pendingPayment || b.status == BookingStatus.confirmed || b.status == BookingStatus.checkedIn)
        .toList();
    final completed = ctrl.bookings.where((b) => b.status == BookingStatus.completed).toList();
    final cancelled = ctrl.bookings
        .where((b) =>
            b.status == BookingStatus.cancelledRefundRequested ||
            b.status == BookingStatus.refundProcessing ||
            b.status == BookingStatus.refunded ||
            b.status == BookingStatus.declined)
        .toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: RideFlowColors.background,
        appBar: AppBar(
          backgroundColor: RideFlowColors.surface,
          foregroundColor: RideFlowColors.textPrimary,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.pop(),
          ),
          title: const Text('My Trips & Boarding OTP', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          bottom: TabBar(
            labelColor: RideFlowColors.royalBlue,
            unselectedLabelColor: RideFlowColors.textSecondary,
            indicatorColor: RideFlowColors.royalBlue,
            tabs: [
              Tab(text: 'Upcoming (${upcoming.length})'),
              Tab(text: 'Completed (${completed.length})'),
              Tab(text: 'Cancelled (${cancelled.length})'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: RideFlowColors.dangerRed,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.sos_rounded),
          label: const Text('SOS Alert', style: TextStyle(fontWeight: FontWeight.w800)),
          onPressed: () {
            final rideId = upcoming.isNotEmpty ? upcoming.first.rideId : (ctrl.rides.firstOrNull?.id ?? '');
            ctrl.triggerSos(rideId: rideId);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('SOS telemetry transmitted to Admin Incident Console & emergency contacts!')),
            );
            context.push('/emergency');
          },
        ),
        body: TabBarView(
          children: [
            _TripListTab(bookings: upcoming, tabKind: 'upcoming'),
            _TripListTab(bookings: completed, tabKind: 'completed'),
            _TripListTab(bookings: cancelled, tabKind: 'cancelled'),
          ],
        ),
      ),
    );
  }
}

class _TripListTab extends ConsumerWidget {
  final List<Booking> bookings;
  final String tabKind;
  const _TripListTab({required this.bookings, required this.tabKind});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(rideFlowProvider);
    if (bookings.isEmpty) {
      return Center(
        child: Text('No $tabKind trips yet.', style: const TextStyle(color: RideFlowColors.textSecondary)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      itemCount: bookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final bk = bookings[i];
        final (bg, fg) = switch (bk.status) {
          BookingStatus.confirmed || BookingStatus.checkedIn || BookingStatus.completed => (RideFlowColors.emeraldTint, RideFlowColors.emerald),
          BookingStatus.pendingPayment || BookingStatus.refundProcessing || BookingStatus.cancelledRefundRequested => (RideFlowColors.amberTint, RideFlowColors.amber),
          BookingStatus.refunded => (RideFlowColors.softBlueTint, RideFlowColors.royalBlue),
          BookingStatus.declined => (RideFlowColors.dangerRedTint, RideFlowColors.dangerRed),
        };

        return RideFlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${bk.ride.origin.city} → ${bk.ride.destination.city}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  StatusPill(text: bk.status.code, backgroundColor: bg, textColor: fg),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${bk.ride.departureDate} • ${bk.ride.departureTime} • Seats: ${bk.seatIds.join(', ')}',
                style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              Text(
                'Driver: ${bk.ride.driver.fullName} • ${bk.ride.vehicle.displayName} (${bk.ride.vehicle.licensePlate})',
                style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary),
              ),
              const SizedBox(height: 10),
              if (tabKind == 'upcoming') ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: RideFlowColors.softBlueTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RideFlowColors.softBlueBorder),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('4-Digit Boarding OTP', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: RideFlowColors.royalBlueDark)),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        bk.boardingOtp,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 4, color: RideFlowColors.deepNavy),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: RideFlowPrimaryButton(
                        text: 'Track Live',
                        icon: Icons.navigation_outlined,
                        style: RideFlowButtonStyle.royalBlue,
                        onPressed: () => context.push('/driver/active-trip/${bk.rideId}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RideFlowOutlinedButton(
                        text: 'WhatsApp',
                        icon: Icons.chat_outlined,
                        textColor: RideFlowColors.emerald,
                        onPressed: () async {
                          final driverPhone = bk.ride.driver.phone.trim().isNotEmpty
                              ? bk.ride.driver.phone
                              : WhatsAppHelper.supportPhone;
                          await WhatsAppHelper.openChat(
                            phone: driverPhone,
                            message: 'Hi ${bk.ride.driver.fullName}, checking in for our RideFlow trip (${bk.ride.origin.city} -> ${bk.ride.destination.city}, ${bk.ride.departureTime}). My 4-digit Boarding OTP is ${bk.boardingOtp}.',
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RideFlowOutlinedButton(
                        text: 'Cancel',
                        textColor: RideFlowColors.dangerRed,
                        onPressed: () {
                          ctrl.activeBooking = bk;
                          context.push('/booking-cancellation');
                        },
                      ),
                    ),
                  ],
                ),
              ] else if (tabKind == 'completed') ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Paid: ${InrFormatter.format(bk.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Row(
                      children: [
                        TextButton.icon(
                          icon: const Icon(Icons.star_outline_rounded, size: 18),
                          label: const Text('Rate'),
                          onPressed: () => context.push('/write-review'),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.flag_outlined, size: 18, color: RideFlowColors.dangerRed),
                          label: const Text('Dispute', style: TextStyle(color: RideFlowColors.dangerRed)),
                          onPressed: () => context.push('/report'),
                        ),
                      ],
                    ),
                  ],
                ),
              ] else ...[
                if (bk.cancellationReason != null)
                  Text('Reason: ${bk.cancellationReason}', style: const TextStyle(fontSize: 12, color: RideFlowColors.textSecondary)),
                const SizedBox(height: 8),
                RideFlowOutlinedButton(
                  text: 'View Refund Status',
                  onPressed: () => context.push('/refund/RFD-774109'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
