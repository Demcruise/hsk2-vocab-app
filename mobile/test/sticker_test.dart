import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show decodeImageFromList;
import 'package:flutter_test/flutter_test.dart';
import 'package:kunkwan_hsk2/ui/fi_sticker.dart';

void main() {
  // The exporter once wrote sheets with a single visible pixel per frame.
  testWidgets('sticker sheets match the widget and every frame has artwork', (t) async {
    await t.runAsync(() async {
      for (final s in const [FiSticker.loupe(), FiSticker.sprout(), FiSticker.tile(), FiSticker.medal()]) {
        final img = await decodeImageFromList(File(s.asset).readAsBytesSync());
        expect([img.width, img.height], [s.frames * s.cell, s.cell], reason: s.asset);
        final px = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        for (var f = 0; f < s.frames; f++) {
          var visible = 0;
          for (var y = 0; y < s.cell; y++) {
            for (var x = f * s.cell; x < (f + 1) * s.cell; x++) {
              if (px.getUint8((y * img.width + x) * 4 + 3) > 20) visible++;
            }
          }
          expect(visible, greaterThan(500), reason: '${s.asset} frame $f');
        }
      }
    });
  });
}
