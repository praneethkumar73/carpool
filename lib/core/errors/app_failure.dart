class AppFailure implements Exception {
  const AppFailure(this.message, {this.code = 'unknown'});

  final String message;
  final String code;

  @override
  String toString() => 'AppFailure($code): $message';
}

class AuthFailure extends AppFailure {
  const AuthFailure(super.message, {super.code = 'auth-error'});
}

class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'Please check your internet connection and try again.'])
      : super(code: 'network-error');
}

class PermissionFailure extends AppFailure {
  const PermissionFailure([super.message = 'You do not have permission to perform this action.'])
      : super(code: 'permission-denied');
}

class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message) : super(code: 'validation-error');
}
