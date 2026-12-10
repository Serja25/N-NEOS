import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/errors/exceptions.dart';
import '../../domain/entities/subscription.dart';

class SubscriptionRemoteDataSource {
  final DioClient _dioClient;

  SubscriptionRemoteDataSource(this._dioClient);

  Future<List<SubscriptionPlan>> getPlans() async {
    try {
      final response = await _dioClient.dio.get('/subscription/plans');
      return (response.data['data'] as List)
          .map((json) => SubscriptionPlan.fromJson(json))
          .toList();
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<UserSubscription?> getCurrentSubscription() async {
    try {
      final response = await _dioClient.dio.get('/subscription/current');
      if (response.data['data'] == null) return null;
      return UserSubscription.fromJson(response.data['data']);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<UserSubscription> createSubscription(String planId, {String? promoCode}) async {
    try {
      final response = await _dioClient.dio.post(
        '/subscription/create',
        data: {'plan_id': planId, if (promoCode != null) 'promo_code': promoCode},
      );
      return UserSubscription.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<PromoCode> validatePromoCode(String code) async {
    try {
      final response = await _dioClient.dio.post(
        '/subscription/validate-promo',
        data: {'code': code},
      );
      return PromoCode.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<void> cancelSubscription() async {
    try {
      await _dioClient.dio.post('/subscription/cancel');
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<void> updateAutoRenew(bool autoRenew) async {
    try {
      await _dioClient.dio.patch(
        '/subscription/auto-renew',
        data: {'auto_renew': autoRenew},
      );
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }
}