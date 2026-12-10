import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/errors/exceptions.dart';
import '../../domain/entities/server.dart';

class ServersRemoteDataSource {
  final DioClient _dioClient;

  ServersRemoteDataSource(this._dioClient);

  Future<List<Server>> getServers() async {
    try {
      final response = await _dioClient.dio.get('/servers');
      return (response.data['data'] as List)
          .map((json) => Server.fromJson(json))
          .toList();
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<List<ServerGroup>> getServerGroups() async {
    try {
      final response = await _dioClient.dio.get('/servers/groups');
      return (response.data['data'] as List)
          .map((json) => ServerGroup.fromJson(json))
          .toList();
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<Server> getBestServer() async {
    try {
      final response = await _dioClient.dio.get('/servers/best');
      return Server.fromJson(response.data['data']);
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }

  Future<void> toggleFavorite(String serverId) async {
    try {
      await _dioClient.dio.post('/servers/$serverId/favorite');
    } on DioException catch (e) {
      throw ServerException(e.response?.data['message'] ?? e.message);
    }
  }
}