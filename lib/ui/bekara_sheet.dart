import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';

class BekaraSheet {
  const BekaraSheet._();

  /// Bottom sheet hangat: judul, isi scrollable, tombol utama di bawah.
  /// [onPrimary] non-null menutup sheet dengan nilai itu; null = tetap terbuka.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    required WidgetBuilder builder,
    String? primaryLabel,
    ValueListenable<String>? primaryLabelListenable,
    FutureOr<T?> Function()? onPrimary,
    bool primaryEnabled = true,
    String cancelLabel = 'Batal',
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // The body draws its own handle so a save in progress can hold drags.
      showDragHandle: false,
      builder: (ctx) => _SheetBody<T>(
        title: title,
        subtitle: subtitle,
        builder: builder,
        primaryLabel: primaryLabel,
        primaryLabelListenable: primaryLabelListenable,
        onPrimary: onPrimary,
        primaryEnabled: primaryEnabled,
        cancelLabel: cancelLabel,
      ),
    );
  }
}

class _SheetBody<T> extends StatefulWidget {
  const _SheetBody({
    required this.title,
    required this.subtitle,
    required this.builder,
    required this.primaryLabel,
    required this.primaryLabelListenable,
    required this.onPrimary,
    required this.primaryEnabled,
    required this.cancelLabel,
  });

  final String title;
  final String? subtitle;
  final WidgetBuilder builder;
  final String? primaryLabel;
  final ValueListenable<String>? primaryLabelListenable;
  final FutureOr<T?> Function()? onPrimary;
  final bool primaryEnabled;
  final String cancelLabel;

  @override
  State<_SheetBody<T>> createState() => _SheetBodyState<T>();
}

class _SheetBodyState<T> extends State<_SheetBody<T>> {
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    final route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final result = await widget.onPrimary?.call();
      // Hanya tutup jika sheet ini masih rute teratas (belum di-dismiss).
      if (result != null && mounted && route != null && route.isCurrent) {
        navigator.pop(result);
      }
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'bekara_sheet',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final subtitle = widget.subtitle;
    final primaryLabel = widget.primaryLabel;
    final p = context.palette;
    final theme = Theme.of(context);
    final body = Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: SizedBox(
                height: kMinInteractiveDimension,
                width: kMinInteractiveDimension,
                child: Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.track,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                ),
              ),
            const SizedBox(height: 8),
            widget.builder(context),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: Text(
                    widget.cancelLabel,
                    style: TextStyle(color: p.muted),
                  ),
                ),
                if (primaryLabel != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.primaryEnabled && !_busy
                          ? _submit
                          : null,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : widget.primaryLabelListenable == null
                          ? Text(primaryLabel)
                          : ValueListenableBuilder<String>(
                              valueListenable: widget.primaryLabelListenable!,
                              builder: (_, label, _) => Text(label),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
    // While saving, the sheet must not close (Batal, back, barrier or drag):
    // otherwise the save could finish unseen after the user cancelled.
    return PopScope(
      canPop: !_busy,
      // Always present (handlers only while busy) so the form keeps its state.
      child: GestureDetector(
        onVerticalDragStart: _busy ? (_) {} : null,
        onVerticalDragUpdate: _busy ? (_) {} : null,
        onVerticalDragEnd: _busy ? (_) {} : null,
        child: body,
      ),
    );
  }
}
