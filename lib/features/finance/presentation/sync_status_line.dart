import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/sync/sync_providers.dart';

/// "Diperbarui 5 menit lalu · 2 belum terkirim", "Offline · diperbarui 1 jam
/// lalu", …
String syncStatusLabel(SyncStatus status, DateTime now) {
  final last = status.lastSuccessAt;
  final updated = last == null ? null : 'diperbarui ${_ago(last, now)}';
  final parts = <String>[
    switch (status.phase) {
      SyncPhase.syncing => 'Menyinkronkan…',
      SyncPhase.offline =>
        updated == null
            ? 'Offline · belum pernah sinkron'
            : 'Offline · $updated',
      SyncPhase.error =>
        updated == null ? 'Sinkron gagal' : 'Sinkron gagal · $updated',
      SyncPhase.idle =>
        last == null ? 'Belum sinkron' : 'Diperbarui ${_ago(last, now)}',
    },
    if (status.pendingCount > 0) '${status.pendingCount} belum terkirim',
    if (status.failedCount > 0) '${status.failedCount} gagal terkirim',
  ];
  return parts.join(' · ');
}

String _ago(DateTime at, DateTime now) {
  final elapsed = now.difference(at);
  if (elapsed.inMinutes < 1) return 'baru saja';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes} menit lalu';
  if (elapsed.inDays < 1) return '${elapsed.inHours} jam lalu';
  return '${elapsed.inDays} hari lalu';
}

/// One-line sync status; tapping it starts a sync.
class SyncStatusLine extends ConsumerStatefulWidget {
  const SyncStatusLine({this.prefix, this.padding, super.key});

  /// e.g. "Sinkron otomatis" on Cash Flow.
  final String? prefix;
  final EdgeInsetsGeometry? padding;

  @override
  ConsumerState<SyncStatusLine> createState() => _SyncStatusLineState();
}

class _SyncStatusLineState extends ConsumerState<SyncStatusLine> {
  // Keeps "X menit lalu" current while the screen stays open.
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status =
        ref.watch(syncStatusProvider).valueOrNull ?? const SyncStatus();
    final warn =
        status.failedCount > 0 ||
        status.phase == SyncPhase.error ||
        status.phase == SyncPhase.offline;
    final color = status.failedCount > 0 || status.phase == SyncPhase.error
        ? p.expense
        : warn || status.pendingCount > 0
        ? p.accent2
        : p.income;
    final label = syncStatusLabel(status, DateTime.now());
    final r = BorderRadius.circular(p.radiusPill);
    return Padding(
      padding: widget.padding ?? const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: r,
            boxShadow: p.shadowCard,
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: r,
            child: InkWell(
              borderRadius: r,
              onTap: () => ref.read(syncEngineProvider)?.requestSync(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      status.phase == SyncPhase.offline
                          ? Icons.cloud_off_outlined
                          : Icons.cloud_outlined,
                      size: 16,
                      color: p.muted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.prefix == null
                            ? label
                            : '${widget.prefix} · $label',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
