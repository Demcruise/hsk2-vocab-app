// Renders the launcher and web icons from the mascot painter.
// Run after changing the mascot: flutter test tool/icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kunkwan_hsk2/ui/mascot.dart';
import 'package:kunkwan_hsk2/ui/theme.dart';

/// [art] is the mascot's share of the icon width; [corner] the background's
/// corner radius as a share of the width, or null for no background.
Future<void> render(String path, int px, {required double art, double? corner}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final s = px.toDouble();
  if (corner != null) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & Size.square(s), Radius.circular(s * corner)), Paint()..color = AppColors.light.bg);
  }
  canvas.translate(s * (1 - art) / 2, s * (1 - art) / 2);
  MascotPainter(mood: Mood.idle, body: AppColors.light.accent).paint(canvas, Size.square(s * art));
  final img = await rec.endRecording().toImage(px, px);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  test('render icons', () async {
    const res = 'android/app/src/main/res';
    for (final (dpi, px) in const [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]) {
      await render('$res/mipmap-$dpi/ic_launcher.png', px, art: .78, corner: .22);
    }
    // adaptive icon: 108dp canvas, art inside the 66dp safe circle
    await render('$res/mipmap-xxxhdpi/ic_launcher_foreground.png', 432, art: .5);
    for (final px in const [192, 512]) {
      await render('web/icons/Icon-$px.png', px, art: .78, corner: .22);
      await render('web/icons/Icon-maskable-$px.png', px, art: .6, corner: 0);
    }
    await render('web/favicon.png', 32, art: 1);
  });
}
