import 'package:flutter/material.dart';

import '../../../ui/ui.dart';

/// Cicilan per bulan dari pokok + biaya; cicilan terakhir menyerap sisa.
class InstallmentPreview extends StatelessWidget {
  const InstallmentPreview({
    super.key,
    required this.principal,
    required this.fee,
    required this.tenor,
  });

  final String principal;
  final String fee;
  final int tenor;

  @override
  Widget build(BuildContext context) {
    final principalValue = _inputNumber(principal);
    final feeValue = _inputNumber(fee);
    if (principalValue <= 0 || feeValue < 0) return const SizedBox.shrink();
    final total = principalValue + feeValue;
    final principalRegular = (principalValue * 100 ~/ tenor) / 100;
    final feeRegular = (feeValue * 100 ~/ tenor) / 100;
    final regular = principalRegular + feeRegular;
    final last = total - (regular * (tenor - 1));
    return HintBox(
      'Total ${formatRupiah(total)} · $tenor cicilan · '
      '${formatRupiah(regular)}${tenor == 1 ? '' : ', terakhir ${formatRupiah(last)}'}',
    );
  }
}

num _inputNumber(String value) {
  final normalized = value.trim().replaceAll('.', '').replaceAll(',', '.');
  return num.tryParse(normalized) ?? -1;
}
