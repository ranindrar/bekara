import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../credit/domain/credit_account_option.dart';
import '../../credit/presentation/installment_preview.dart';

/// Value of a card in the "Bayar pakai" dropdown, apart from wallet ids.
String creditCardValue(CreditAccountOption card) => 'cr:${card.id}';

/// "Kartu kredit & PayLater" header and one item per account, for the end of
/// the "Bayar pakai" dropdown.
List<DropdownMenuItem<String>> creditCardItems(
  BuildContext context,
  List<CreditAccountOption> cards,
) {
  if (cards.isEmpty) return const [];
  return [
    DropdownMenuItem(
      value: 'group:credit',
      enabled: false,
      child: Text(
        'Kartu kredit & PayLater',
        style: TextStyle(
          color: context.palette.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    for (final card in cards)
      DropdownMenuItem(
        value: creditCardValue(card),
        child: Text(
          '${card.accountName} · sisa limit ${formatRupiah(card.remainingLimit)}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
  ];
}

/// Hint under the scope choice when the card forces it, else null.
String? creditScopeHint(CreditAccountOption card) => switch (card.lockedScope) {
  'PRIVATE' => 'PayLater selalu tercatat Pribadi.',
  'HOUSEHOLD' => 'Kartu keluarga selalu tercatat Keluarga.',
  _ => null,
};

num _number(String value) =>
    num.tryParse(value.trim().replaceAll('.', '').replaceAll(',', '.')) ?? -1;

/// Extra fields for a card purchase: remaining limit, installment, cost.
class CreditPurchaseFields extends StatelessWidget {
  const CreditPurchaseFields({
    required this.card,
    required this.amount,
    required this.fee,
    required this.tenor,
    required this.onTenorChanged,
    required this.onChanged,
    super.key,
  });

  final CreditAccountOption card;
  final TextEditingController amount;
  final TextEditingController fee;
  final int tenor;
  final ValueChanged<int> onTenorChanged;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final over =
        _number(amount.text) > (num.tryParse(card.remainingLimit) ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: p.track),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(child: Text('Sisa limit ${card.accountName}')),
              Text(
                formatRupiah(card.remainingLimit),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        if (over)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Melebihi sisa limit. Tetap bisa dicatat, akun akan ditandai '
              '"Limit terlampaui".',
              style: TextStyle(color: p.error),
            ),
          ),
        DropdownButtonFormField<int>(
          key: ValueKey('credit-tenor-$tenor'),
          initialValue: tenor,
          decoration: const InputDecoration(labelText: 'Cicilan'),
          items: [
            for (var i = 1; i <= 36; i++)
              DropdownMenuItem(
                value: i,
                child: Text(i == 1 ? 'Bayar penuh' : '$i bulan'),
              ),
          ],
          onChanged: (value) => onTenorChanged(value ?? 1),
        ),
        TextField(
          controller: fee,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Biaya/bunga (opsional)',
          ),
          onChanged: (_) => onChanged(),
        ),
        InstallmentPreview(principal: amount.text, fee: fee.text, tenor: tenor),
      ],
    );
  }
}
