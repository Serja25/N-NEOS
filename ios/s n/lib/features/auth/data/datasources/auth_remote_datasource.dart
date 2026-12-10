import '../../../../core/network/dio_client.dart';

abstract class AuthRemoteDataSource {
  Future<Map<String, dynamic>> login(String email, String password);
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? promoCode,
  });
  Future<Map<String, dynamic>> refreshToken(String refreshToken);
  Future<void> logout(String refreshToken);
  Future<Map<String, dynamic>> forgotPassword(String email);
  Future<void> resetPassword(String token, String newPassword);
  Future<void> verifyEmail(String code);
  Future<void> verifyPhone(String code);
  Future<Map<String, dynamic>> getProfile();
  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  });
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> registerDevice({
    required String name,
    required String platform,
    required String model,
    required String osVersion,
    required String appVersion,
    required String publicKey,
    required String privateKey,
    String? presharedKey,
  });
  Future<List<Map<String, dynamic>>> listDevices();
  Future<void> revokeDevice(String deviceId);
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final DioClient _dioClient;

  AuthRemoteDataSourceImpl(this._dioClient);

  @override
  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return response.data!;
  }

  @override
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? promoCode,
  }) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      '/auth/register',
      data: {
        'email': email,
        'password': password,
        'name': name,
        'phone': phone,
        'promo_code': promoCode,
      },
    );
    return response.data!;
  }

  @override
  Future<Map<String, dynamic>> refreshToken(String refreshToken) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      '/auth/refresh',
      data: {'refresh_token': refreshToken},
    );
    return response.data!;
  }

  @override
  Future<void> logout(String refreshToken) async {
    await _dioClient.post(
      '/auth/logout',
      data: {'refresh_token': refreshToken},
    );
  }

  @override
  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final response = await _dioClient.post<Map<String, dynamic>>(
      '/auth/forgot-password',
      data: {'email': email},
    );
    return response.data!;
  }

  @override
  Future<void> resetPassword(String token, String newPassword) async {
    await _dioClient.post(
      '/auth/reset-password',
      data: {'token': token, 'new_password': newPassword},
    );
  }

  @override
  Future<void> verifyEmail(String code) async {
    await _dioClient.post(
      '/auth/verify-email',
      data: {'code': code},
    );
  }

  @override
  Future<void> verifyPhone(String code) async {
    await _dioClient.post(
      '/auth/verify-phone',
      data: {'code': code},
    );
  }

  @override
  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dioClient.get<Map<String, dynamic>>(
      '/user/profile',
    );
    return response.data!;
  }

  @override
  Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  }) async {
    final response = await _dioClient.patch<Map<String, dynamic>>(
      '/user/profile',
      data: {
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      },
    );
    return response.data!;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _dioClient.post(
      '/user/change-password',
      data: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }

  @override
  Future<void> registerDevice({
    required String name,
    required String platform,
    required String model,
    required String osVersion,
    required String appVersion,
    required String publicKey,
    required String privateKey,
    String? presharedKey,
  }) async {
    await _dioClient.post(
      '/user/devices',
      data: {
        'name': name,
        'platform': platform,
        'model': model,
        'os_version': osVersion,
        'app_version': appVersion,
        'public_key': publicKey,
        'private_key': privateKey,
        'preshared_key': presharedKey,
      },
    );
  }

  @override
  Future<List<Map<String, dynamic>>> listDevices() async {
    final response = await _dioClient.get<List<dynamic>>('/user/devices');
    return response.data!.cast<Map<String, dynamic>>();
  }

  @override
  Future<void> revokeDevice(String deviceId) async {
    await _dioClient.delete('/user/devices/$deviceId');
  }
}