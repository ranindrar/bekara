# Desain singkat: Logo dan Ikon Aplikasi — Bekara

Tanggal: 29 November 2026 · Status: disetujui product owner

## Maksud
Product owner ingin identitas visual Bekara (rumah + huruf "B" + keluarga) dipakai sebagai ikon aplikasi dan logo di dalam aplikasi. Saat ini ikon masih bawaan Flutter, splash putih polos, dan layar login/kunci memakai ikon dompet generik.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan:** ikon launcher Android (adaptive + monokrom), splash berlogo, dan komponen `BekaraLogo` di layar-layar bermerek.
- **Non-tujuan:** mengubah palet/tema (tetap Jingga Senja dan tema lain apa adanya), ilustrasi onboarding (`cmrb74`, ditunda), logo SVG/cetak, iOS.
- **Anti-tujuan:** logo terlihat buram/bergerigi di ikon; bentuk ikon terang, gelap, dan monokrom berbeda satu sama lain; warna logo bentrok dengan tombol aplikasi.

## Pendekatan
1. **Proses gambar Gemini → PNG + `flutter_launcher_icons` (dipilih).** Cepat, setia pada gambar yang dipilih product owner, tool hanya dev dependency.
2. Gambar ulang sebagai SVG + `flutter_svg`. Ditolak untuk sekarang: hasil bisa menyimpang dari gambar pilihan, lebih lama, menambah dependency runtime.
3. Mipmap/XML adaptive dibuat manual. Ditolak: rawan salah ukuran dan repot bila logo berganti.

## Keputusan product owner
- Sumber: `Downloads/8a4de10f-ec14-4e73-b3cb-f2fc4386c51e.webp` (1024×1024), rekreasi Gemini dari logo awal (cerobong kiri, sisi kanan membentuk "B", anak sebagai ruang negatif).
- Warna **varian B**: rumah/"B" teal `#2A9D8F`, keluarga oranye `#E07A3F` (sama dengan `accent` Jingga Senja).
- Tema aplikasi tidak berubah; hanya logo yang baru.

## Desain
- **Aset** `assets/brand/`: `bekara_mark.png` (1024, latar transparan; ruang negatif anak ikut transparan), `bekara_mark_mono.png` (siluet satu warna untuk themed icon), dan foreground adaptive ber-padding zona aman. Diproses dari webp dengan skrip PowerShell (WIC + System.Drawing; Python tidak terpasang): latar putih → alfa, tiap piksel dipetakan ke tinta teal/oranye lalu diwarnai ulang ke kode varian B, tepi anti-alias dipertahankan. Skrip disimpan di `tool/brand/` agar bisa diulang.
- **Ikon Android** via `flutter_launcher_icons` (dev dependency): adaptive background `#FFF8EF`, foreground logo, monochrome dari siluet, ikon legacy ikut dibuat.
- **Splash:** `launch_background.xml` latar `#FFF8EF` + logo di tengah; `values-night` latar `#1B1A1F`; Android 12+ (`values-v31`, `values-night-v31`) memakai `windowSplashScreenBackground` warna yang sama dan ikon launcher.
- **`BekaraLogo`** (`lib/ui/`): simbol + tulisan opsional "Bekara" (Plus Jakarta Sans ExtraBold, warna `palette.ink`), ukuran dapat diatur. Warna logo tidak berubah di mode gelap (kontras cukup di `#1B1A1F`).
- **Dipasang di:** halaman login (ganti ikon dompet), layar kunci dan penutup privasi (`lock_gate.dart`, ganti ikon dompet/gembok besar), layar error bootstrap, header onboarding household.

## Diserahkan ke builder
Ukuran logo per layar, padding zona aman foreground (~66%), nama file aset, struktur skrip. Ikon gembok kecil di daftar pengaturan tetap ikon biasa.

## Verifikasi
`flutter analyze`, `flutter test` (test widget `BekaraLogo`), build APK debug dan cek ikon/splash di emulator.
