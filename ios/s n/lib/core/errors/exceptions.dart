abstract class AppException implements Exception {
  final String message;
  final int? statusCode;

  const AppException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ServerException extends AppException {
  const ServerException(super.message, {super.statusCode});
}

class AuthException extends AppException {
  const AuthException(super.message, {super.statusCode});
}

class CacheException extends AppException {
  const CacheException(super.message);
}

class NetworkException extends AppException {
  const NetworkException(super.message);
}

class ValidationException extends AppException {
  const ValidationException(super.message);
}

class PermissionException extends AppException {
  const PermissionException(super.message);
}

class SubscriptionException extends AppException {
  const SubscriptionException(super.message, {super.statusCode});
}

class PaymentException extends AppException {
  const PaymentException(super.message, {super.statusCode});
}

class VPNException extends AppException {
  const VPNException(super.message, {super.statusCode});
}