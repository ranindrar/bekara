import 'dart:async';

import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  Future<void> Function(BuildContext) onOpen, {
  EdgeInsets insets = EdgeInsets.zero,
}) {
  return MaterialApp(
    theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(viewInsets: insets),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => onOpen(context),
            child: const Text('Buka'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('returns value from primary action', (t) async {
    String? result;
    await t.pumpWidget(
      _host((c) async {
        result = await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => const Text('isi'),
          primaryLabel: 'Simpan',
          onPrimary: () => 'ok',
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(result, 'ok');
    expect(find.text('isi'), findsNothing);
  });

  testWidgets('cancel returns null', (t) async {
    String? result = 'x';
    await t.pumpWidget(
      _host((c) async {
        result = await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => const Text('isi'),
          primaryLabel: 'Simpan',
          onPrimary: () => 'ok',
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Batal'));
    await t.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('isi'), findsNothing);
  });

  testWidgets('onPrimary returning null keeps sheet open', (t) async {
    await t.pumpWidget(
      _host((c) async {
        await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => const Text('isi'),
          primaryLabel: 'Simpan',
          onPrimary: () => null,
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(find.text('isi'), findsOneWidget);
  });

  testWidgets('BekaraSheet keeps primary button visible with keyboard', (
    t,
  ) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      _host((c) async {
        await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => Column(
            children: [
              for (var i = 0; i < 8; i++) TextField(key: ValueKey('f$i')),
            ],
          ),
          primaryLabel: 'Simpan',
          onPrimary: () => 'ok',
        );
      }, insets: const EdgeInsets.only(bottom: 300)),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('f7')));
    await t.pumpAndSettle();
    expect(find.text('Simpan').hitTestable(), findsOneWidget);
    // Tombol harus berada di atas keyboard simulasi (tinggi layar 640 dp).
    expect(
      t.getBottomLeft(find.text('Simpan')).dy,
      lessThanOrEqualTo(640 - 300),
    );
  });

  testWidgets('slow onPrimary is invoked once on double tap', (t) async {
    final completer = Completer<String?>();
    var calls = 0;
    await t.pumpWidget(
      _host((c) async {
        await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => const Text('isi'),
          primaryLabel: 'Simpan',
          onPrimary: () {
            calls++;
            return completer.future;
          },
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pump();
    await t.tap(find.byType(FilledButton), warnIfMissed: false);
    await t.pump();
    expect(calls, 1);
    completer.complete('ok');
    await t.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('dismissing during pending onPrimary does not pop page below', (
    t,
  ) async {
    final completer = Completer<String?>();
    await t.pumpWidget(
      _host((c) async {
        await Navigator.of(c).push(
          MaterialPageRoute<void>(
            builder: (pc) => Scaffold(
              body: TextButton(
                onPressed: () => BekaraSheet.show<String>(
                  pc,
                  title: 'T',
                  builder: (_) => const Text('isi'),
                  primaryLabel: 'Simpan',
                  onPrimary: () => completer.future,
                ),
                child: const Text('Halaman 2'),
              ),
            ),
          ),
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Halaman 2'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pump();
    await t.tapAt(const Offset(10, 10)); // barrier
    await t.pumpAndSettle();
    expect(find.text('isi'), findsNothing);
    completer.complete('ok');
    await t.pumpAndSettle();
    expect(find.text('Halaman 2'), findsOneWidget);
  });

  testWidgets('onPrimary throwing keeps sheet open and re-enables button', (
    t,
  ) async {
    await t.pumpWidget(
      _host((c) async {
        await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => const Text('isi'),
          primaryLabel: 'Simpan',
          onPrimary: () async => throw StateError('gagal'),
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(t.takeException(), isA<StateError>());
    expect(find.text('isi'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('custom cancelLabel renders and returns null', (t) async {
    String? result = 'x';
    await t.pumpWidget(
      _host((c) async {
        result = await BekaraSheet.show<String>(
          c,
          title: 'T',
          builder: (_) => const Text('isi'),
          cancelLabel: 'Tutup',
        );
      }),
    );
    await t.tap(find.text('Buka'));
    await t.pumpAndSettle();
    expect(find.text('Batal'), findsNothing);
    await t.tap(find.text('Tutup'));
    await t.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('isi'), findsNothing);
  });
}
