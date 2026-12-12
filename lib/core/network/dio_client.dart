import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../constants/app_constants.dart';
import '../storage/secure_storage.dart';

class DioClient {
  late final Dio _dio;
  final SecureStorage _storage;

  DioClient(this._storage) {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: AppConstants.connectTimeout,
      receiveTimeout: AppConstants.receiveTimeout,
      sendTimeout: AppConstants.sendTimeout,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'User-Agent': 'NOVA-VPN/${AppConstants.appVersion} (${AppConstants.buildNumber})',
      },
      validateStatus: (status) => status != null && status >= 200 && status < 300,
    ));

    _setupInterceptors();
  }

  Dio get dio => _dio;

  void _setupInterceptors() {
    // Request interceptor - add auth token
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final accessToken = await _storage.getAccessToken();
        if (accessToken != null) {
          options.headers['Authorization'] = 'Bearer $accessToken';
        }
        return handler.next(options);
      },
      onError: (error, handler) async {
        final responseBody = error.response?.data;
        final apiMessage = responseBody is Map && responseBody['error'] is Map
            ? (responseBody['error'] as Map)['message']
            : null;
        final requestError = apiMessage is String && apiMessage.isNotEmpty
            ? error.copyWith(message: apiMessage)
            : error;
        // Handle 401 - token expired
        if (requestError.response?.statusCode == 401 && !requestError.requestOptions.path.contains('/auth/')) {
          final refreshed = await _refreshToken();
          if (refreshed) {
            // Retry original request
            final accessToken = await _storage.getAccessToken();
            if (accessToken != null) {
              requestError.requestOptions.headers['Authorization'] = 'Bearer $accessToken';
              return handler.resolve(await _dio.fetch(requestError.requestOptions));
            }
          }
          // If refresh failed, logout
          await _storage.clearAuthTokens();
          // Notify auth bloc (would need event bus or stream)
        }
        return handler.next(requestError);
      },
    ));

    // Logging interceptor (only in debug)
    if (const bool.fromEnvironment('dart.vm.product') == false) {
      _dio.interceptors.add(PrettyDioLogger(
        requestHeader: true,
        requestBody: true,
        responseBody: true,
        responseHeader: false,
        error: true,
        compact: true,
        maxWidth: 120,
      ));
    }
  }

  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null) return false;

      final response = await _dio.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        final newAccessToken = data['access_token'] as String;
        final newRefreshToken = data['refresh_token'] as String;

        await _storage.saveAuthTokens(newAccessToken, newRefreshToken);
        return true;
      }
    } catch (e) {
      // Refresh failed
    }
    return false;
  }

  // Convenience methods
  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? queryParameters}) async {
    return _dio.get<T>(path, queryParameters: queryParameters);
  }

  Future<Response<T>> post<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    return _dio.post<T>(path, data: data, queryParameters: queryParameters);
  }

  Future<Response<T>> put<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    return _dio.put<T>(path, data: data, queryParameters: queryParameters);
  }

  Future<Response<T>> patch<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    return _dio.patch<T>(path, data: data, queryParameters: queryParameters);
  }

  Future<Response<T>> delete<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    return _dio.delete<T>(path, data: data, queryParameters: queryParameters);
  }
}
