import 'package:intl/intl.dart';
import '../constants/app_constants.dart';

class Formatters {
  Formatters._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: AppConstants.currencySymbol,
    decimalDigits: 0,
  );

  static String currency(num amount) => _inrFormat.format(amount);

  static String dateShort(DateTime dt) => DateFormat('EEE, dd MMM').format(dt);

  static String dateFull(DateTime dt) => DateFormat('dd MMM yyyy').format(dt);

  static String time12h(DateTime dt) => DateFormat('hh:mm a').format(dt);

  static String dateTime(DateTime dt) => DateFormat('dd MMM, hh:mm a').format(dt);

  static String durationMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  static String initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'RF';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
