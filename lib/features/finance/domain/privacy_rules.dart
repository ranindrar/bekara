/// Privasi transaksi: Keluarga terlihat lengkap, Pribadi selalu ringkasan
/// (pasangan tetap melihat nominal dan tanggal). `PRIVATE_FULL` tidak dipakai
/// lagi; server juga menyimpannya sebagai `PRIVATE_SUMMARY`.
const privateSummaryNote =
    'Pasangan tetap melihat nominal dan tanggal. Keterangan, kategori, dan dompet disembunyikan.';

String privacyForScope(String scope) =>
    scope == 'HOUSEHOLD' ? 'HOUSEHOLD_VISIBLE' : 'PRIVATE_SUMMARY';
