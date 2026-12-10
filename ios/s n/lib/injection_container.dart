import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/network/dio_client.dart';
import 'core/storage/secure_storage.dart';
import 'core/vpn/vpn_platform_channel.dart';
import 'core/push/push_service.dart';
import 'features/auth/data/datasources/auth_local_datasource.dart';
import 'features/auth/data/datasources/auth_remote_datasource.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/login_usecase.dart';
import 'features/auth/domain/usecases/register_usecase.dart';
import 'features/auth/domain/usecases/logout_usecase.dart';
import 'features/auth/domain/usecases/refresh_token_usecase.dart';
import 'features/auth/domain/usecases/check_auth_status_usecase.dart';
import 'features/auth/domain/usecases/forgot_password_usecase.dart';
import 'features/auth/domain/usecases/reset_password_usecase.dart';
import 'features/auth/domain/usecases/verify_email_usecase.dart';
import 'features/auth/domain/usecases/verify_phone_usecase.dart';
import 'features/auth/domain/usecases/get_profile_usecase.dart';
import 'features/auth/domain/usecases/update_profile_usecase.dart';
import 'features/auth/domain/usecases/change_password_usecase.dart';
import 'features/auth/domain/usecases/register_device_usecase.dart';
import 'features/auth/domain/usecases/list_devices_usecase.dart';
import 'features/auth/domain/usecases/revoke_device_usecase.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/servers/data/datasources/servers_remote_datasource.dart';
import 'features/servers/data/repositories/servers_repository_impl.dart';
import 'features/servers/domain/repositories/servers_repository.dart';
import 'features/servers/domain/usecases/get_servers_usecase.dart';
import 'features/servers/domain/usecases/get_server_groups_usecase.dart';
import 'features/servers/domain/usecases/get_best_server_usecase.dart';
import 'features/servers/domain/usecases/toggle_favorite_usecase.dart';
import 'features/servers/presentation/bloc/servers_bloc.dart';
import 'features/vpn/presentation/bloc/vpn_bloc.dart';
import 'features/settings/presentation/bloc/settings_bloc.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  // SharedPreferences
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton<SharedPreferences>(() => sharedPreferences);

  // Secure Storage
  const secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  sl.registerLazySingleton<FlutterSecureStorage>(() => secureStorage);

  // App SecureStorage wrapper
  sl.registerLazySingleton<SecureStorage>(
    () => SecureStorage(sl<FlutterSecureStorage>()),
  );

  // Dio Client
  sl.registerLazySingleton<DioClient>(
    () => DioClient(sl<SecureStorage>()),
  );

  // Platform Channels
  sl.registerLazySingleton<VPNPlatformChannel>(() => VPNPlatformChannel.instance);
  sl.registerLazySingleton<PushService>(() => PushService());

  // Initialize VPN platform channel
  VPNPlatformChannel.initialize();

  // Auth - Data Sources
  sl.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSourceImpl(
      sl<SharedPreferences>(),
      sl<SecureStorage>(),
    ),
  );
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(
      sl<DioClient>(),
    ),
  );

  // Auth - Repository
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      sl<AuthRemoteDataSource>(),
      sl<AuthLocalDataSource>(),
    ),
  );

  // Auth - Use Cases
  sl.registerLazySingleton(() => LoginUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => RegisterUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => LogoutUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => RefreshTokenUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => CheckAuthStatusUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => ForgotPasswordUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => ResetPasswordUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => VerifyEmailUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => VerifyPhoneUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => GetProfileUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => UpdateProfileUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => ChangePasswordUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => RegisterDeviceUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => ListDevicesUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => RevokeDeviceUseCase(sl<AuthRepository>()));

  // Auth - BLoC
  sl.registerFactory<AuthBloc>(
    () => AuthBloc(
      loginUseCase: sl<LoginUseCase>(),
      registerUseCase: sl<RegisterUseCase>(),
      logoutUseCase: sl<LogoutUseCase>(),
      refreshTokenUseCase: sl<RefreshTokenUseCase>(),
      checkAuthStatusUseCase: sl<CheckAuthStatusUseCase>(),
      forgotPasswordUseCase: sl<ForgotPasswordUseCase>(),
      resetPasswordUseCase: sl<ResetPasswordUseCase>(),
      verifyEmailUseCase: sl<VerifyEmailUseCase>(),
      verifyPhoneUseCase: sl<VerifyPhoneUseCase>(),
      getProfileUseCase: sl<GetProfileUseCase>(),
      updateProfileUseCase: sl<UpdateProfileUseCase>(),
      changePasswordUseCase: sl<ChangePasswordUseCase>(),
      registerDeviceUseCase: sl<RegisterDeviceUseCase>(),
      listDevicesUseCase: sl<ListDevicesUseCase>(),
      revokeDeviceUseCase: sl<RevokeDeviceUseCase>(),
    ),
  );

  // Servers - Data Sources
  sl.registerLazySingleton<ServersRemoteDataSource>(
    () => ServersRemoteDataSource(
      sl<DioClient>(),
    ),
  );

  // Servers - Repository
  sl.registerLazySingleton<ServersRepository>(
    () => ServersRepositoryImpl(sl<ServersRemoteDataSource>()),
  );

  // Servers - Use Cases
  sl.registerLazySingleton(() => GetServersUseCase(sl<ServersRepository>()));
  sl.registerLazySingleton(() => GetServerGroupsUseCase(sl<ServersRepository>()));
  sl.registerLazySingleton(() => GetBestServerUseCase(sl<ServersRepository>()));
  sl.registerLazySingleton(() => ToggleFavoriteUseCase(sl<ServersRepository>()));

  // Servers - BLoC
  sl.registerFactory<ServersBloc>(
    () => ServersBloc(
      getServersUseCase: sl<GetServersUseCase>(),
      getServerGroupsUseCase: sl<GetServerGroupsUseCase>(),
      getBestServerUseCase: sl<GetBestServerUseCase>(),
      toggleFavoriteUseCase: sl<ToggleFavoriteUseCase>(),
    ),
  );

  // VPN - BLoC
  sl.registerFactory<VPNBloc>(() => VPNBloc());

  // Settings - BLoC
  sl.registerFactory<SettingsBloc>(() => SettingsBloc());
}