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

  /// Strictly parses a ride date string (e.g. `Dec 20, 2026`, `2026-12-20`, `20 Dec 2026`, `20/12/2026`).
  /// Returns `null` for empty, whitespace, or malformed/nonexistent calendar dates (SRC-011 / SRC-020).
  static DateTime? parseRideDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    // ISO yyyy-MM-dd strict check
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final m = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      if (m < 1 || m > 12 || d < 1 || d > 31) return null;
      final dt = DateTime(y, m, d);
      return (dt.year == y && dt.month == m && dt.day == d) ? dt : null;
    }

    // Named month formats: `Dec 20, 2026`, `Dec 5, 2026`, `December 20, 2026`, `20 Dec 2026`
    for (final pattern in ['MMM d, yyyy', 'MMMM d, yyyy', 'd MMM yyyy', 'd MMMM yyyy', 'dd/MM/yyyy']) {
      try {
        final dt = DateFormat(pattern).parseStrict(trimmed);
        return DateTime(dt.year, dt.month, dt.day);
      } catch (_) {}
    }
    return null;
  }

  /// Strictly parses a departure time string into minutes since midnight `0..1439`.
  /// Supports `07:30 AM`, `9:00 PM`, `14:30`, `09:00`. Rejects empty, malformed, or out-of-range times like `25:61 PM` (SRC-012 / SRC-020).
  static int? parseTimeMinutes(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final match12 = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false).firstMatch(trimmed);
    if (match12 != null) {
      final hr12 = int.tryParse(match12.group(1)!);
      final min = int.tryParse(match12.group(2)!);
      final period = match12.group(3)!.toUpperCase();
      if (hr12 == null || min == null || hr12 < 1 || hr12 > 12 || min < 0 || min > 59) {
        return null;
      }
      var hr24 = hr12 % 12;
      if (period == 'PM') hr24 += 12;
      return hr24 * 60 + min;
    }

    final match24 = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(trimmed);
    if (match24 != null) {
      final hr24 = int.tryParse(match24.group(1)!);
      final min = int.tryParse(match24.group(2)!);
      if (hr24 == null || min == null || hr24 < 0 || hr24 > 23 || min < 0 || min > 59) {
        return null;
      }
      return hr24 * 60 + min;
    }

    return null;
  }

  static bool datesMatch(String a, String b) {
    final da = parseRideDate(a);
    final db = parseRideDate(b);
    if (da != null && db != null) {
      return da.year == db.year && da.month == db.month && da.day == db.day;
    }
    return a.trim().toLowerCase() == b.trim().toLowerCase();
  }

  static bool matchesTimePreference(String departureTime, TimePreference pref) {
    final mins = parseTimeMinutes(departureTime);
    if (mins == null) return false;
    return switch (pref) {
      TimePreference.morning => mins < 12 * 60, // 00:00 .. 11:59
      TimePreference.afternoon => mins >= 12 * 60 && mins < 17 * 60, // 12:00 .. 16:59
      TimePreference.evening => mins >= 17 * 60, // 17:00 .. 23:59
    };
  }

  static int _chronologicalSortKey(Ride r) {
    final d = parseRideDate(r.departureDate);
    final dayEpoch = d != null ? d.millisecondsSinceEpoch ~/ 86400000 : 0;
    final mins = parseTimeMinutes(r.departureTime) ?? 1440;
    return dayEpoch * 1441 + mins;
  }

  static List<Ride> filterAndSort(List<Ride> rides, SearchQuery query) {
    final f = query.filter;
    final hasDateFilter = query.date.trim().isNotEmpty;
    final filtered = rides.where((ride) {
      // Passengers only see published/ongoing rides (not drafts or awaiting_driver)
      final visible = ride.status == RideStatus.published || ride.status == RideStatus.ongoing;
      final matchesOrigin = query.origin == null ||
          ride.origin.city.toLowerCase().contains(query.origin!.city.toLowerCase()) ||
          ride.origin.name.toLowerCase().contains(query.origin!.name.toLowerCase());
      final matchesDest = query.destination == null ||
          ride.destination.city.toLowerCase().contains(query.destination!.city.toLowerCase()) ||
          ride.destination.name.toLowerCase().contains(query.destination!.name.toLowerCase());
      final matchesDate = !hasDateFilter || datesMatch(ride.departureDate, query.date);
      final matchesTimePref = query.timePreference == null ||
          matchesTimePreference(ride.departureTime, query.timePreference!);
      final matchesSeats = ride.availableSeats >= query.passengerCount;
      final matchesPrice = ride.pricePerSeat >= f.minPrice && ride.pricePerSeat <= f.maxPrice;
      final matchesVerified = !f.verifiedDriversOnly || ride.driver.verification.isFullyVerified;
      final matchesLuggage = f.luggageSize == null || ride.luggageSize == f.luggageSize;
      final matchesCarType = f.carTypes.isEmpty || f.carTypes.contains(ride.vehicle.carType);

      return visible &&
          matchesOrigin &&
          matchesDest &&
          matchesDate &&
          matchesTimePref &&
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
        filtered.sort((a, b) => _chronologicalSortKey(a).compareTo(_chronologicalSortKey(b)));
      case SortOption.highestRating:
        filtered.sort((a, b) => b.driver.rating.compareTo(a.driver.rating));
      case SortOption.shortestRoute:
        filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    }
    return filtered;
  }

  static double _round(double value) => (value * 100).roundToDouble() / 100;
}
