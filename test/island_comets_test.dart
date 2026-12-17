import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/presentation/screens/island_comets.dart';

void main() {
  testWidgets('One comet follows reachability only on a tall portrait inset', (
    tester,
  ) async {
    final online = ValueNotifier(false);
    addTearDown(online.dispose);
    Widget scene(double top) => MediaQuery(
      data: MediaQueryData(
        size: const Size(393, 852),
        viewPadding: EdgeInsets.only(top: top),
      ),
      child: IslandComets(
        online: online,
        first: const Color(0xff00ffff),
        second: const Color(0xffff00ff),
      ),
    );
    await tester.pumpWidget(scene(47));
    expect(find.byType(CustomPaint), findsNothing);
    await tester.pumpWidget(scene(59));
    expect(find.byType(CustomPaint), findsOneWidget);
    for (final value in [true, false]) {
      online.value = value;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
