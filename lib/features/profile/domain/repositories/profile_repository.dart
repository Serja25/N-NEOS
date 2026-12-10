import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/profile.dart';

abstract class ProfileRepository {
  Future<Either<Failure, UserProfile>> getProfile();
  Future<Either<Failure, UserProfile>> updateProfile(UpdateProfileRequest request);
  Future<Either<Failure, void>> changePassword(ChangePasswordRequest request);
  Future<Either<Failure, Device>> registerDevice(RegisterDeviceRequest request);
  Future<Either<Failure, List<Device>>> listDevices();
  Future<Either<Failure, void>> revokeDevice(String deviceId);
}