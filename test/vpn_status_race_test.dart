import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:material_ui/material_ui.dart';
import 'package:neos/features/vpn/data/vpn_service.dart' show VPNServer;
import 'package:neos/features/vpn/presentation/bloc/vpn_bloc.dart';
import 'package:neos/features/vpn/presentation/screens/reactor_home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const server = VPNServer(
  id: 'test',
  name: 'Test',
  country: 'NL',
  countryName: 'Netherlands',
  latitude: 0,
  longitude: 0,
  load: 0,
  capacity: 100,
  endpoint: '',
  publicKey: '',
);

void main() {
  testWidgets(
    'Top left status follows active protocol and clears on disconnect',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final bloc = VPNBloc(connect: () async => true);
      bloc.add(const VPNProfileImported(server));
      await tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: const MaterialApp(home: ReactorHomeScreen()),
        ),
      );
      for (final protocol in ['wg', 'awg']) {
        bloc.add(
          VPNStatusUpdated({'status': 'connected', 'activeProtocol': protocol}),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.textContaining('· ${protocol.toUpperCase()}'),
          findsOneWidget,
        );
      }
      bloc.add(const VPNStatusUpdated({'status': 'disconnected'}));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('· AWG'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(bloc.close);
    },
  );
  testWidgets('Portal submits once and waits for verified native status', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final nativeStart = Completer<bool>();
    var calls = 0;
    final bloc = VPNBloc(
      connect: () {
        calls++;
        return nativeStart.future;
      },
    );
    bloc.add(const VPNProfileImported(server));
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: ReactorHomeScreen()),
      ),
    );

    await tester.pump(const Duration(seconds: 1));
    final portal = find.byKey(const Key('portal'));
    await tester.tap(portal);
    await tester.pump();
    expect(bloc.state.status, VPNStatus.connecting);
    await tester.tap(portal);
    await tester.pump();
    expect(calls, 1);
    nativeStart.complete(true);
    await tester.pump();
    expect(bloc.state.status, VPNStatus.connecting);
    bloc.add(const VPNStatusUpdated({'status': 'connected'}));
    await tester.pump();
    expect(bloc.state.status, VPNStatus.connected);
    expect(bloc.state.error, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(bloc.close);
  });

  testWidgets('iPhone portal timings appear in Settings after a tap', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    const channel = MethodChannel('flutter_wireguard_tunnel');
    final messenger = tester.binding.defaultBinaryMessenger;
    var timingReads = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'neosStartTiming') return null;
      timingReads++;
      return {
        'received': DateTime.now().millisecondsSinceEpoch,
        'before': 50,
        'call': 987,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final bloc = VPNBloc(connect: () async => true);
    bloc.add(const VPNProfileImported(server));
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: ReactorHomeScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('portal')));
    await tester.pump();
    expect(timingReads, 0);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(timingReads, 1);
    expect(find.textContaining('startVPN: 987 ms'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(bloc.close);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  test('Late negative start cannot undo an intentional disconnect', () async {
    final nativeStart = Completer<bool>();
    final bloc = VPNBloc(
      connect: () => nativeStart.future,
      disconnect: () async => true,
    );
    final starting = bloc.stream.firstWhere(
      (s) => s.status == VPNStatus.connecting,
    );
    bloc.add(VPNConnect());
    await starting;
    final stopped = bloc.stream.firstWhere(
      (s) => s.status == VPNStatus.disconnected,
    );
    bloc.add(VPNDisconnect());
    await stopped;
    nativeStart.complete(false);
    await bloc.close();
    expect(bloc.state.status, VPNStatus.disconnected);
    expect(bloc.state.error, isNull);
  });
}
