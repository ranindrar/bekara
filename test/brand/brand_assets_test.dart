import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const _teal = 0x2A9D8F;
const _orange = 0xE07A3F;
const _cream = 0xFFF8EF;

class _Img {
  _Img(this.w, this.h, this.px);
  final int w;
  final int h;
  final Uint8List px;

  int alphaAt(int x, int y) => px[(y * w + x) * 4 + 3];
  int rgbAt(int x, int y) {
    final i = (y * w + x) * 4;
    return (px[i] << 16) | (px[i + 1] << 8) | px[i + 2];
  }

  /// RGB of every fully opaque pixel.
  Set<int> opaqueColors() {
    final out = <int>{};
    for (var i = 0; i < px.length; i += 4) {
      if (px[i + 3] == 255) {
        out.add((px[i] << 16) | (px[i + 1] << 8) | px[i + 2]);
      }
    }
    return out;
  }

  Uint8List alpha() {
    final out = Uint8List(w * h);
    for (var i = 0; i < out.length; i++) {
      out[i] = px[i * 4 + 3];
    }
    return out;
  }

  /// Width of the bounding box of non-transparent pixels.
  int opaqueBboxWidth() {
    var minX = w, maxX = -1;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (alphaAt(x, y) > 0) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
        }
      }
    }
    return maxX < 0 ? 0 : maxX - minX + 1;
  }
}

Future<_Img> _decode(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return _Img(
    frame.image.width,
    frame.image.height,
    data!.buffer.asUint8List(),
  );
}

bool _near(int a, int b, int tol) {
  for (final shift in [16, 8, 0]) {
    if ((((a >> shift) & 0xFF) - ((b >> shift) & 0xFF)).abs() > tol) {
      return false;
    }
  }
  return true;
}

Future<_Img> _load(WidgetTester t, String path) async =>
    (await t.runAsync(() => _decode(path)))!;

void main() {
  testWidgets('mark is 512 square, transparent corners, only brand inks', (
    t,
  ) async {
    final img = await _load(t, 'assets/brand/bekara_mark.png');
    expect((img.w, img.h), (512, 512));
    expect(img.alphaAt(0, 0), 0);
    expect(img.alphaAt(img.w - 1, img.h - 1), 0);
    final opaque = img.opaqueColors();
    expect(opaque, isNotEmpty);
    expect(
      opaque.every((c) => _near(c, _teal, 3) || _near(c, _orange, 3)),
      isTrue,
    );
    expect(opaque.any((c) => _near(c, _teal, 3)), isTrue);
    expect(opaque.any((c) => _near(c, _orange, 3)), isTrue);
  });

  testWidgets('foreground and monochrome share shape; mono is white', (
    t,
  ) async {
    final fg = await _load(t, 'tool/brand/out/icon_foreground.png');
    final mono = await _load(t, 'tool/brand/out/icon_monochrome.png');
    expect((fg.w, fg.h), (1024, 1024));
    expect((mono.w, mono.h), (1024, 1024));
    expect(mono.opaqueColors(), {0xFFFFFF});
    expect(mono.alpha(), fg.alpha());
    expect(fg.alphaAt(0, 0), 0);
    expect(fg.opaqueBboxWidth(), lessThanOrEqualTo((1024 * 0.53).round()));
  });

  testWidgets('legacy icon is 1024 with opaque cream corners', (t) async {
    final img = await _load(t, 'tool/brand/out/icon_legacy.png');
    expect((img.w, img.h), (1024, 1024));
    for (final (x, y) in [(0, 0), (1023, 0), (0, 1023), (1023, 1023)]) {
      expect(img.alphaAt(x, y), 255);
      expect(img.rgbAt(x, y), _cream);
    }
  });

  testWidgets('launch_logo is 96dp per density', (t) async {
    const sizes = {
      'mdpi': 96,
      'hdpi': 144,
      'xhdpi': 192,
      'xxhdpi': 288,
      'xxxhdpi': 384,
    };
    for (final MapEntry(key: d, value: s) in sizes.entries) {
      final img = await _load(
        t,
        'android/app/src/main/res/drawable-$d/launch_logo.png',
      );
      expect((img.w, img.h), (s, s), reason: d);
      expect(img.alphaAt(0, 0), 0, reason: d);
    }
  });

  // Android 12+ draws the splash icon at 240dp; a dedicated bitmap keeps it
  // sharp instead of upscaling the 108dp launcher foreground.
  testWidgets('splash_icon is 240dp per density with the mark at 52%', (
    t,
  ) async {
    const sizes = {
      'mdpi': 240,
      'hdpi': 360,
      'xhdpi': 480,
      'xxhdpi': 720,
      'xxxhdpi': 960,
    };
    for (final MapEntry(key: d, value: s) in sizes.entries) {
      final img = await _load(
        t,
        'android/app/src/main/res/drawable-$d/splash_icon.png',
      );
      expect((img.w, img.h), (s, s), reason: d);
      expect(img.alphaAt(0, 0), 0, reason: d);
      expect(
        img.opaqueBboxWidth(),
        lessThanOrEqualTo((s * 0.53).round()),
        reason: d,
      );
    }
  });
}
