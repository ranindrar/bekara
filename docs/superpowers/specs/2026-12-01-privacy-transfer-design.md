# Desain: Privasi Transparan dan Transfer ke Dompet Pasangan

Tanggal: 1 Desember 2026 · Status: disetujui product owner ("kerjakan semuanya"), dieksekusi tanpa deploy production.

## Maksud
Product owner ingin keuangan keluarga **transparan**: jumlah uang selalu terlihat oleh pasangan, dan hanya rincian yang boleh ditutup sesekali, misalnya untuk kado atau uang pribadi. Saat ini ada dua cara uang bisa "hilang tanpa jejak":
- transaksi `PRIVATE_FULL` (tidak terlihat sama sekali oleh pasangan);
- dompet yang disembunyikan (`partner_visible = false`).

Selain itu, transfer ke dompet pribadi pasangan tidak bisa dilakukan. Kalaupun dibuka, transfer itu tercatat Pribadi milik pengirim, sehingga penerima melihat saldonya naik tanpa transaksi.

Pasangan ini **tidak** punya uang yang benar-benar dipakai berdua. Product owner mengira "dompet bersama" berarti total uang berdua, padahal itu adalah angka "Bekal keluarga" di Beranda.

## Tujuan / non-tujuan / anti-tujuan
- **Tujuan**
  1. Hanya ada dua cakupan saat mencatat: **Keluarga** (bawaan) dan **Pribadi (ringkasan)**. Pasangan selalu melihat nominal dan tanggal; keterangan, kategori, dan dompet transaksi pribadi disembunyikan.
  2. Semua dompet **selalu terlihat** pasangan. Sakelar sembunyikan dompet dihapus dari UI.
  3. Transfer bisa ke **dompet mana pun milik pasangan**. Transfer antar pasangan terlihat penuh oleh keduanya.
  4. Label pilihan dompet bersama diganti "Dipakai berdua (mis. uang tunai di rumah)".
- **Non-tujuan:** aturan siapa boleh mengambil dari dompet bersama; menghapus kolom atau enum dari database; kredit kartu household.
- **Anti-tujuan**
  - App 0.1.0 yang sudah terpasang rusak.
  - Data lama `PRIVATE_FULL` tetap tersembunyi setelah migrasi.
  - Transfer ke pasangan tercatat dua kali, atau hilang dari salah satu sisi.

## Pendekatan
1. **Ubah aturan di server + UI (dipilih).**
   - Server memperlakukan `PRIVATE_FULL` sebagai `PRIVATE_SUMMARY`: data lama dimigrasi, dan input baru `PRIVATE_FULL` diterima tapi disimpan sebagai `PRIVATE_SUMMARY` demi kompatibilitas app lama.
   - `wallet_visible_to_me` selalu `true` untuk anggota household. Kolom `partner_visible` dibiarkan tapi diabaikan.
   - `post_transfer` menerima tujuan dompet aktif milik anggota household mana pun. Transfer lintas pemilik disimpan dengan `scope = 'HOUSEHOLD'`, `privacy = 'HOUSEHOLD_VISIBLE'`.
2. Hanya mengubah UI. Ditolak: data lama dan server tetap menyembunyikan, sehingga tujuan transparansi tidak tercapai.

## Desain
- **Migration `202612010003_privacy_transfer.sql`** (nomor menyesuaikan urutan setelah paket akun):
  - `update transaction_aggregates set privacy='PRIVATE_SUMMARY' where privacy='PRIVATE_FULL'`.
  - Fungsi tulis (`post_transaction`, `correct_transaction`, `post_credit_purchase`, import) memetakan `PRIVATE_FULL` → `PRIVATE_SUMMARY`. Bisa lewat trigger `before insert or update` pada `transaction_aggregates` (lebih sedikit fungsi yang disentuh; pilihan builder).
  - `wallet_visible_to_me(...)` mengembalikan `true`. Masking di `list_transactions` untuk transaksi pasangan hanya bergantung pada cakupan dan privasi.
  - Kredit pribadi tetap tampil sebagai "Kredit pribadi" untuk pasangan. Ini perilaku yang sudah ada dan tidak berubah.
  - `post_transfer`:
    - sumber harus milik pemanggil (tetap);
    - tujuan boleh dompet aktif non-kredit mana pun di household yang sama;
    - kalau pemilik tujuan ≠ pemanggil, aggregate disimpan `scope='HOUSEHOLD'`, `privacy='HOUSEHOLD_VISIBLE'`.
  - `list_transactions`:
    - transfer lintas pemilik menampilkan sisi penerima kepada penerima;
    - satu baris per transfer untuk masing-masing pihak: pengirim melihat "Ke <nama> · <dompet tujuan>", penerima melihat "Masuk dari <nama> · <dompet asal>";
    - tambah kolom `counterpart_name` dan `direction` yang benar per pihak.
  - pgTAP:
    - data `PRIVATE_FULL` lama menjadi ringkasan;
    - input `PRIVATE_FULL` disimpan sebagai ringkasan;
    - pasangan melihat nominal transaksi pribadi, tanpa keterangan, kategori, atau dompet;
    - dompet dengan `partner_visible=false` tetap terlihat;
    - transfer ke dompet pribadi pasangan diterima dan terlihat penuh oleh keduanya dengan arah yang benar;
    - transfer ke dompet di household lain ditolak;
    - transfer ke dompet kredit ditolak.
- **App**
  - Form Catat: pilihan "Siapa yang boleh melihat?" menjadi Keluarga (bawaan) / Pribadi. Saat Pribadi dipilih, tampil keterangan "Pasangan tetap melihat nominal dan tanggal. Keterangan, kategori, dan dompet disembunyikan." Dropdown privasi dihapus.
  - Belanja kredit pribadi: pilihan privasi dihapus, dan selalu ringkasan.
  - Dompet: ikon mata dihapus. Label "Pribadi · selalu terlihat pasangan". Tambah dompet: sakelar "Terlihat oleh pasangan" dihapus, dan pilihan kepemilikan berbunyi "Dompet pribadi" / "Dipakai berdua (mis. uang tunai di rumah)", dengan petunjuk bahwa total keluarga di Beranda sudah menggabungkan semua dompet.
  - Transfer: tujuan dikelompokkan "Dompetku" / "Dompet pasangan" (`TransactionSelection.transferDestinations` diperbarui). Baris transaksi menampilkan "Ke Sari · Mandiri Sari" atau "Masuk dari Randy · BCA".
  - Test: unit untuk pengelompokan tujuan transfer; widget untuk form Catat tanpa dropdown privasi dan untuk dompet tanpa ikon mata.
- **Dampak ke offline-first:** rencana `docs/superpowers/plans/2026-11-30-offline-first.md` memakai "aturan masking yang sama dengan `list_transactions`". Setelah paket ini, aturan itu sudah memuat perubahan di atas. Rencana itu perlu catatan bahwa `PRIVATE_FULL` tidak ada lagi dan transfer lintas pemilik terlihat oleh penerima.
- Mockup acuan: `docs/mockup/index.html` mode rencana. Contoh transaksi t30/t31 milik Sari, Catat → Pribadi, Dompet, Transfer.
