import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/presentation/screens/protection_sphere.dart';

void main() {
  testWidgets('Only a reachable VPN forms the sphere', (tester) async {
    var online = true;
    var calls = 0;
    Widget scene(bool active) => ProtectionSphere(
      active: active,
      clock: const AlwaysStoppedAnimation(.5),
      first: const Color(0xff00ffff),
      second: const Color(0xffff00ff),
      probe: () async {
        calls++;
        return online;
      },
    );
    double progress() =>
        (tester.widget<CustomPaint>(find.byType(CustomPaint)).painter!
                as SpherePainter)
            .merge
            .value;
    await tester.pumpWidget(scene(false));
    expect(calls, 0);
    await tester.pumpWidget(scene(true));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(progress(), 1);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(progress(), 1);
    expect(calls, 1);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(progress(), 1);
    expect(calls, 2);
    online = false;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(progress(), 0);
    await tester.pumpWidget(scene(false));
    await tester.pump(const Duration(seconds: 20));
    expect(calls, 3);
  });
}
