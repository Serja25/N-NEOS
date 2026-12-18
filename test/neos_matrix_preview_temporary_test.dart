import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neos/core/widgets/first_launch_splash.dart';

void main() {
  testWidgets('render matrix storyboard', (tester) async {
    tester.view.physicalSize = const Size(300, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const key = Key('preview-boundary');
    final font = FontLoader('JetBrainsMono');
    for (final weight in ['Medium', 'Bold']) {
      font.addFont(Future.value(ByteData.sublistView(
        File('assets/fonts/JetBrainsMono-$weight.ttf').readAsBytesSync(),
      )));
    }
    await font.load();
    await tester.pumpWidget(const MaterialApp(
      home: RepaintBoundary(
        key: key,
        child: FirstLaunchSplash(child: ColoredBox(color: Color(0xff020805))),
      ),
    ));
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(const Color(0xff121613), BlendMode.src);
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final shots = <ui.Image>[];
    for (final (index, delta) in [405, 305, 575].indexed) {
      await tester.pump(Duration(milliseconds: delta));
      final shot = (await tester.runAsync(() => boundary.toImage()))!;
      canvas.drawImage(shot, Offset(index * 312, 0), Paint());
      shots.add(shot);
    }
    await tester.runAsync(() async {
      final picture = recorder.endRecording();
      final preview = await picture.toImage(924, 540);
      final bytes = (await preview.toByteData(format: ui.ImageByteFormat.png))!;
      await File('.dart_tool/NEOS-Matrix-preview.png').writeAsBytes(bytes.buffer.asUint8List());
      preview.dispose();
      picture.dispose();
      for (final shot in shots) {
        shot.dispose();
      }
    });
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
