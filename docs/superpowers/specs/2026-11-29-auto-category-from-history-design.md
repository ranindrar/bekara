# Rancangan: Kategori Otomatis dari Riwayat

| Informasi | Nilai |
|---|---|
| Status | Draf, menunggu persetujuan |
| Tanggal | 29 November 2026 |
| Branch | `feat/auto-category` (di atas `feat/warm-theme`) |
| Ditunda | Split transaksi (rancangan terpisah nanti) |

## 1. Maksud

Mencatat transaksi harus secepat mengisi Google Form dulu. Saat pengguna mengetik keterangan (misal "indomaret"), Bekara menyarankan kategori, dompet, dan cakupan yang biasa ia pakai untuk keterangan serupa. Import CSV memakai saran yang sama sehingga tiap baris mutasi bank langsung terkategori, bukan satu kategori untuk semua baris.

Pengguna: suami dan istri, satu household, pemakaian pribadi (bukan publik).

## 2. Tujuan, non-tujuan, anti-tujuan

**Tujuan**
- Form "Catat transaksi": saran muncul dari keterangan yang diketik, satu ketuk untuk menerapkan.
- Saran berjalan **offline** (data di Drift).
- Import CSV: tiap baris mendapat kategori dari riwayat, bisa diubah di preview; baris tanpa kecocokan memakai kategori bawaan yang dipilih pengguna (perilaku sekarang).
- Belajar otomatis setiap kali transaksi disimpan, tanpa pengaturan.

**Non-tujuan**
- Aturan manual ("jika keterangan mengandung X maka kategori Y").
- Machine learning / fuzzy matching canggih.
- Saran nominal atau tanggal.
- Transfer dan pembayaran kredit (hanya INCOME/EXPENSE).
- Split transaksi.

**Anti-tujuan (gagal walaupun "jalan")**
- Saran mengubah pilihan yang sudah diatur pengguna tanpa ia sadari.
- Saran membocorkan data pasangan: kategori pribadi, dompet tersembunyi, atau keterangan transaksi privat pasangan.
- Saran menyodorkan dompet/kategori yang tidak boleh atau tidak bisa dipakai (diarsip, milik pasangan, beda jenis), lalu Simpan gagal.
- Data saran akun A terlihat setelah login sebagai akun B di HP yang sama.

## 3. Kondisi sekarang

- Form transaksi (`finance_home_page.dart`, branch `feat/warm-theme`): urutan Jenis → Dompet → Kategori → Nominal → **Keterangan** → Tanggal. Kategori bawaan = kategori pertama yang cocok jenis/cakupan.
- Riwayat transaksi **tidak di-cache** di Drift; `list_transactions` (online, maks. 200) hanya mengembalikan `category_name`/`wallet_name`, tanpa ID.
- Drift schema v3; belum ada tabel riwayat.
- Import (`import_service.dart:32`): semua EXPENSE → satu `expenseCategoryId`, semua INCOME → satu `incomeCategoryId`; satu dompet dan satu cakupan per batch. UI import ada di `credit_page.dart` (~baris 1107).

## 4. Pendekatan yang dipertimbangkan

| | Pendekatan | Untung | Rugi |
|---|---|---|---|
| **A (dipilih)** | Tabel saran lokal di Drift, diisi saat menyimpan + di-*seed* sekali dari RPC server baru yang hanya mengembalikan transaksi milik sendiri | Offline, cepat, privasi aman (hanya data sendiri), riwayat lama langsung terpakai | Satu migration server kecil + Drift v4 |
| B | Cache seluruh transaksi di Drift lalu cari di sana | Berguna juga untuk daftar transaksi offline | Jauh lebih besar; harus ikut aturan privasi/sync/tombstone transaksi |
| C | Tanya server setiap kali mengetik | Tanpa perubahan Drift | Tidak jalan offline; lambat |

Juga dipertimbangkan: belajar dari transaksi household pasangan. Ditolak untuk versi ini: pasangan bisa memakai dompet yang tidak boleh dipakai pengguna, dan keterangan privat tidak boleh ikut. **Keputusan: hanya riwayat sendiri.** *(Diputuskan Claude; pengguna menyerahkan pilihan dan dapat mengubahnya.)*

## 5. Rancangan

### 5.1 Data lokal: `LocalDescriptionHints` (Drift v4)

Satu baris per (pengguna, jenis, kunci keterangan, kategori, dompet, cakupan):

| Kolom | Isi |
|---|---|
| `ownerId` | ID pengguna; semua query difilter dengan pengguna yang login |
| `kind` | `INCOME` / `EXPENSE` |
| `descriptionKey` | keterangan yang dinormalisasi (lihat 5.3) |
| `categoryId`, `walletId`, `scope`, `privacyMode` | pilihan yang dipakai |
| `useCount` | berapa kali kombinasi ini dipakai |
| `lastUsedAt` | terakhir dipakai |

Primary key: (`ownerId`, `kind`, `descriptionKey`, `categoryId`, `walletId`, `scope`). Upgrade `from < 4` membuat tabel; tidak menyentuh tabel lain. Backup/restore tidak perlu menyertakan tabel ini (bisa dibangun ulang dari server).

### 5.2 Mengisi data

1. **Saat menyimpan** INCOME/EXPENSE dari form (status *committed* maupun *queued*), upsert hint: `useCount + 1`, `lastUsedAt = now`. Ini bekerja offline.
2. **Seed dari server**: RPC baru `my_description_hints(since date)` (security definer, `owner_id = auth.uid()`, household aktif, kind INCOME/EXPENSE, status aktif/tidak di-reverse, 12 bulan terakhir) mengembalikan `description`, `kind`, `category_id`, `wallet_id`, `scope`, `privacy`, `use_count`, `last_used`. Normalisasi dilakukan di Flutter agar satu sumber aturan. Dipanggil saat login/sync bila online, paling sering sekali sehari; hasilnya menggantikan baris seed (upsert, bukan menghapus hint dari simpan lokal).
3. **Ganti akun**: `clearUserScopedData` sudah mengosongkan semua tabel Drift saat akun berganti, termasuk tabel ini; query tetap memfilter `ownerId`. Timestamp seed disimpan per pengguna agar akun baru langsung di-seed.

### 5.3 Normalisasi dan pencocokan

- Normalisasi: huruf kecil, buang angka dan tanda baca, rapikan spasi. `"Indomaret 12/11 susu"` → `"indomaret susu"`.
- Pencocokan saat mengetik (minimal 3 huruf; hint dimuat ke memori saat form dibuka sehingga tanpa debounce): kandidat = hint pengguna dengan `kind` sama yang `descriptionKey`-nya **diawali** teks yang diketik, atau **kata pertamanya** sama. Peringkat: kecocokan penuh > awalan > kata pertama, lalu `useCount`, lalu `lastUsedAt`.
- Hint yang dipakai sekali dan lebih dari 12 bulan lalu boleh diabaikan.

### 5.4 Validasi sebelum menyarankan

Setiap bagian saran divalidasi terhadap data form saat ini; bagian yang tidak valid **dibuang**, bukan menggagalkan seluruh saran:
- Kategori: masih ada di `allCategories`, aktif, cocok `kind` dan `scope` yang disarankan.
- Dompet: ada di dompet yang boleh dipakai pengguna untuk transaksi (`transactionWallets`).
- Cakupan/privasi: nilai enum valid.
Bila kategori hint teratas tidak valid, hint berikutnya dicoba; bila tidak ada yang valid, saran tidak ditampilkan (kategori adalah inti saran).

### 5.5 Form "Catat transaksi"

- Di bawah field Keterangan muncul satu chip: `Saran: Belanja Rumah · BCA · Household`.
- Ketuk chip → kategori, dompet, cakupan (dan privasi) terisi. Field di atasnya ikut berubah dan terlihat.
- Saran **tidak diterapkan otomatis** (anti-tujuan pertama). *(Keputusan Claude.)*
- Chip hilang bila pengguna menghapus teks, tidak ada kecocokan, atau saran sudah sama dengan pilihan saat ini.
- Hanya untuk INCOME/EXPENSE; tidak tampil di mode Transfer.

```
Kategori   [ Makanan            v ]
Nominal    [ 45.000               ]
Keterangan [ indom|               ]
           ( ✨ Saran: Belanja Rumah · BCA · Household )
```

### 5.6 Import CSV

- Setelah preview dibuat, setiap baris dicocokkan (pencocokan kata pertama/awalan seperti 5.3, dengan `kind` baris).
- Hanya **kategori** yang diambil dari hint; dompet dan cakupan tetap satu untuk seluruh batch (perilaku sekarang). Hint dengan cakupan berbeda dari cakupan batch tidak dipakai.
- Preview menampilkan kategori per baris, bisa diubah per baris; baris tanpa kecocokan memakai kategori bawaan batch. Ringkasan: "32 dari 40 baris terkategori dari riwayat".
- `ImportService.commit` menerima kategori per baris. RPC `commit_import_batch` sudah menerima `categoryId` per baris, jadi server tidak berubah untuk import.
- Setelah commit berhasil, baris yang di-import ikut menambah hint.

### 5.7 Perubahan server

Satu migration: fungsi `my_description_hints`. Tidak ada tabel baru, tidak mengubah fungsi lama. Grant hanya `authenticated`. pgTAP: hanya transaksi milik pemanggil; transaksi pasangan (termasuk HOUSEHOLD) tidak muncul; transaksi yang di-reverse tidak dihitung. Deploy ke production hanya setelah persetujuan pengguna, dengan backup seperti deploy sebelumnya.

## 6. Kendala

- Pekerjaan dilakukan di worktree `D:\Project\Bekara-auto-category`. Branch ini dibangun di atas `feat/warm-theme` (main tertinggal 23 commit dan form transaksi ada di sana). Bila `feat/warm-theme` berubah lagi sebelum di-merge, rebase branch ini ke atasnya.
- Logika normalisasi, pencocokan, dan validasi diletakkan di `lib/features/finance/domain/` sebagai kode murni agar mudah di-unit test.
- Tidak mencatat keterangan transaksi di log (aturan logging yang berlaku).

## 7. Diserahkan ke pelaksana

- Nama file/kelas, bentuk provider Riverpod, detail debounce.
- Cara menampilkan dropdown kategori per baris di preview import.
- Kapan tepatnya seed dipanggil (bootstrap vs setelah sync), selama tidak lebih dari sekali sehari dan tidak memblokir UI.

## 8. Pengujian

- Unit test: normalisasi, peringkat, validasi (kategori diarsip, dompet pasangan, beda jenis), filter `ownerId`.
- Widget test: chip muncul/hilang, ketuk chip mengisi field, tidak ada perubahan tanpa ketukan.
- pgTAP untuk `my_description_hints` (lihat 5.7).
- Smoke emulator: catat offline → saran muncul di transaksi berikutnya; import CSV contoh dengan kategori per baris; login suami lalu istri tidak melihat saran suami.
