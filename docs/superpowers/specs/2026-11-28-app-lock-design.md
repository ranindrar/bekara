# Desain singkat: Kunci Aplikasi — Bekara

Tanggal: 28 November 2026 · Status: disetujui product owner

## Maksud
Product owner ingin melindungi data keuangan dari **orang yang memegang HP pengguna lalu membuka aplikasi** yang sudah login. 2FA login (TOTP/SMS) tidak menjawab risiko ini karena sesi sudah aktif. Yang dibutuhkan adalah kunci aplikasi lokal.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan:** kunci opsional dengan biometrik HP (sidik jari/wajah) dan fallback PIN/pola layar kunci HP. Data tidak terlihat sebelum kunci terbuka. Isi aplikasi diburamkan di daftar aplikasi terbaru saat kunci aktif.
- **Non-tujuan:** 2FA login (TOTP/SMS), PIN khusus Bekara, sinkronisasi pengaturan antar perangkat, perubahan server.
- **Anti-tujuan:** pengguna terkunci permanen tanpa jalan keluar; data sekilas terlihat sebelum layar kunci muncul; screenshot diblokir (diputuskan: **tidak diblokir**).

## Pendekatan
1. **`local_auth` + kredensial perangkat (dipilih).** Paket resmi flutter.dev. Tidak menyimpan rahasia sendiri, dan fallback ke PIN/pola HP sudah bawaan.
2. PIN khusus Bekara dengan hash lokal. Ditolak: menambah rahasia yang harus diingat dan dilindungi, plus alur lupa PIN.
3. 2FA TOTP. Ditolak untuk risiko ini; bisa jadi fitur terpisah nanti.

## Desain
- Pengaturan **Lainnya → Keamanan → Kunci aplikasi** (switch) dan **Kunci setelah** (Langsung / 1 menit / 5 menit; bawaan **1 menit**). Mengaktifkan switch langsung meminta verifikasi; bila gagal, switch tetap mati.
- Disimpan per HP lewat `ThemePreferences`-style storage (shared_preferences): `lock.enabled`, `lock.timeoutSeconds` (0/60/300).
- Terkunci saat aplikasi dibuka (cold start) dan saat `AppLifecycleState.resumed` setelah berada di latar belakang ≥ batas waktu.
- **Layar kunci** (gaya Hangat): logo dalam IconTile besar, teks "Bekara terkunci", tombol "Buka kunci" (memanggil autentikasi otomatis sekali saat layar muncul), dan tautan "Keluar dari akun" (sign-out; kunci tetap aktif untuk login berikutnya). Konten aplikasi tidak dibangun di bawah layar kunci; layar kunci menggantikan konten, bukan menutupi.
- **Daftar aplikasi terbaru:** saat `inactive`/`paused` dan kunci aktif, tampilkan lapisan penutup (logo di latar background) di atas konten, sehingga cuplikan multitasking tidak memperlihatkan saldo. Tanpa `FLAG_SECURE`, jadi screenshot tetap boleh.
- HP tanpa biometrik maupun layar kunci: switch dinonaktifkan dengan keterangan "Atur kunci layar HP terlebih dahulu".
- Android: `MainActivity` menjadi `FlutterFragmentActivity`; izin `USE_BIOMETRIC`. Teks prompt biometrik berbahasa Indonesia.

## Diserahkan ke builder
Ikon dan teks pendukung. Penempatan lapisan penutup (overlay di `MaterialApp.builder`). Struktur file mengikuti pola tema (`lib/app/security/`).
