import 'package:flutter_test/flutter_test.dart';
import 'package:rideflow/core/utils/formatters.dart';
import 'package:rideflow/core/utils/validators.dart';

void main() {
  group('Indian Validators & Formatters', () {
    test('validates and normalizes Indian phone numbers', () {
      expect(Validators.indianPhone('9876543210'), isNull);
      expect(Validators.indianPhone('+91 98765 43210'), isNull);
      expect(Validators.indianPhone('1234567890'), isNotNull);
      expect(Validators.normalizeIndianPhone('9876543210'), '+919876543210');
    });

    test('validates Indian vehicle registration numbers', () {
      expect(Validators.indianVehicleReg('KA01AB1234'), isNull);
      expect(Validators.indianVehicleReg('MH 12 DE 1433'), isNull);
      expect(Validators.indianVehicleReg('INVALID'), isNotNull);
    });

    test('formats INR currency and durations cleanly', () {
      expect(Formatters.currency(350), contains('350'));
      expect(Formatters.durationMinutes(145), '2h 25m');
      expect(Formatters.initials('Praneeth Kumar'), 'PK');
    });
  });
}
