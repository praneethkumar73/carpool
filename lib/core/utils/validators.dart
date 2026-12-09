class Validators {
  Validators._();

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }
    final regex = RegExp(r'^[\w\.-]+@[\w\.-]+\.[a-zA-Z]{2,}$');
    if (!regex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Validates Indian mobile numbers (+91 followed by 10 digits starting 6-9, or 10 digits)
  static String? indianPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Mobile number is required';
    }
    final cleaned = value.replaceAll(RegExp(r'[\s\-]'), '');
    final regex = RegExp(r'^(\+91)?[6-9]\d{9}$');
    if (!regex.hasMatch(cleaned)) {
      return 'Enter a valid 10-digit Indian mobile number';
    }
    return null;
  }

  static String normalizeIndianPhone(String input) {
    final cleaned = input.replaceAll(RegExp(r'[\s\-]'), '');
    if (cleaned.startsWith('+91')) return cleaned;
    if (cleaned.startsWith('91') && cleaned.length == 12) return '+$cleaned';
    return '+91$cleaned';
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value) || !RegExp(r'[0-9]').hasMatch(value)) {
      return 'Include at least 1 uppercase letter and 1 number';
    }
    return null;
  }

  /// Indian vehicle registration number format e.g. KA01AB1234 or MH 12 DE 1433
  static String? indianVehicleReg(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vehicle registration number is required';
    }
    final cleaned = value.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
    final regex = RegExp(r'^[A-Z]{2}[0-9]{1,2}[A-Z]{1,3}[0-9]{4}$');
    if (!regex.hasMatch(cleaned)) {
      return 'Enter a valid Indian registration (e.g., KA01AB1234)';
    }
    return null;
  }
}
