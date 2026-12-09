import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/ride_model.dart';
import '../../../services/razorpay_checkout_service.dart';
import '../../authentication/providers/auth_providers.dart';
import '../providers/ride_providers.dart';

class RideDetailScreen extends ConsumerStatefulWidget {
  const RideDetailScreen({super.key, required this.rideId});
  final String rideId;

  @override
  ConsumerState<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends ConsumerState<RideDetailScreen> {
  final _razorpayService = RazorpayCheckoutService();
  bool _bookingInProgress = false;

  @override
  void dispose() {
    _razorpayService.dispose();
    super.dispose();
  }

  Future<void> _openGoogleMapsNavigation(RideModel ride) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&origin=${ride.origin.lat},${ride.origin.lng}'
      '&destination=${ride.destination.lat},${ride.destination.lng}&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _startChatWithDriver(RideModel ride) async {
    final user = ref.read(firebaseAuthStateProvider).valueOrNull;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    if (user == null) {
      context.push('/login');
      return;
    }
    if (user.uid == ride.driverId) return;

    final convId = await ref.read(chatSocialRepositoryProvider).getOrCreateConversation(
          rideId: ride.id,
          rideTitle: '${ride.origin.city} → ${ride.destination.city}',
          currentUid: user.uid,
          currentUserName: profile?.fullName ?? user.displayName ?? 'Passenger',
          otherUid: ride.driverId,
          otherUserName: ride.driverName,
        );
    if (!mounted) return;
    context.push('/chat/$convId');
  }

  Future<void> _showReportDialog(RideModel ride) async {
    final uid = ref.read(firebaseAuthStateProvider).valueOrNull?.uid;
    if (uid == null) {
      context.push('/login');
      return;
    }
    String selectedReason = 'Suspicious pricing or policy violation';
    final detailsCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Ride'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: selectedReason,
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                  value: 'Suspicious pricing or policy violation',
                  child: Text('Commercial / unfair pricing'),
                ),
                DropdownMenuItem(
                  value: 'Fake or misleading vehicle details',
                  child: Text('Misleading vehicle info'),
                ),
                DropdownMenuItem(
                  value: 'Safety concern',
                  child: Text('Safety concern'),
                ),
              ],
              onChanged: (v) => selectedReason = v ?? selectedReason,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: detailsCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Additional details',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit Report')),
        ],
      ),
    );

    if (submitted == true) {
      await ref.read(chatSocialRepositoryProvider).submitReport(
            reporterId: uid,
            targetType: 'ride',
            targetId: ride.id,
            reason: selectedReason,
            details: detailsCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report received. Our safety team will review it.')),
      );
    }
  }

  void _openBookingSheet(RideModel ride) {
    final user = ref.read(firebaseAuthStateProvider).valueOrNull;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    if (user == null) {
      context.push('/login');
      return;
    }
    if (user.uid == ride.driverId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot book your own ride.')),
      );
      return;
    }

    int seats = 1;
    final pickupCtrl = TextEditingController(text: ride.origin.name);
    final dropCtrl = TextEditingController(text: ride.destination.name);
    final noteCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final baseFare = ride.pricePerSeat * seats;
            final platformFee =
                (baseFare * (AppConstants.defaultPlatformFeePercent / 100)).round();
            final totalPayable = baseFare + platformFee;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      ride.instantBooking ? 'Instant Seat Booking' : 'Request Seat Approval',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text('Seats required:', style: TextStyle(fontWeight: FontWeight.w600)),
                        const Spacer(),
                        IconButton(
                          onPressed: seats > 1 ? () => setSheetState(() => seats--) : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$seats', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        IconButton(
                          onPressed: seats < ride.availableSeats
                              ? () => setSheetState(() => seats++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: pickupCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Preferred Pickup Point',
                        prefixIcon: Icon(Icons.trip_origin),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: dropCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Preferred Drop-off Point',
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Message to driver (optional)',
                        hintText: 'e.g. Carrying 1 small backpack',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          _FareRow(
                            label: '${Formatters.currency(ride.pricePerSeat)} × $seats seat(s)',
                            value: Formatters.currency(baseFare),
                          ),
                          const SizedBox(height: 6),
                          _FareRow(
                            label: 'RideFlow service & safety fee (10%)',
                            value: Formatters.currency(platformFee),
                          ),
                          const Divider(height: 18),
                          _FareRow(
                            label: 'Total Payable (INR)',
                            value: Formatters.currency(totalPayable),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _bookingInProgress
                          ? null
                          : () async {
                              Navigator.of(ctx).pop();
                              await _submitBookingFlow(
                                ride: ride,
                                seats: seats,
                                pickup: pickupCtrl.text.trim(),
                                dropoff: dropCtrl.text.trim(),
                                note: noteCtrl.text.trim(),
                                customerName: profile?.fullName ?? 'Passenger',
                                customerEmail: profile?.email ?? user.email ?? '',
                                customerPhone: profile?.phone ?? '',
                              );
                            },
                      child: Text(
                        ride.instantBooking
                            ? 'Reserve & Pay ${Formatters.currency(totalPayable)}'
                            : 'Send Booking Request',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitBookingFlow({
    required RideModel ride,
    required int seats,
    required String pickup,
    required String dropoff,
    required String note,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
  }) async {
    setState(() => _bookingInProgress = true);
    try {
      final repo = ref.read(bookingRepositoryProvider);
      final bookingResult = await repo.requestBooking(
        rideId: ride.id,
        seats: seats,
        pickupPoint: pickup,
        dropoffPoint: dropoff,
        noteToDriver: note,
      );

      final bookingId = bookingResult['bookingId'] as String;
      final isInstant = bookingResult['instant'] == true;

      if (!isInstant) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking request sent! Pay once the driver accepts.'),
            backgroundColor: AppColors.tealAccent,
          ),
        );
        return;
      }

      // Instant booking -> Create Razorpay Order via Cloud Function & open UPI/Card Checkout
      final orderData = await repo.createRazorpayOrder(bookingId);
      _razorpayService.openCheckout(
        keyId: orderData['keyId'] as String,
        orderId: orderData['orderId'] as String,
        amountInPaise: (orderData['amount'] as num).toInt(),
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone,
        description: 'RideFlow: ${ride.origin.city} to ${ride.destination.city}',
        onSuccess: (response) async {
          try {
            await repo.verifyRazorpaySignature(
              bookingId: bookingId,
              razorpayOrderId: response.orderId ?? (orderData['orderId'] as String),
              razorpayPaymentId: response.paymentId ?? '',
              razorpaySignature: response.signature ?? '',
            );
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Payment verified & seat confirmed!'),
                backgroundColor: AppColors.success,
              ),
            );
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Payment captured; awaiting server confirmation: $e'),
                backgroundColor: AppColors.warning,
              ),
            );
          }
        },
        onFailure: (failure) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Payment not completed: ${failure.message ?? 'Cancelled'}'),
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
    } finally {
      if (mounted) setState(() => _bookingInProgress = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rideAsync = ref.watch(singleRideProvider(widget.rideId));
    final currentUid = ref.watch(firebaseAuthStateProvider).valueOrNull?.uid;

    return rideAsync.when(
      loading: () => const Scaffold(body: AppLoadingView(message: 'Loading trip details...')),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Ride Details')),
        body: AppErrorState(message: err.toString()),
      ),
      data: (ride) {
        if (ride == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Ride Details')),
            body: const AppEmptyState(
              icon: Icons.wrong_location_outlined,
              title: 'Ride not found',
              subtitle: 'This ride may have been cancelled or removed by the driver.',
            ),
          );
        }

        final isOwnRide = currentUid == ride.driverId;

        return Scaffold(
          appBar: AppBar(
            title: Text('${ride.origin.city} → ${ride.destination.city}'),
            actions: [
              IconButton(
                tooltip: 'Share trip',
                icon: const Icon(Icons.share_outlined),
                onPressed: () {
                  Share.share(
                    'Join my RideFlow carpool from ${ride.origin.city} to ${ride.destination.city} '
                    'on ${Formatters.dateTime(ride.departureTime)} for ${Formatters.currency(ride.pricePerSeat)}/seat!',
                  );
                },
              ),
              IconButton(
                tooltip: 'Report ride',
                icon: const Icon(Icons.flag_outlined),
                onPressed: () => _showReportDialog(ride),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Date & Fare Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            Formatters.dateFull(ride.departureTime),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: AppColors.navyPrimary,
                            ),
                          ),
                          Text(
                            '${Formatters.currency(ride.pricePerSeat)} / seat',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: AppColors.tealAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _TimelineStop(
                        time: Formatters.time12h(ride.departureTime),
                        title: ride.origin.city,
                        subtitle: ride.origin.address,
                        color: AppColors.tealAccent,
                      ),
                      for (final stop in ride.stops)
                        _TimelineStop(
                          time: 'Stop',
                          title: stop.city,
                          subtitle: stop.address,
                          color: AppColors.warning,
                        ),
                      _TimelineStop(
                        time: Formatters.time12h(ride.estimatedArrivalTime),
                        title: ride.destination.city,
                        subtitle: ride.destination.address,
                        color: AppColors.navyPrimary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Distance: ${ride.distanceKm.toStringAsFixed(1)} km • Est. duration: ${Formatters.durationMinutes(ride.estimatedDurationMinutes)} • ${ride.availableSeats} of ${ride.totalSeats} seats available',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Embedded Route Map Preview + External Navigation
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SizedBox(
                      height: 180,
                      child: GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: LatLng(
                            (ride.origin.lat + ride.destination.lat) / 2,
                            (ride.origin.lng + ride.destination.lng) / 2,
                          ),
                          zoom: 7.5,
                        ),
                        markers: {
                          Marker(
                            markerId: const MarkerId('origin'),
                            position: LatLng(ride.origin.lat, ride.origin.lng),
                            infoWindow: InfoWindow(title: ride.origin.name),
                          ),
                          Marker(
                            markerId: const MarkerId('dest'),
                            position: LatLng(ride.destination.lat, ride.destination.lng),
                            infoWindow: InfoWindow(title: ride.destination.name),
                          ),
                          if (ride.driverLiveLat != null && ride.driverLiveLng != null)
                            Marker(
                              markerId: const MarkerId('driver_live'),
                              position: LatLng(ride.driverLiveLat!, ride.driverLiveLng!),
                              icon: BitmapDescriptor.defaultMarkerWithHue(
                                BitmapDescriptor.hueAzure,
                              ),
                              infoWindow: const InfoWindow(title: 'Driver Live Location'),
                            ),
                        },
                        polylines: {
                          Polyline(
                            polylineId: const PolylineId('route'),
                            color: AppColors.navyPrimary,
                            width: 4,
                            points: [
                              LatLng(ride.origin.lat, ride.origin.lng),
                              ...ride.stops.map((s) => LatLng(s.lat, s.lng)),
                              LatLng(ride.destination.lat, ride.destination.lng),
                            ],
                          ),
                        },
                        liteModeEnabled: true,
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.navigation_outlined, color: AppColors.navyPrimary),
                      title: const Text('Open Route in Google Maps'),
                      trailing: const Icon(Icons.open_in_new, size: 18),
                      onTap: () => _openGoogleMapsNavigation(ride),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Driver Profile Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.navyPrimary,
                            backgroundImage: ride.driverPhotoUrl != null
                                ? NetworkImage(ride.driverPhotoUrl!)
                                : null,
                            child: ride.driverPhotoUrl == null
                                ? Text(
                                    Formatters.initials(ride.driverName),
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      ride.driverName,
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                    ),
                                    if (ride.driverVerified) ...[
                                      const SizedBox(width: 8),
                                      const VerifiedBadge(),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ride.driverRating > 0
                                      ? '★ ${ride.driverRating.toStringAsFixed(1)} rating'
                                      : 'New verified driver',
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          if (!isOwnRide)
                            IconButton.filledTonal(
                              tooltip: 'Message Driver',
                              onPressed: () => _startChatWithDriver(ride),
                              icon: const Icon(Icons.chat_bubble_outline),
                            ),
                        ],
                      ),
                      if (ride.description.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          ride.description,
                          style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Vehicle & Travel Preferences
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Vehicle & Comfort Preferences',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.directions_car, color: AppColors.navyPrimary),
                        title: Text(ride.vehicleModel, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('Reg: ${ride.vehicleRegistrationMasked}'),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _PrefChip(
                            icon: Icons.ac_unit,
                            label: ride.preferences.acAvailable ? 'AC Available' : 'Non-AC',
                          ),
                          _PrefChip(
                            icon: Icons.luggage,
                            label: ride.preferences.luggageSize,
                          ),
                          _PrefChip(
                            icon: Icons.chat_outlined,
                            label: ride.preferences.chatLevel,
                          ),
                          _PrefChip(
                            icon: Icons.music_note,
                            label: ride.preferences.musicAllowed ? 'Music OK' : 'Quiet Ride',
                          ),
                          _PrefChip(
                            icon: Icons.smoke_free,
                            label: ride.preferences.smokingAllowed ? 'Smoking OK' : 'No Smoking',
                          ),
                          _PrefChip(
                            icon: Icons.pets,
                            label: ride.preferences.petsAllowed ? 'Pets OK' : 'No Pets',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 90),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: isOwnRide
                  ? OutlinedButton(
                      onPressed: () => context.pop(),
                      child: const Text('You are the driver of this ride'),
                    )
                  : FilledButton(
                      onPressed: ride.availableSeats > 0 && !_bookingInProgress
                          ? () => _openBookingSheet(ride)
                          : null,
                      child: Text(
                        ride.availableSeats <= 0
                            ? 'Ride Full'
                            : (ride.instantBooking
                                ? 'Book Instantly • ${Formatters.currency(ride.pricePerSeat)}'
                                : 'Request to Book • ${Formatters.currency(ride.pricePerSeat)}'),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _TimelineStop extends StatelessWidget {
  const _TimelineStop({
    required this.time,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final String time;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 66,
            child: Text(time, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          Icon(Icons.circle, size: 12, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrefChip extends StatelessWidget {
  const _PrefChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: AppColors.navyPrimary),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      backgroundColor: AppColors.background,
    );
  }
}

class _FareRow extends StatelessWidget {
  const _FareRow({required this.label, required this.value, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontSize: bold ? 15 : 13,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}
