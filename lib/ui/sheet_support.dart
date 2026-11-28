import 'package:flutter/material.dart';

/// Membuang controller saat sheet benar-benar dilepas (setelah animasi
/// tutup), bukan saat Future show selesai.
class DisposeWith extends StatefulWidget {
  const DisposeWith({
    super.key,
    required this.controllers,
    required this.child,
  });

  final List<ChangeNotifier> controllers;
  final Widget child;

  @override
  State<DisposeWith> createState() => _DisposeWithState();
}

class _DisposeWithState extends State<DisposeWith> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Pesan galat sheet. Panggil [bind] dari builder sheet; [show] hanya
/// menulis ke sheet bila sheet masih terpasang dan rutenya masih teratas
/// (mis. tidak tertutup date picker). Bila false, pemanggil memakai SnackBar.
class SheetError {
  String? message;
  BuildContext? _context;
  StateSetter? _setState;
  ModalRoute<Object?>? _route;

  void bind(BuildContext context, StateSetter setState) {
    _context = context;
    _setState = setState;
    _route = ModalRoute.of(context);
  }

  bool show(String value) {
    final context = _context;
    final setState = _setState;
    if (context == null || setState == null || !context.mounted) return false;
    if (_route?.isCurrent != true) return false;
    setState(() => message = value);
    return true;
  }
}

class SheetErrorText extends StatelessWidget {
  const SheetErrorText(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}
