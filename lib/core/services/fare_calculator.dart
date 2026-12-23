import 'package:intl/intl.dart';
import '../models/rideflow_models.dart';

class InrFormatter {
  static final _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final _whole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String format(double amount) => _currency.format(amount);
  static String formatWhole(double amount) => _whole.format(amount.round());
}

class FareCalculator {
  static FareBreakdown calculate({
    required double pricePerSeat,
    required int seatCount,
    double promoDiscount = 0,
    double commissionPercent = 10.0,
    double gstPercent = 5.0,
  }) {
    final count = seatCount < 1 ? 1 : seatCount;
    final subtotal = _round(pricePerSeat * count);
    final platformFee = _round(subtotal * (commissionPercent / 100.0));
    final tax = _round(subtotal * (gstPercent / 100.0));
    final appliedDiscount = promoDiscount > subtotal ? subtotal : promoDiscount;
    final total = _round((subtotal + platformFee + tax - appliedDiscount).clamp(0, double.infinity));

    return FareBreakdown(
      seatSubtotal: subtotal,
      platformFee: platformFee,
      promoDiscount: _round(appliedDiscount),
      taxAmount: tax,
      totalAmount: total,
    );
  }

  /// Section 3.1 Exact 3-Tier Refund Policy:
  /// - >24h prior: 100% minus processor/platform fee
  /// - 4–24h prior: 50% refund
  /// - <4h prior: 0% refund
  static ({double cancellationFee, double refundAmount, String tierLabel}) calculateRefund({
    required double originalTotal,
    required double platformFee,
    int hoursBeforeDeparture = 36,
  }) {
    if (hoursBeforeDeparture > 24) {
      final fee = _round(platformFee);
      final refund = _round((originalTotal - fee).clamp(0, double.infinity));
      return (
        cancellationFee: fee,
        refundAmount: refund,
        tierLabel: '>24h prior (100% minus processor fees)',
      );
    } else if (hoursBeforeDeparture >= 4) {
      final refund = _round(originalTotal * 0.5);
      final fee = _round(originalTotal - refund);
      return (
        cancellationFee: fee,
        refundAmount: refund,
        tierLabel: '4–24h prior (50% refund)',
      );
    } else {
      return (
        cancellationFee: _round(originalTotal),
        refundAmount: 0.0,
        tierLabel: '<4h prior (0% non-refundable)',
      );
    }
  }

  static List<Ride> filterAndSort(List<Ride> rides, SearchQuery query) {
    final f = query.filter;
    final filtered = rides.where((ride) {
      // Passengers only see published/ongoing rides (not drafts or awaiting_driver)
      final visible = ride.status == RideStatus.published || ride.status == RideStatus.ongoing;
      final matchesOrigin = query.origin == null ||
          ride.origin.city.toLowerCase().contains(query.origin!.city.toLowerCase()) ||
          ride.origin.name.toLowerCase().contains(query.origin!.name.toLowerCase());
      final matchesDest = query.destination == null ||
          ride.destination.city.toLowerCase().contains(query.destination!.city.toLowerCase()) ||
          ride.destination.name.toLowerCase().contains(query.destination!.name.toLowerCase());
      final matchesSeats = ride.availableSeats >= query.passengerCount;
      final matchesPrice = ride.pricePerSeat >= f.minPrice && ride.pricePerSeat <= f.maxPrice;
      final matchesVerified = !f.verifiedDriversOnly || ride.driver.verification.isFullyVerified;
      final matchesLuggage = f.luggageSize == null || ride.luggageSize == f.luggageSize;
      final matchesCarType = f.carTypes.isEmpty || f.carTypes.contains(ride.vehicle.carType);

      return visible &&
          matchesOrigin &&
          matchesDest &&
          matchesSeats &&
          matchesPrice &&
          matchesVerified &&
          matchesLuggage &&
          matchesCarType;
    }).toList();

    switch (query.sortOption) {
      case SortOption.cheapest:
        filtered.sort((a, b) => a.pricePerSeat.compareTo(b.pricePerSeat));
      case SortOption.earliest:
        filtered.sort((a, b) => a.departureTime.compareTo(b.departureTime));
      case SortOption.highestRating:
        filtered.sort((a, b) => b.driver.rating.compareTo(a.driver.rating));
      case SortOption.shortestRoute:
        filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    }
    return filtered;
  }

  static double _round(double value) => (value * 100).roundToDouble() / 100;
}
