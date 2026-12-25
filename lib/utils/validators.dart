/// Typed validation & duplicate exceptions thrown before or during `rideflow.rfdb` mutations.
class DuplicateEmailException implements Exception {
  final String message;
  const DuplicateEmailException([
    this.message = 'An account with this email ID already exists. Please log in instead.',
  ]);

  @override
  String toString() => message;
}

class DuplicatePhoneException implements Exception {
  final String message;
  const DuplicatePhoneException([
    this.message = 'An account with this mobile number already exists. Please log in instead.',
  ]);

  @override
  String toString() => message;
}

class DuplicateDriverLicenseException implements Exception {
  final String message;
  const DuplicateDriverLicenseException([
    this.message = 'A driver with this Driving Licence number is already registered.',
  ]);

  @override
  String toString() => message;
}

class DuplicateVehiclePlateException implements Exception {
  final String message;
  const DuplicateVehiclePlateException([
    this.message = 'A vehicle with this registration plate number is already registered.',
  ]);

  @override
  String toString() => message;
}

class InputValidationException implements Exception {
  final String message;
  const InputValidationException(this.message);

  @override
  String toString() => message;
}

/// Shared input normalization and validation rules for RideFlow India
/// (used identically across UI forms, `RideFlowController`, and `RfdbDriveClient` mutations).
abstract final class Validators {
  static final RegExp _emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
  static final RegExp _indianTenDigitRegex = RegExp(r'^[6-9][0-9]{9}$');
  static const Set<String> validRoles = {'passenger', 'driver', 'publisher', 'admin'};

  /// Normalizes a raw Indian mobile number into canonical `+91XXXXXXXXXX` format.
  ///
  /// Strips spaces, dashes, `+`, parentheses, and dots.
  /// Accepts:
  /// - 10-digit Indian mobile numbers starting with 6–9 (e.g. `9876543210`)
  /// - `91XXXXXXXXXX` or `+91XXXXXXXXXX` (12 digits starting with `91`)
  /// - `0XXXXXXXXXX` (11 digits with leading `0`)
  ///
  /// Returns `null` if the input is non-numeric, wrong length, or doesn't start with 6–9.
  static String? normalizeIndianMobile(String raw) {
    final stripped = raw.replaceAll(RegExp(r'[\s\-\+\(\)\.]'), '');
    if (stripped.isEmpty || !RegExp(r'^[0-9]+$').hasMatch(stripped)) {
      return null;
    }

    String tenDigits;
    if (stripped.length == 10) {
      tenDigits = stripped;
    } else if (stripped.length == 12 && stripped.startsWith('91')) {
      tenDigits = stripped.substring(2);
    } else if (stripped.length == 11 && stripped.startsWith('0')) {
      tenDigits = stripped.substring(1);
    } else {
      return null;
    }

    if (!_indianTenDigitRegex.hasMatch(tenDigits)) {
      return null;
    }
    return '+91$tenDigits';
  }

  /// Normalizes a phone string for duplicate comparison (canonical `+91XXXXXXXXXX` when valid,
  /// or stripped digits fallback for legacy records).
  static String normalizePhoneForComparison(String raw) {
    final canonical = normalizeIndianMobile(raw);
    if (canonical != null) return canonical;
    return raw.replaceAll(RegExp(r'[^0-9]'), '');
  }

  /// Validates an Indian mobile number; returns `null` when valid or a clear error message.
  static String? validateIndianMobile(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '+91') {
      return 'Please enter your 10-digit mobile number.';
    }
    final stripped = trimmed.replaceAll(RegExp(r'[\s\-\+\(\)\.]'), '');
    if (!RegExp(r'^[0-9]+$').hasMatch(stripped)) {
      return 'Mobile number must contain digits only.';
    }
    if (normalizeIndianMobile(trimmed) == null) {
      return 'Enter a valid 10-digit Indian mobile number starting with 6–9.';
    }
    return null;
  }

  /// Normalizes email ID (trimmed + lowercased).
  static String normalizeEmail(String raw) => raw.trim().toLowerCase();

  /// Validates email ID format; returns `null` when valid or a clear error message.
  static String? validateEmail(String raw) {
    final normalized = normalizeEmail(raw);
    if (normalized.isEmpty) {
      return 'Please enter your email ID.';
    }
    if (!_emailRegex.hasMatch(normalized)) {
      return 'Enter a valid email address (e.g., name@example.com).';
    }
    return null;
  }

  /// Returns `true` when [raw] looks like an email login identifier (contains `@`).
  static bool isEmailIdentifier(String raw) => raw.trim().contains('@');

  /// Validates a login identifier that may be EITHER a valid Email ID OR a valid 10-digit Indian mobile number.
  static String? validateEmailOrIndianMobile(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Please enter your Email ID or 10-digit mobile number.';
    }
    if (isEmailIdentifier(trimmed)) {
      return validateEmail(trimmed);
    }
    if (normalizeIndianMobile(trimmed) != null) {
      return null;
    }
    return 'Enter a valid Email ID (name@example.com) or 10-digit Indian mobile number.';
  }

  /// Validates a name field (non-empty, trimmed, minimum 2 characters).
  static String? validateName(String raw, {String fieldLabel = 'Full name'}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Please enter your $fieldLabel.';
    }
    if (trimmed.length < 2) {
      return '$fieldLabel must be at least 2 characters.';
    }
    return null;
  }

  /// Validates password (minimum 6 characters, non-empty, no leading/trailing spaces).
  static String? validatePassword(String raw, {int minLength = 6}) {
    if (raw.isEmpty || raw.trim().isEmpty) {
      return 'Please enter a password.';
    }
    if (raw != raw.trim()) {
      return 'Password cannot start or end with spaces.';
    }
    if (raw.length < minLength) {
      return 'Password must be at least $minLength characters.';
    }
    return null;
  }

  /// Validates RideFlow role (`passenger`, `driver`, `publisher`, `admin`).
  static String? validateRole(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (!validRoles.contains(normalized)) {
      return 'Invalid account role "$raw". Choose Passenger, Driver, Publisher, or Admin.';
    }
    return null;
  }

  /// Normalizes an Indian vehicle registration plate for duplicate comparison (e.g. `MH02FZ4821`).
  static String normalizeVehiclePlate(String raw) {
    return raw.trim().toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '');
  }

  /// Normalizes a Driving Licence number for duplicate comparison (e.g. `MH0220260088120`).
  static String normalizeDrivingLicense(String raw) {
    return raw.trim().toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '');
  }

  /// Validates an Indian Driving Licence number (2-letter state code + 2-digit RTO + 11–13 alphanumeric/digits,
  /// e.g. `MH02 20260088120` or `TS09 20260011223`).
  static String? validateIndianDrivingLicense(String raw) {
    final norm = normalizeDrivingLicense(raw);
    if (norm.isEmpty) {
      return 'Please enter the Driving Licence number.';
    }
    if (!RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]{10,13}$').hasMatch(norm)) {
      return 'Enter a valid Indian Driving Licence number (e.g., MH02 20260088120).';
    }
    return null;
  }

  /// Normalizes an Indian Aadhaar number to 12 raw digits.
  static String normalizeAadhaar(String raw) {
    return raw.replaceAll(RegExp(r'[\s\-]+'), '');
  }

  /// Validates an Indian 12-digit Aadhaar number (12 numeric digits, not all identical).
  static String? validateIndianAadhaar(String raw) {
    final digits = normalizeAadhaar(raw);
    if (digits.isEmpty) {
      return 'Please enter the 12-digit Aadhaar number.';
    }
    if (!RegExp(r'^[0-9]{12}$').hasMatch(digits)) {
      return 'Aadhaar number must be exactly 12 numeric digits (XXXX XXXX XXXX).';
    }
    if (RegExp(r'^([0-9])\1{11}$').hasMatch(digits)) {
      return 'Enter a valid 12-digit Aadhaar number.';
    }
    return null;
  }
}
