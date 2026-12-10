import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/user.dart';

abstract class AuthRepository {
  Future<Either<Failure, User>> login(String email, String password);
  Future<Either<Failure, User>> register({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? promoCode,
  });
  Future<Either<Failure, User>> refreshToken();
  Future<Either<Failure, void>> logout();
  Future<Either<Failure, void>> forgotPassword(String email);
  Future<Either<Failure, void>> resetPassword(String token, String newPassword);
  Future<Either<Failure, void>> verifyEmail(String code);
  Future<Either<Failure, void>> verifyPhone(String code);
  Future<Either<Failure, User>> getProfile();
  Future<Either<Failure, User>> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  });
  Future<Either<Failure, void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<Either<Failure, void>> registerDevice({
    required String name,
    required String platform,
    required String model,
    required String osVersion,
    required String appVersion,
    required String publicKey,
    required String privateKey,
    String? presharedKey,
  });
  Future<Either<Failure, List<Device>>> listDevices();
  Future<Either<Failure, void>> revokeDevice(String deviceId);
  Future<bool> isLoggedIn();
  Future<void> clearAuthData();
}