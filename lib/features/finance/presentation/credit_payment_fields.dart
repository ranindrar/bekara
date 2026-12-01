import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import '../../credit/domain/credit_account_option.dart';
import '../../finance/domain/transaction_folding.dart';
import 'credit_purchase_fields.dart';

/// Shown in the sheet when a bill cannot be fetched or paid without a network.
const creditPaymentOfflineMessage =
    'Bayar tagihan butuh koneksi. Coba lagi saat online.';

/// Accounts with a debt to pay, in the order given.
List<CreditAccountOption> creditPayable(List<CreditAccountOption> cards) => [
  for (final card in cards)
    if (rupiahOf(card.outstanding) > BigInt.zero) card,
];

/// Default description of a bill payment.
String creditPaymentDescription(CreditAccountOption card) =>
    'Bayar tagihan ${card.accountName}';

/// Amount text for the field: grouped like the user types it, empty for zero.
String creditPaymentAmountText(BigInt amount) => amount > BigInt.zero
    ? NumberFormat('#,##0', 'id_ID').format(amount.toInt())
    : '';

/// "Bayar tagihan kredit" header and one item per account, for the end of the
/// "Ke" dropdown. [keep] stays listed even without debt (it was preselected).
List<DropdownMenuItem<String>> creditPayItems(
  BuildContext context,
  List<CreditAccountOption> cards, {
  String? keep,
}) {
  final payable = [
    for (final card in cards)
      if (creditCardValue(card) == keep ||
          rupiahOf(card.outstanding) > BigInt.zero)
        card,
  ];
  if (payable.isEmpty) return const [];
  return [
    DropdownMenuItem(
      value: 'group:credit-pay',
      enabled: false,
      child: Text(
        'Bayar tagihan kredit',
        style: TextStyle(
          color: context.palette.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    for (final card in payable)
      DropdownMenuItem(
        value: creditCardValue(card),
        child: Text(
          '${card.accountName} · utang ${formatRupiah(card.outstanding)}',
          overflow: TextOverflow.ellipsis,
        ),
      ),
  ];
}

/// Printed bill box, total debt and the connection note for a bill payment.
class CreditPaymentFields extends StatelessWidget {
  const CreditPaymentFields({
    required this.card,
    required this.bill,
    super.key,
  });

  final CreditAccountOption card;

  /// Null while the bill is being fetched.
  final ({BigInt amount, String? dueDate})? bill;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final due = DateTime.tryParse(bill?.dueDate ?? '');
    final title = due == null
        ? 'Tagihan tercetak'
        : 'Tagihan tercetak · jatuh tempo '
              '${DateFormat('dd MMM yyyy', 'id_ID').format(due)}';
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title)),
                  if (bill != null)
                    Text(
                      formatRupiah(bill!.amount.toString()),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Total utang ${formatRupiah(card.outstanding)}',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const HintBox(
          'Butuh koneksi. Pembayaran dialokasikan ke tagihan tertua lebih '
          'dulu. Tidak dihitung sebagai pengeluaran, karena belanjanya sudah '
          'dicatat.',
        ),
      ],
    );
  }
}
