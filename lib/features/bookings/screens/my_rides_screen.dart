import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/ride_model.dart';
import '../../../services/maps_service.dart';
import '../../../services/razorpay_checkout_service.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../rides/providers/ride_providers.dart';

class MyRidesScreen extends ConsumerStatefulWidget {
  const MyRidesScreen({super.key});

  @override
  ConsumerState<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends ConsumerState<MyRidesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _razorpay = RazorpayCheckoutService();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _razorpay.dispose();
    super.dispose();
  }

  Future<void> _payForBooking(BookingModel booking) async {
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final repo = ref.read(bookingRepositoryProvider);
    try {
      final orderData = await repo.createRazorpayOrder(booking.id);
      _razorpay.openCheckout(
        keyId: orderData['keyId'] as String,
        orderId: orderData['orderId'] as String,
        amountInPaise: (orderData['amount'] as num).toInt(),
        customerName: profile?.fullName ?? booking.passengerName,
        customerEmail: profile?.email ?? '',
        customerPhone: profile?.phone ?? '',
        description: 'RideFlow: ${booking.fromCity} → ${booking.toCity}',
        onSuccess: (res) async {
          await repo.verifyRazorpaySignature(
            bookingId: booking.id,
            razorpayOrderId: res.orderId ?? (orderData['orderId'] as String),
            razorpayPaymentId: res.paymentId ?? '',
            razorpaySignature: res.signature ?? '',
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Payment confirmed! Your seat is locked.'),
              backgroundColor: AppColors.success,
            ),
          );
        },
        onFailure: (err) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Payment failed: ${err.message ?? 'Cancelled'}'),
              backgroundColor: AppColors.error,
            ),
          );
        },
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _cancelBooking(BookingModel booking) async {
    final reasonCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Refunds follow RideFlow policy: 100% refund >24h before departure, 50% between 2–24h, and non-refundable within 2h.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Cancellation reason'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Ride')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm Cancel'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final result = await ref.read(bookingRepositoryProvider).cancelBooking(
            bookingId: booking.id,
            reason: reasonCtrl.text.trim().isEmpty
                ? 'Cancelled by user'
                : reasonCtrl.text.trim(),
          );
      if (!mounted) return;
      final refund = result['refundAmount'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Booking cancelled. Refund initiated: ₹$refund'),
          backgroundColor: AppColors.tealAccent,
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _openReviewDialog(BookingModel booking) async {
    int rating = 5;
    final commentCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Rate Your Trip'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  return IconButton(
                    icon: Icon(
                      star <= rating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 32,
                    ),
                    onPressed: () => setStateDialog(() => rating = star),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Share your experience',
                  hintText: 'Punctual, safe driving, clean car...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit Review')),
          ],
        ),
      ),
    );
    if (submitted != true) return;

    try {
      await ref.read(chatSocialRepositoryProvider).submitReview(
            bookingId: booking.id,
            rating: rating,
            comment: commentCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Thank you! Your review has been published.'),
          backgroundColor: AppColors.success,
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _shareDriverLiveLocation(String rideId) async {
    final pos = await MapsService().getCurrentLocation();
    if (pos == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enable GPS permission to broadcast live trip location.')),
      );
      return;
    }
    await ref.read(rideRepositoryProvider).updateDriverLiveLocation(
          rideId: rideId,
          lat: pos.latitude,
          lng: pos.longitude,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Live GPS location updated for booked passengers!'),
        backgroundColor: AppColors.tealAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(firebaseAuthStateProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Rides')),
        body: AppEmptyState(
          icon: Icons.luggage_outlined,
          title: 'Sign in to view your trips',
          subtitle: 'Manage upcoming bookings, payment receipts, and published rides.',
          actionLabel: 'Sign In',
          onAction: () => context.push('/login'),
        ),
      );
    }

    final passengerBookings = ref.watch(passengerBookingsProvider);
    final driverRides = ref.watch(driverRidesProvider);
    final driverBookings = ref.watch(driverBookingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Rides'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'As Passenger'),
            Tab(text: 'As Driver'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // PASSENGER TAB
          passengerBookings.when(
            loading: () => const AppLoadingView(),
            error: (e, _) => AppErrorState(message: e.toString()),
            data: (bookings) {
              if (bookings.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.airline_seat_recline_normal,
                  title: 'No passenger bookings yet',
                  subtitle: 'Search available rides and reserve your seat in seconds.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: bookings.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, idx) {
                  final b = bookings[idx];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${b.fromCity} → ${b.toCity}',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                ),
                              ),
                              Chip(
                                label: Text(
                                  b.statusLabel,
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          Text('Departure: ${Formatters.dateTime(b.departureTime)}'),
                          Text('Driver: ${b.driverName} • ${b.seatsBooked} seat(s)'),
                          Text(
                            'Total: ${Formatters.currency(b.totalAmount)} (${b.paymentStatus.name.toUpperCase()})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (b.razorpayPaymentId != null)
                            Text(
                              'Receipt ID: ${b.razorpayPaymentId}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () => context.push('/ride/${b.rideId}'),
                                child: const Text('View Trip'),
                              ),
                              if (b.canPayNow)
                                FilledButton(
                                  onPressed: () => _payForBooking(b),
                                  child: Text('Pay ${Formatters.currency(b.totalAmount)}'),
                                ),
                              if (b.canCancel)
                                TextButton(
                                  onPressed: () => _cancelBooking(b),
                                  child: const Text('Cancel', style: TextStyle(color: AppColors.error)),
                                ),
                              if (b.status == BookingStatus.completed && !b.passengerReviewed)
                                FilledButton.tonal(
                                  onPressed: () => _openReviewDialog(b),
                                  child: const Text('Rate Driver'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),

          // DRIVER TAB
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Pending Passenger Requests
              driverBookings.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (requests) {
                  final pending = requests
                      .where((b) => b.status == BookingStatus.pending)
                      .toList();
                  if (pending.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pending Passenger Requests (${pending.length})',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      ...pending.map((req) => Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${req.passengerName} requested ${req.seatsBooked} seat(s)',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  Text('${req.fromCity} → ${req.toCity}'),
                                  if (req.noteToDriver.isNotEmpty)
                                    Text('Note: "${req.noteToDriver}"',
                                        style: const TextStyle(fontStyle: FontStyle.italic)),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () => ref
                                              .read(bookingRepositoryProvider)
                                              .respondToBookingRequest(
                                                bookingId: req.id,
                                                accept: true,
                                              ),
                                          child: const Text('Accept'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => ref
                                              .read(bookingRepositoryProvider)
                                              .respondToBookingRequest(
                                                bookingId: req.id,
                                                accept: false,
                                                rejectionReason: 'Declined by driver',
                                              ),
                                          child: const Text('Reject'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )),
                      const SizedBox(height: 16),
                    ],
                  );
                },
              ),

              const Text(
                'My Published Rides',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              driverRides.when(
                loading: () => const AppLoadingView(),
                error: (e, _) => AppErrorState(message: e.toString()),
                data: (rides) {
                  if (rides.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.directions_car_outlined,
                      title: 'No published rides',
                      subtitle: 'Tap the Publish tab to offer seats on your next drive.',
                    );
                  }
                  return Column(
                    children: rides.map((ride) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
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
                                  Chip(label: Text(ride.status.name.toUpperCase())),
                                ],
                              ),
                              Text('Departure: ${Formatters.dateTime(ride.departureTime)}'),
                              Text(
                                'Seats: ${ride.availableSeats}/${ride.totalSeats} available • ${Formatters.currency(ride.pricePerSeat)}/seat',
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => context.push('/ride/${ride.id}'),
                                    child: const Text('Details'),
                                  ),
                                  if (ride.status == RideStatus.upcoming)
                                    FilledButton(
                                      onPressed: () => ref
                                          .read(rideRepositoryProvider)
                                          .updateRideLifecycleStatus(
                                            rideId: ride.id,
                                            newStatus: RideStatus.active,
                                          ),
                                      child: const Text('Start Trip'),
                                    ),
                                  if (ride.status == RideStatus.active) ...[
                                    FilledButton.tonal(
                                      onPressed: () => _shareDriverLiveLocation(ride.id),
                                      child: const Text('Share Live GPS'),
                                    ),
                                    FilledButton(
                                      onPressed: () => ref
                                          .read(rideRepositoryProvider)
                                          .updateRideLifecycleStatus(
                                            rideId: ride.id,
                                            newStatus: RideStatus.completed,
                                          ),
                                      child: const Text('Complete Trip'),
                                    ),
                                  ],
                                  if (ride.status == RideStatus.upcoming)
                                    TextButton(
                                      onPressed: () => ref
                                          .read(rideRepositoryProvider)
                                          .updateRideLifecycleStatus(
                                            rideId: ride.id,
                                            newStatus: RideStatus.cancelled,
                                          ),
                                      child: const Text('Cancel Ride',
                                          style: TextStyle(color: AppColors.error)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
