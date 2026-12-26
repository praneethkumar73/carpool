import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../models/rideflow_models.dart';
import 'rideflow_theme.dart';

/// Custom vector onboarding artwork matching Atlas Screens 02, 03 (₹), and 04.
class OnboardingIllustration extends StatelessWidget {
  final int pageIndex;
  const OnboardingIllustration({super.key, required this.pageIndex});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      height: 220,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: RideFlowColors.softBlueTint.withValues(alpha: 0.75),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(180, 180),
            painter: _OnboardingPainter(pageIndex),
          ),
          if (pageIndex == 1)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                '₹',
                style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          if (pageIndex == 2)
            Positioned(
              right: 26,
              bottom: 26,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RideFlowColors.emerald,
                  border: Border.all(color: Colors.white, width: 3.5),
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 26),
              ),
            ),
        ],
      ),
    );
  }
}

class _OnboardingPainter extends CustomPainter {
  final int pageIndex;
  _OnboardingPainter(this.pageIndex);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (pageIndex == 0) {
      // Two travelers conversing
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.25, h * 0.12, w * 0.28, h * 0.16), const Radius.circular(10)),
        Paint()..color = RideFlowColors.skyAccent.withValues(alpha: 0.35),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.48, h * 0.20, w * 0.26, h * 0.14), const Radius.circular(10)),
        Paint()..color = RideFlowColors.royalBlue.withValues(alpha: 0.28),
      );
      canvas.drawCircle(Offset(w * 0.30, h * 0.44), w * 0.08, Paint()..color = RideFlowColors.deepNavy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.54, w * 0.20, h * 0.28), const Radius.circular(16)),
        Paint()..color = RideFlowColors.royalBlue,
      );
      canvas.drawCircle(Offset(w * 0.70, h * 0.44), w * 0.08, Paint()..color = RideFlowColors.deepNavy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.60, h * 0.54, w * 0.20, h * 0.28), const Radius.circular(16)),
        Paint()..color = RideFlowColors.deepNavy,
      );
      canvas.drawLine(
        Offset(w * 0.14, h * 0.86),
        Offset(w * 0.86, h * 0.86),
        Paint()
          ..color = RideFlowColors.skyAccent
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
    } else if (pageIndex == 1) {
      // Eco rupee bag + leaves
      canvas.drawOval(
        Rect.fromLTWH(w * 0.68, h * 0.16, w * 0.22, h * 0.14),
        Paint()..color = RideFlowColors.emerald.withValues(alpha: 0.85),
      );
      canvas.drawOval(
        Rect.fromLTWH(w * 0.10, h * 0.26, w * 0.18, h * 0.12),
        Paint()..color = RideFlowColors.skyAccent.withValues(alpha: 0.6),
      );
      canvas.drawCircle(Offset(w * 0.5, h * 0.54), w * 0.27, Paint()..color = RideFlowColors.emerald);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.37, h * 0.24, w * 0.26, h * 0.10), const Radius.circular(8)),
        Paint()..color = const Color(0xFF059669),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.14, h * 0.74, w * 0.22, h * 0.15), const Radius.circular(10)),
        Paint()..color = RideFlowColors.royalBlue,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.30, h * 0.76, w * 0.44, h * 0.11), const Radius.circular(12)),
        Paint()..color = const Color(0xFFFDBA74),
      );
    } else {
      // Trio of verified members
      canvas.drawCircle(Offset(w * 0.25, h * 0.40), w * 0.11, Paint()..color = RideFlowColors.skyAccent);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.13, h * 0.53, w * 0.24, h * 0.26), const Radius.circular(16)),
        Paint()..color = RideFlowColors.royalBlue.withValues(alpha: 0.75),
      );
      canvas.drawCircle(Offset(w * 0.75, h * 0.40), w * 0.11, Paint()..color = RideFlowColors.skyAccent);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.63, h * 0.53, w * 0.24, h * 0.26), const Radius.circular(16)),
        Paint()..color = RideFlowColors.royalBlue.withValues(alpha: 0.75),
      );
      canvas.drawCircle(Offset(w * 0.50, h * 0.36), w * 0.13, Paint()..color = RideFlowColors.deepNavy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.34, h * 0.51, w * 0.32, h * 0.32), const Radius.circular(18)),
        Paint()..color = RideFlowColors.deepNavy,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OnboardingPainter oldDelegate) => oldDelegate.pageIndex != pageIndex;
}

class VehicleShowcaseGraphic extends StatelessWidget {
  final double width;
  final double height;
  const VehicleShowcaseGraphic({super.key, this.width = 200, this.height = 110});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(width, height), painter: _VehiclePainter());
  }
}

class _VehiclePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawOval(
      Rect.fromLTWH(w * 0.10, h * 0.76, w * 0.80, h * 0.14),
      Paint()..color = const Color(0x220F172A),
    );
    final body = Path()
      ..moveTo(w * 0.12, h * 0.66)
      ..lineTo(w * 0.15, h * 0.50)
      ..lineTo(w * 0.30, h * 0.44)
      ..lineTo(w * 0.42, h * 0.24)
      ..lineTo(w * 0.68, h * 0.24)
      ..lineTo(w * 0.80, h * 0.46)
      ..lineTo(w * 0.90, h * 0.52)
      ..lineTo(w * 0.90, h * 0.68)
      ..lineTo(w * 0.12, h * 0.68)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFE2E8F0));
    canvas.drawPath(
      body,
      Paint()
        ..color = RideFlowColors.deepNavy
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );

    final cabin = Path()
      ..moveTo(w * 0.35, h * 0.44)
      ..lineTo(w * 0.44, h * 0.29)
      ..lineTo(w * 0.65, h * 0.29)
      ..lineTo(w * 0.75, h * 0.44)
      ..close();
    canvas.drawPath(cabin, Paint()..color = RideFlowColors.deepNavy.withValues(alpha: 0.82));

    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.82, h * 0.53, w * 0.07, h * 0.05), const Radius.circular(4)),
      Paint()..color = RideFlowColors.royalBlue,
    );

    final wheelR = h * 0.14;
    for (final cx in [w * 0.28, w * 0.73]) {
      canvas.drawCircle(Offset(cx, h * 0.69), wheelR, Paint()..color = RideFlowColors.midnightNavy);
      canvas.drawCircle(Offset(cx, h * 0.69), wheelR * 0.52, Paint()..color = const Color(0xFFCBD5E1));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Interactive top-down car cabin seat selector matching Atlas Screen 24.
class TopDownSeatSelector extends StatelessWidget {
  final List<SeatSlot> seats;
  final Set<String> selectedSeatIds;
  final ValueChanged<String> onToggleSeat;

  const TopDownSeatSelector({
    super.key,
    required this.seats,
    required this.selectedSeatIds,
    required this.onToggleSeat,
  });

  @override
  Widget build(BuildContext context) {
    final rowsByIndex = <int, List<SeatSlot>>{};
    for (final seat in seats) {
      rowsByIndex.putIfAbsent(seat.row, () => []).add(seat);
    }
    final sortedRowKeys = rowsByIndex.keys.toList()..sort();
    for (final k in sortedRowKeys) {
      rowsByIndex[k]!.sort((a, b) => a.column.compareTo(b.column));
    }
    final extraRows = sortedRowKeys.length > 2 ? sortedRowKeys.length - 2 : 0;
    final cabinWidth = 236.0;
    final cabinHeight = 325.0 + extraRows * 74.0;

    return SizedBox(
      width: cabinWidth,
      height: cabinHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size(cabinWidth, cabinHeight), painter: _CarChassisPainter()),
          Padding(
            padding: EdgeInsets.only(
              top: extraRows > 0 ? 92 : 102,
              bottom: extraRows > 0 ? 64 : 72,
              left: 26,
              right: 26,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: sortedRowKeys.map((rowKey) {
                final rowSeats = rowsByIndex[rowKey]!;
                final alignment = rowSeats.length == 1
                    ? (rowSeats.first.column >= 2
                        ? MainAxisAlignment.end
                        : rowSeats.first.column == 1
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start)
                    : MainAxisAlignment.spaceBetween;
                return Row(
                  mainAxisAlignment: alignment,
                  children: rowSeats
                      .map((s) => _SeatTile(
                            seat: s,
                            isSelected: selectedSeatIds.contains(s.seatId),
                            onTap: () => onToggleSeat(s.seatId),
                          ))
                      .toList(),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarChassisPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.06, h * 0.03, w * 0.88, h * 0.94), const Radius.circular(56)),
      Paint()..color = const Color(0xFFE2E8F0),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.10, h * 0.06, w * 0.80, h * 0.88), const Radius.circular(48)),
      Paint()..color = const Color(0xFFF8FAFC),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.18, h * 0.15, w * 0.64, h * 0.13), const Radius.circular(18)),
      Paint()..color = RideFlowColors.deepNavy.withValues(alpha: 0.14),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.78, w * 0.60, h * 0.09), const Radius.circular(14)),
      Paint()..color = RideFlowColors.deepNavy.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.06, h * 0.03, w * 0.88, h * 0.94), const Radius.circular(56)),
      Paint()
        ..color = RideFlowColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SeatTile extends StatelessWidget {
  final SeatSlot seat;
  final bool isSelected;
  final VoidCallback onTap;

  const _SeatTile({required this.seat, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isSelectable = seat.status == SeatStatus.available || isSelected;
    final bg = switch (seat.status) {
      SeatStatus.driver => const Color(0xFFCBD5E1),
      SeatStatus.booked => const Color(0xFF94A3B8),
      _ => isSelected ? RideFlowColors.royalBlue : Colors.white,
    };
    final fg = (isSelected || seat.status != SeatStatus.available) ? Colors.white : RideFlowColors.deepNavy;
    final statusLabel = switch (seat.status) {
      SeatStatus.driver => 'Driver seat',
      SeatStatus.booked => 'Booked',
      _ => isSelected ? 'Selected' : 'Available',
    };

    return Semantics(
      label: seat.status == SeatStatus.driver
          ? 'Driver seat'
          : 'Seat ${seat.seatId}, ${seat.label}, $statusLabel',
      button: isSelectable,
      selected: isSelected,
      child: GestureDetector(
        onTap: isSelectable ? onTap : null,
        child: Container(
          width: 48,
          height: 54,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? RideFlowColors.royalBlueDark : RideFlowColors.border,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(seat.status == SeatStatus.driver ? Icons.directions_car : Icons.event_seat, color: fg, size: 20),
              Text(
                seat.status == SeatStatus.driver ? 'DRV' : seat.seatId,
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Live interactive street map (CartoDB Voyager / OpenStreetMap via flutter_map).
/// Works immediately with zero Google Billing requirements across Screens 13, 14, 20, and 48!
class InteractiveRideMap extends StatelessWidget {
  final double originLat;
  final double originLng;
  final double destLat;
  final double destLng;
  final bool showPickupHalo;
  final bool showRouteLine;
  final bool showCarPins;
  final bool showLiveNavMarker;
  final List<String> carPrices;
  final int selectedCarIndex;
  final ValueChanged<int>? onCarPinClick;
  final void Function(double lat, double lng)? onMapTap;

  const InteractiveRideMap({
    super.key,
    this.originLat = 19.0653,
    this.originLng = 72.8687,
    this.destLat = 18.5308,
    this.destLng = 73.8475,
    this.showPickupHalo = false,
    this.showRouteLine = true,
    this.showCarPins = false,
    this.showLiveNavMarker = false,
    this.carPrices = const ['₹550', '₹680', '₹420'],
    this.selectedCarIndex = 0,
    this.onCarPinClick,
    this.onMapTap,
  });

  @override
  Widget build(BuildContext context) {
    final origin = LatLng(originLat, originLng);
    final dest = LatLng(destLat, destLng);
    final mid = LatLng((originLat + destLat) / 2 + 0.05, (originLng + destLng) / 2 - 0.04);
    final center = showPickupHalo ? origin : LatLng((originLat + destLat) / 2, (originLng + destLng) / 2);

    final markers = <Marker>[];

    if (showPickupHalo) {
      markers.add(
        Marker(
          point: origin,
          width: 36,
          height: 36,
          child: const Icon(Icons.location_on, color: RideFlowColors.royalBlue, size: 36),
        ),
      );
    }

    if (showRouteLine) {
      markers.addAll([
        Marker(
          point: origin,
          width: 22,
          height: 22,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RideFlowColors.deepNavy,
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
        ),
        Marker(
          point: dest,
          width: 34,
          height: 34,
          child: const Icon(Icons.location_on, color: RideFlowColors.dangerRed, size: 34),
        ),
      ]);
    }

    if (showCarPins && carPrices.isNotEmpty) {
      final spots = [
        LatLng(originLat + (destLat - originLat) * 0.25, originLng + (destLng - originLng) * 0.25),
        mid,
        LatLng(originLat + (destLat - originLat) * 0.78, originLng + (destLng - originLng) * 0.78),
      ];
      for (var i = 0; i < min(carPrices.length, 3); i++) {
        final active = i == selectedCarIndex;
        markers.add(
          Marker(
            point: spots[i],
            width: 78,
            height: 32,
            child: GestureDetector(
              onTap: () => onCarPinClick?.call(i),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? RideFlowColors.royalBlue : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: active ? RideFlowColors.royalBlue : RideFlowColors.border),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 6, offset: const Offset(0, 2)),
                  ],
                ),
                child: Text(
                  carPrices[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : RideFlowColors.deepNavy,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    if (showLiveNavMarker) {
      markers.add(
        Marker(
          point: mid,
          width: 44,
          height: 44,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RideFlowColors.royalBlue,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(color: RideFlowColors.royalBlue.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: 4),
              ],
            ),
            child: const Icon(Icons.navigation, color: Colors.white, size: 22),
          ),
        ),
      );
    }

    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: showPickupHalo ? 13.0 : 9.2,
        onTap: (_, latLng) => onMapTap?.call(latLng.latitude, latLng.longitude),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
          subdomains: const ['a', 'b', 'c', 'd'],
          userAgentPackageName: 'com.carpool',
        ),
        if (showPickupHalo)
          CircleLayer(
            circles: [
              CircleMarker(
                point: origin,
                radius: 1200,
                useRadiusInMeter: true,
                color: RideFlowColors.royalBlue.withValues(alpha: 0.16),
                borderColor: RideFlowColors.royalBlue,
                borderStrokeWidth: 2,
              ),
            ],
          ),
        if (showRouteLine)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [origin, mid, dest],
                color: RideFlowColors.royalBlue,
                strokeWidth: 4.5,
              ),
            ],
          ),
        MarkerLayer(markers: markers),
      ],
    );
  }
}

/// Smooth blue area + line chart matching Atlas Screen 36 (Driver Dashboard Earnings).
class EarningsAreaChart extends StatelessWidget {
  final List<DailyEarningPoint> points;
  const EarningsAreaChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 118,
          child: CustomPaint(painter: _EarningsChartPainter(points)),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: points
              .map((p) => Text(p.label, style: const TextStyle(fontSize: 11, color: RideFlowColors.textMuted)))
              .toList(),
        ),
      ],
    );
  }
}

class _EarningsChartPainter extends CustomPainter {
  final List<DailyEarningPoint> points;
  _EarningsChartPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = points.map((e) => e.amount).reduce(max).clamp(1.0, double.infinity);
    final stepX = size.width / max(points.length - 1, 1);

    final gridPaint = Paint()
      ..color = RideFlowColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final coords = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = i * stepX;
      final y = size.height - ((points[i].amount / maxVal) * size.height * 0.85) - size.height * 0.08;
      coords.add(Offset(x, y));
    }

    final line = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      final prev = coords[i - 1];
      final curr = coords[i];
      final midX = (prev.dx + curr.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fill = Path.from(line)
      ..lineTo(coords.last.dx, size.height)
      ..lineTo(coords.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [RideFlowColors.royalBlue.withValues(alpha: 0.26), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = RideFlowColors.royalBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    for (final pt in coords) {
      canvas.drawCircle(pt, 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(pt, 3.0, Paint()..color = RideFlowColors.royalBlue);
    }
  }

  @override
  bool shouldRepaint(covariant _EarningsChartPainter oldDelegate) => true;
}
