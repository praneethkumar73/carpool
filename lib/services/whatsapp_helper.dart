import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Free WhatsApp (`wa.me`) deep-link integration for RideFlow India.
/// Uses `LaunchMode.externalApplication` with Android `<queries>` visibility.
class WhatsAppHelper {
  /// Official RideFlow Support / Admin WhatsApp helpline number (`+91 96323 61900`).
  static const String supportPhone = '919632361900';

  /// Normalizes Indian mobile numbers to international digit-only format (`91XXXXXXXXXX`).
  /// - Strips spaces, `+`, dashes, parentheses.
  /// - Strips leading `0` on 11-digit local numbers (`09876543210` -> `919876543210`).
  /// - Prepends `91` to 10-digit Indian mobile numbers.
  static String normalizeIndianPhone(String rawPhone) {
    var digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length == 10) {
      return '91$digits';
    }
    return digits;
  }

  /// Builds a `https://wa.me/<phone>?text=<encoded>` URI.
  static Uri buildChatUri({
    required String phone,
    required String message,
  }) {
    final normalized = normalizeIndianPhone(phone);
    final encoded = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/$normalized?text=$encoded');
  }

  /// Builds a `https://wa.me/?text=<encoded>` URI to share ride details with any contact/group.
  static Uri buildShareUri(String message) {
    final encoded = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/?text=$encoded');
  }

  /// Opens a direct WhatsApp chat with [phone] pre-filled with [message].
  static Future<bool> openChat({
    required String phone,
    required String message,
  }) async {
    final normalized = normalizeIndianPhone(phone);
    if (normalized.isEmpty) {
      debugPrint('[WhatsAppHelper] Cannot open chat: empty phone number.');
      return false;
    }
    final uri = buildChatUri(phone: normalized, message: message);
    return _launchExternal(uri);
  }

  /// Opens WhatsApp share sheet with pre-filled ride details text.
  static Future<bool> shareText(String message) async {
    final uri = buildShareUri(message);
    return _launchExternal(uri);
  }

  /// Opens a direct WhatsApp chat with RideFlow Support / Admin (`919632361900`).
  static Future<bool> openSupportChat({
    String message = 'Hi RideFlow Support, I need assistance with my ride/account.',
  }) {
    return openChat(phone: supportPhone, message: message);
  }

  static Future<bool> _launchExternal(Uri uri) async {
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        debugPrint('[WhatsAppHelper] launchUrl returned false for $uri');
      }
      return launched;
    } catch (e) {
      debugPrint('[WhatsAppHelper] Failed to launch $uri: $e');
      return false;
    }
  }
}
