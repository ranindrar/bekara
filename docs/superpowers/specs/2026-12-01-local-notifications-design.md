# Desain singkat: Notifikasi Lokal

Tanggal: 1 Desember 2026 · Status: disetujui product owner, dieksekusi tanpa deploy production.

## Maksud
Bekara belum punya notifikasi HP. Satu-satunya pengingat adalah daftar "Pengingat" di dalam tab Kredit, yang hanya terlihat kalau tab itu dibuka. Product owner ingin diingatkan tanpa membuka aplikasi. Notifikasi dijadwalkan oleh HP sendiri, sehingga tidak butuh server, tetap jalan offline, dan sejalan dengan offline-first.

## Keputusan product owner (semua aktif bawaan)
1. **Tagihan kredit H-1, jam 08:00**: "Tagihan <akun> jatuh tempo besok · Rp<sisa>".
2. **Tagihan rutin jatuh tempo, jam 08:00 di hari-H**: "<nama tagihan> jatuh tempo hari ini · perkiraan Rp<nominal>".
3. **Pengingat catat harian, jam 20:00**: "Sudah catat pengeluaran hari ini?". Jamnya bisa diganti.

Push dari server (aktivitas pasangan) tidak termasuk.

## Pendekatan
1. **`flutter_local_notifications` + `timezone` (dipilih).** Penjadwalan ulang dijalankan setiap kali data selesai disinkron dan saat app dibuka. Semua jadwal lama dibatalkan, lalu dijadwalkan ulang 30 hari ke depan dari data lokal. Pengingat harian memakai `matchDateTimeComponents: time`.
2. WorkManager di latar belakang. Ditolak: lebih rumit, dan penjadwalan ulang saat sinkron sudah cukup.

## Detail
- **Halaman Pengaturan → Notifikasi:** tiga sakelar ditambah pemilih jam untuk pengingat harian. Pilihan disimpan lokal (preferensi yang sudah ada, `ThemePreferences`/sejenisnya). Ada tombol "Kirim contoh notifikasi".
- **Izin Android 13+:** `POST_NOTIFICATIONS` diminta saat pertama membuka halaman Notifikasi, atau saat pertama app dibuka setelah login. Kalau ditolak, halaman menampilkan penjelasan dan tombol ke pengaturan sistem.
- **Jam tepat:** memakai alarm *inexact* (`AndroidScheduleMode.inexactAllowWhileIdle`) supaya tidak butuh izin exact alarm. Toleransi beberapa menit bisa diterima.
- **Sumber data**
  - Tagihan kredit: cache lokal `local_credit_bills` (status belum lunas, `dueDate`).
  - Tagihan rutin: occurrence `PENDING` dari Cash Flow. Selama Cash Flow masih online, data ini disimpan ke cache lokal sederhana setiap kali halaman Cash Flow atau sinkron mengambilnya. Kalau belum pernah diambil, tidak ada notifikasi tagihan rutin.
  - Mengetuk notifikasi membuka app di tab yang relevan (Kredit atau Cash Flow; pengingat harian membuka form Catat).
- **Saat keluar akun:** semua notifikasi dibatalkan.
- **Test**
  - unit fungsi murni `buildSchedule(...)`: dari daftar tagihan, occurrence, dan preferensi menjadi daftar notifikasi (id stabil, waktu, teks). Termasuk tagihan yang sudah lunas tidak dijadwalkan, H-1 yang sudah lewat tidak dijadwalkan, sakelar mati tidak menjadwalkan, dan zona waktu Asia/Jakarta;
  - widget halaman Notifikasi.
  - Plugin dibungkus interface `NotificationScheduler` supaya bisa dipalsukan.
- Mockup acuan: mode rencana, Pengaturan → Notifikasi.
