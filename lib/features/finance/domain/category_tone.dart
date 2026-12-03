import '../../../app/theme.dart';

const _tones = [
  ChipTone.accent,
  ChipTone.income,
  ChipTone.plan,
  ChipTone.rose,
  ChipTone.neutral,
  ChipTone.danger,
];

/// Nada chip ikon sebuah kategori: deterministik dari nama (huruf besar/kecil
/// dan spasi pinggir diabaikan). Nama kosong: netral.
ChipTone toneForCategory(String? name) {
  final key = (name ?? '').trim().toLowerCase();
  if (key.isEmpty) return ChipTone.neutral;
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
  }
  return _tones[hash % _tones.length];
}
