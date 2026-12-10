import '../../../../core/storage/secure_storage.dart';
import '../../domain/entities/profile.dart';

class ProfileLocalDataSource {
  final SecureStorage _secureStorage;

  ProfileLocalDataSource(this._secureStorage);

  Future<void> cacheProfile(UserProfile profile) async {
    await _secureStorage.write('cached_profile', profile.toJson().toString());
  }

  Future<UserProfile?> getCachedProfile() async {
    final data = await _secureStorage.read('cached_profile');
    if (data == null) return null;
    // Parse the cached data - this is a simplified version
    // In practice, you'd use proper JSON serialization
    return null;
  }

  Future<void> clearCache() async {
    await _secureStorage.delete('cached_profile');
  }
}