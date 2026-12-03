# Progres UI modern

## Tugas 1: Fondasi design system
- Token (`bekara_tokens.dart`), 12 widget baru di `lib/ui/`, tema global (tombol kapsul, nav pil, FAB kapsul, sheet 30, kartu 20).
- Tes: 608 lulus (585 awal + 23 baru). `flutter analyze` bersih.
- Deviasi: indikator `NavigationBar` memakai `accentStrong` (bukan `accent`) agar ikon putih lulus AA; tinggi tombol tetap 52 (tes lama menegaskannya); sudut atas nav 28 belum diterapkan (tidak ada properti tema, ditunda ke pembungkus di halaman utama); `HeroCard` lebih tinggi sehingga satu tes Cash Flow memakai `ensureVisible`. Ujung `heroGradient` digelapkan hanya bila kontras putih < 3.0. Tanggal di `PeriodBar` memakai `date_labels.dart` (tanpa locale) agar aman di tes.
