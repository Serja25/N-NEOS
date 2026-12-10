import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/errors/exceptions.dart';
import '../../domain/entities/profile.dart';

class ProfileRemoteDataSource {
  final DioClient _dioClient;

  ProfileRemoteDataSource(this._dioClient);

  Future<UserProfile> getProfile() async {
    try {
      final response = await _dioClient.dio.get('/profile');
      return UserProfile.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<UserProfile> updateProfile(UpdateProfileRequest request) async {
    try {
      final response = await _dioClient.dio.patch(
        '/profile',
        data: request.toJson(),
      );
      return UserProfile.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<void> changePassword(ChangePasswordRequest request) async {
    try {
      await _dioClient.dio.post(
        '/profile/change-password',
        data: request.toJson(),
      );
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<Device> registerDevice(RegisterDeviceRequest request) async {
    try {
      final response = await _dioClient.dio.post(
        '/profile/devices',
        data: request.toJson(),
      );
      return Device.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<List<Device>> listDevices() async {
    try {
      final response = await _dioClient.dio.get('/profile/devices');
      return (response.data['data'] as List)
          .map((json) => Device.fromJson(json))
          .toList();
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<void> revokeDevice(String deviceId) async {
    try {
      await _dioClient.dio.delete('/profile/devices/$deviceId');
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }
}