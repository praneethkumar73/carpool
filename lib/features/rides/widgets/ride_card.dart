import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/models/ride_model.dart';

class RideCard extends StatelessWidget {
  const RideCard({
    super.key,
    required this.ride,
    required this.onTap,
  });

  final RideModel ride;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: Times, Route timeline & Price
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _RoutePointRow(
                          time: Formatters.time12h(ride.departureTime),
                          city: ride.origin.city,
                          point: ride.origin.name,
                          isOrigin: true,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 68, top: 2, bottom: 2),
                          child: Text(
                            '${Formatters.durationMinutes(ride.estimatedDurationMinutes)} • ${ride.distanceKm.toStringAsFixed(0)} km'
                            '${ride.stops.isNotEmpty ? ' • ${ride.stops.length} stop(s)' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        _RoutePointRow(
                          time: Formatters.time12h(ride.estimatedArrivalTime),
                          city: ride.destination.city,
                          point: ride.destination.name,
                          isOrigin: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.currency(ride.pricePerSeat),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navyPrimary,
                        ),
                      ),
                      const Text(
                        'per seat',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: ride.availableSeats > 0
                              ? AppColors.tealSoft
                              : const Color(0xFFFEE4E2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          ride.availableSeats > 0
                              ? '${ride.availableSeats} seat${ride.availableSeats > 1 ? 's' : ''} left'
                              : 'Full',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ride.availableSeats > 0
                                ? AppColors.tealAccent
                                : AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              // Bottom row: Driver info, vehicle & badges
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.navyPrimary,
                    backgroundImage: ride.driverPhotoUrl != null
                        ? NetworkImage(ride.driverPhotoUrl!)
                        : null,
                    child: ride.driverPhotoUrl == null
                        ? Text(
                            Formatters.initials(ride.driverName),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                ride.driverName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (ride.driverVerified) ...[
                              const SizedBox(width: 6),
                              const VerifiedBadge(compact: true),
                            ],
                            if (ride.driverRating > 0) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.star, size: 15, color: Colors.amber),
                              const SizedBox(width: 2),
                              Text(
                                ride.driverRating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ride.vehicleModel,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (ride.instantBooking)
                    Tooltip(
                      message: 'Instant Booking enabled',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF4FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bolt, size: 14, color: AppColors.navyPrimary),
                            SizedBox(width: 2),
                            Text(
                              'Instant',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navyPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _RoutePointRow extends StatelessWidget {
  const _RoutePointRow({
    required this.time,
    required this.city,
    required this.point,
    required this.isOrigin,
  });

  final String time;
  final String city;
  final String point;
  final bool isOrigin;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 62,
          child: Text(
            time,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
        Icon(
          isOrigin ? Icons.radio_button_checked : Icons.location_on,
          size: 16,
          color: isOrigin ? AppColors.tealAccent : AppColors.navyPrimary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            point.isNotEmpty && point.toLowerCase() != city.toLowerCase()
                ? '$city ($point)'
                : city,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
      ],
    );
  }
}
