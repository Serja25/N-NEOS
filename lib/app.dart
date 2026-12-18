import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/l10n/app_localizations.dart';

import 'package:neos/core/appearance.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/first_launch_splash.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/register_screen.dart';
import 'features/profile/presentation/bloc/profile_bloc.dart';
import 'features/profile/presentation/screens/profile_screen.dart';
import 'features/servers/presentation/bloc/servers_bloc.dart';
import 'features/servers/presentation/screens/servers_screen.dart';
import 'features/settings/presentation/bloc/settings_bloc.dart';
import 'features/settings/presentation/screens/settings_screen.dart';
import 'features/subscription/presentation/bloc/subscription_bloc.dart';
import 'features/subscription/presentation/screens/subscription_screen.dart';
import 'features/vpn/presentation/bloc/vpn_bloc.dart';
import 'features/vpn/presentation/screens/reactor_home_screen.dart';
import 'injection_container.dart' as di;

class App extends StatelessWidget {
  const App({super.key, this.showFirstLaunchSplash = false});
  final bool showFirstLaunchSplash;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<VPNBloc>(create: (_) => VPNBloc()..add(VPNInitialize())),
        BlocProvider<AuthBloc>(create: (_) => di.sl<AuthBloc>()),
        BlocProvider<ServersBloc>(create: (_) => di.sl<ServersBloc>()),
        BlocProvider<SettingsBloc>(create: (_) => di.sl<SettingsBloc>()),
        BlocProvider<ProfileBloc>(create: (_) => di.sl<ProfileBloc>()),
        BlocProvider<SubscriptionBloc>(
          create: (_) => di.sl<SubscriptionBloc>(),
        ),
      ],
      child: ValueListenableBuilder<int>(
        valueListenable: appearance,
        builder: (_, revision, child) => MaterialApp.router(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: Locale(english ? 'en' : 'ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: _router,
          builder: showFirstLaunchSplash
              ? (_, child) =>
                    FirstLaunchSplash(child: child ?? const SizedBox.shrink())
              : null,
        ),
      ),
    );
  }
}

final GoRouter _router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const ReactorHomeScreen()),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/subscription',
      builder: (context, state) => const SubscriptionScreen(),
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/servers',
      builder: (context, state) => const ServersScreen(),
    ),
  ],
);
