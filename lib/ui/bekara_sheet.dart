import 'dart:async';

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
    FutureOr<T?> Function()? onPrimary,
    bool primaryEnabled = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _SheetBody<T>(
        title: title,
        subtitle: subtitle,
        builder: builder,
        primaryLabel: primaryLabel,
        onPrimary: onPrimary,
        primaryEnabled: primaryEnabled,
      ),
    );
  }
}

class _SheetBody<T> extends StatelessWidget {
  const _SheetBody({
    required this.title,
    required this.subtitle,
    required this.builder,
    required this.primaryLabel,
    required this.onPrimary,
    required this.primaryEnabled,
  });

  final String title;
  final String? subtitle;
  final WidgetBuilder builder;
  final String? primaryLabel;
  final FutureOr<T?> Function()? onPrimary;
  final bool primaryEnabled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                ),
              ),
            const SizedBox(height: 8),
            builder(context),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Batal', style: TextStyle(color: p.muted)),
                ),
                if (primaryLabel != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: primaryEnabled
                          ? () async {
                              final navigator = Navigator.of(context);
                              final result = await onPrimary?.call();
                              if (result != null) navigator.pop(result);
                            }
                          : null,
                      child: Text(primaryLabel!),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
