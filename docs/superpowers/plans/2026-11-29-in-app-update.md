# In-App Update Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bekara mengecek `latest.json` di Supabase Storage, menawarkan atau mewajibkan update, mengunduh APK, dan membuka installer Android. Rilis dilakukan dengan satu perintah Node.

**Architecture:** Logika murni (`AppRelease`, `decideUpdate`) di `lib/features/app_update/domain/`. Pengambilan manifest lewat `http` dan versi terpasang lewat `package_info_plus` di `data/`. `UpdateGate` duduk di `MaterialApp.builder` di dalam `LockGate`; gate ini menampilkan overlay "versi baru" atau layar penuh "wajib update". Installer dibungkus interface agar bisa dipalsukan di test. APK release ditandatangani keystore sendiri.

**Tech Stack:** Flutter, Riverpod 2, `http`, `package_info_plus`, `ota_update`, Supabase Storage (bucket publik), Node (`tool/release.mjs`), Supabase CLI via `npx supabase`.

**Spec:** `docs/superpowers/specs/2026-11-29-in-app-update-design.md`

## Global Constraints

- Worktree: `D:\Project\Bekara-in-app-update`, branch `feat/in-app-update`. Flutter: `C:\Development\flutter\bin\flutter.bat`. Supabase CLI: `npx supabase`. Python tidak tersedia.
- Bucket: `app-releases` (publik). Objek: `latest.json` dan `bekara-<version>.apk`.
- Field `latest.json`: `version` (string), `build` (int), `min_build` (int), `apk` (nama file), `notes` (string), `released_at` (ISO-8601 string).
- URL manifest: `${SUPABASE_URL}/storage/v1/object/public/app-releases/latest.json`.
- Versi pertama: `0.1.0+2`. `versionCode` selalu naik.
- Keystore: `D:\Project\Bekara-backups\keystore\bekara-release.jks`, alias `bekara`. `android/key.properties` wajib masuk `.gitignore`. Tanpa `key.properties`, build release **gagal** (tidak boleh kembali ke kunci debug).
- Teks UI berbahasa Indonesia. Tidak ada secret (password keystore, service-role key) di repo.
- Tidak ada migration database.
- `android.builtInKotlin=false` tetap. Kalau `ota_update` tidak bisa di-build dengan toolchain ini, pakai fallback di Task 4.
- Langkah yang menyentuh production (membuat bucket, mengunggah rilis) dan langkah uninstall di HP butuh persetujuan product owner pada saat itu.

## Review Focus

1. **Manifest ter-cache CDN:** setelah rilis, app harus melihat versi baru dalam hitungan menit, bukan sejam. → Script mengunggah `latest.json` dengan `cache-control: max-age=60`, dan klien menambah query `?t=<epoch>` (Task 3 test `manifestUri adds cache-buster`, Task 6).
2. **Offline, timeout, atau JSON rusak saat app dibuka:** app tetap bisa dipakai tanpa error atau dialog. → Task 3 test `returns null on network error / bad json / non-200`.
3. **Unduhan gagal di tengah atau izin instal ditolak:** pengguna melihat pesan dan bisa mencoba lagi. Layar wajib update tidak boleh macet. → Task 4 test `shows retry after installer error`.
4. **Manifest lebih lama atau sama dengan versi terpasang** (misalnya APK dipasang manual lebih baru): tidak ada tawaran "update" ke versi yang sama atau lebih rendah. → Task 2 test `same or older build => none`.
5. **Layar kunci aktif:** layar kunci tetap tampil di atas tawaran update. → Task 4 menempatkan `UpdateGate` di dalam `LockGate`, dengan test `update overlay is not built while locked`.

---

### Task 1: Release signing dan versi 0.1.0+2

**Files:**
- Modify: `android/app/build.gradle.kts` (blok `buildTypes.release`, tambah `signingConfigs.release`)
- Modify: `.gitignore` (tambah `android/key.properties`, `*.jks`, `*.keystore`)
- Modify: `pubspec.yaml` (`version: 0.1.0+2`)
- Create (di luar repo): `D:\Project\Bekara-backups\keystore\bekara-release.jks`, `android/key.properties` (gitignored)

**Interfaces:**
- Produces: `flutter build apk --release` menghasilkan APK bertanda tangan keystore release.

- [ ] **Step 1: Buat keystore.** Pakai `keytool` dari JBR Android Studio (cari `keytool.exe` di bawah `C:\Program Files\Android\Android Studio\jbr\bin`). Buat password acak 24 karakter dan pakai yang sama untuk store dan key.
  `keytool -genkeypair -v -keystore D:\Project\Bekara-backups\keystore\bekara-release.jks -alias bekara -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Bekara, O=Bekara, C=ID" -storepass <pw> -keypass <pw>`
  Expected: file `.jks` ada.
- [ ] **Step 2: Tulis `android/key.properties`** berisi `storeFile=D:/Project/Bekara-backups/keystore/bekara-release.jks`, `storePassword`, `keyPassword`, `keyAlias=bekara`. Tulis juga `D:\Project\Bekara-backups\keystore\README.txt` berisi alias, password, dan fingerprint SHA-256 (`keytool -list -v`). Beri tahu product owner untuk menyalin folder itu ke cloud atau flashdisk dan menyimpan password di password manager.
- [ ] **Step 3: Ubah `build.gradle.kts`.** Baca `key.properties` dengan `java.util.Properties` dari `rootProject.file("key.properties")`. Kalau file ada, buat `signingConfigs.create("release")` dan pakai di `buildTypes.release`. Kalau tidak ada dan task yang diminta adalah release (`gradle.startParameter.taskNames` mengandung "Release"), `throw GradleException("android/key.properties tidak ada: build release butuh keystore Bekara (lihat docs/release.md)")`. Debug build tidak terpengaruh.
- [ ] **Step 4: `.gitignore` dan `pubspec.yaml`** sesuai daftar Files.
- [ ] **Step 5: Verifikasi.**
  Run: `flutter build apk --release --dart-define-from-file=../Bekara/config/dev.json`
  Expected: sukses. Lalu `apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk` (dari `%LOCALAPPDATA%\Android\Sdk\build-tools\<versi>\`) menampilkan SHA-256 yang sama dengan Step 2 dan **bukan** `CN=Android Debug`.
  Run: `git status --short` → `key.properties` dan `.jks` tidak muncul.
- [ ] **Step 6: Verifikasi gagal-tanpa-kunci.** Rename sementara `key.properties`, jalankan build release → gagal dengan pesan dari Step 3. Kembalikan file-nya.
- [ ] **Step 7: Commit** `build.gradle.kts`, `.gitignore`, `pubspec.yaml`: `build(android): sign release with Bekara keystore; version 0.1.0+2`

### Task 2: Model rilis dan keputusan update

**Files:**
- Create: `lib/features/app_update/domain/app_release.dart`
- Test: `test/features/app_update/app_release_test.dart`

**Interfaces:**
- Produces:
  - `class AppRelease { final String version; final int build; final int minBuild; final String apk; final String notes; final DateTime? releasedAt; }`
  - `static AppRelease? AppRelease.tryParse(Object? json)`: `null` kalau bukan Map, `build`/`min_build` bukan int positif, `version`/`apk` kosong, atau `apk` mengandung `/` atau `..`. `notes` default `''`. `released_at` tidak valid → `null`.
  - `enum UpdateDecision { none, optional, required }`
  - `UpdateDecision decideUpdate({required int installedBuild, required AppRelease release})`

- [ ] **Step 1: Tulis test yang gagal**
  - `parses full manifest`: semua field terbaca dan `releasedAt` = `DateTime.parse('2026-11-30T10:00:00Z')`.
  - `rejects invalid`: `null`, `[]`, `{'build':'3',...}`, `build: 0`, `apk: '../x.apk'`, `version: ''` → semuanya `null`.
  - `newer build => optional`: installed 2, release build 3 min 2 → `optional`.
  - `below min_build => required`: installed 2, build 4 min 3 → `required`.
  - `same or older build => none`: installed 3, build 3 → `none`; installed 5, build 3 min 4 → `none` (versi terpasang lebih baru dari manifest tidak pernah dipaksa).
- [ ] **Step 2:** `flutter test test/features/app_update/app_release_test.dart` → FAIL (file belum ada).
- [ ] **Step 3: Implementasi.** Aturan: `installedBuild >= release.build` → `none`; `installedBuild < release.minBuild` → `required`; selain itu `optional`.
- [ ] **Step 4:** test → PASS.
- [ ] **Step 5: Commit** `feat(update): release manifest model and update decision`

### Task 3: Ambil manifest dan versi terpasang

**Files:**
- Modify: `pubspec.yaml` (`flutter pub add http package_info_plus`)
- Create: `lib/features/app_update/data/app_update_repository.dart`
- Create: `lib/features/app_update/application/app_update_providers.dart`
- Test: `test/features/app_update/app_update_repository_test.dart`

**Interfaces:**
- Consumes: `AppRelease`, `decideUpdate` (Task 2); `appEnvironmentProvider` (`lib/core/providers/core_providers.dart`).
- Produces:
  - `class AppUpdateRepository { AppUpdateRepository({required String supabaseUrl, http.Client? client, DateTime Function()? now}); Uri manifestUri(); Uri apkUri(AppRelease r); Future<AppRelease?> fetchLatest(); }`. `fetchLatest` memakai timeout 8 detik, mengembalikan `null` untuk error apa pun, dan mencatatnya lewat `AppLogger.error`.
  - `class UpdateStatus { final int installedBuild; final String installedVersion; final AppRelease? release; final UpdateDecision decision; final bool checkFailed; }`: `checkFailed` = repository ada tetapi `fetchLatest` mengembalikan `null`.
  - `final installedVersionProvider = FutureProvider<({String version, int build})>` (memakai `PackageInfo.fromPlatform()`).
  - `final appUpdateRepositoryProvider = Provider<AppUpdateRepository?>`: `null` bila `!hasSupabaseConfiguration`.
  - `final updateStatusProvider = FutureProvider<UpdateStatus>`: tanpa repository atau tanpa manifest → `decision: none`. Untuk "Cek pembaruan" cukup `ref.invalidate(updateStatusProvider)`.

- [ ] **Step 1: Tulis test yang gagal** (pakai `package:http/testing.dart` `MockClient`):
  - `manifestUri adds cache-buster`: dengan `supabaseUrl: 'https://x.supabase.co'` dan `now: () => DateTime.fromMillisecondsSinceEpoch(1000)` → `https://x.supabase.co/storage/v1/object/public/app-releases/latest.json?t=1000`.
  - `apkUri`: `apk: 'bekara-0.2.0.apk'` → `https://x.supabase.co/storage/v1/object/public/app-releases/bekara-0.2.0.apk`.
  - `fetchLatest parses 200`.
  - `returns null on network error / bad json / non-200`: tiga kasus (MockClient melempar `SocketException`, body `'not json'`, status 404).
  - `supabaseUrl with trailing slash` → tidak ada `//storage`.
  - `status checkFailed`: repository fake mengembalikan `null` → `updateStatusProvider` memberi `decision: none, checkFailed: true`; tanpa konfigurasi Supabase → `checkFailed: false`.
- [ ] **Step 2:** test → FAIL.
- [ ] **Step 3: Implementasi** repository dan providers sesuai Interfaces.
- [ ] **Step 4:** test → PASS. Lalu `flutter analyze` → tanpa issue.
- [ ] **Step 5: Commit** `feat(update): fetch release manifest from Supabase Storage`

### Task 4: UpdateGate, unduh dan instal

**Files:**
- Modify: `pubspec.yaml` (`flutter pub add ota_update`)
- Modify: `android/app/src/main/AndroidManifest.xml` (`<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />`, plus setup provider bila README `ota_update` versi terpasang memintanya)
- Create: `lib/features/app_update/data/apk_installer.dart`
- Create: `lib/features/app_update/presentation/update_gate.dart`
- Create: `lib/features/app_update/presentation/update_installer_controller.dart`
- Modify: `lib/app/bekara_app.dart` (`builder: (context, child) => LockGate(child: UpdateGate(child: child!))`)
- Test: `test/features/app_update/update_gate_test.dart`

**Interfaces:**
- Consumes: `updateStatusProvider`, `appUpdateRepositoryProvider`, `UpdateDecision` (Task 2–3).
- Produces:
  - `sealed class InstallProgress` dengan `Downloading(int percent)`, `Installing()`, `InstallFailed(String message)`.
  - `abstract interface class ApkInstaller { Stream<InstallProgress> install(Uri apkUrl, String fileName); }`. `OtaApkInstaller` memetakan `OtaStatus` ke `InstallProgress`; semua status error menjadi `InstallFailed` dengan pesan Indonesia.
  - `final apkInstallerProvider = Provider<ApkInstaller>((_) => OtaApkInstaller())`
  - `final updateInstallerControllerProvider = NotifierProvider<UpdateInstallerController, InstallProgress?>` dengan `Future<void> start(AppRelease r)`.
  - `class UpdateGate extends ConsumerStatefulWidget { const UpdateGate({required this.child}); }`

- [ ] **Step 1: Tulis widget test yang gagal** (override `updateStatusProvider` dengan nilai tetap dan `apkInstallerProvider` dengan fake berbasis `StreamController`):
  - `none shows only child`.
  - `optional shows overlay with version and notes; Nanti hides it`: teks `0.2.0` dan notes tampil; tap "Nanti" → overlay hilang, child tetap ada.
  - `required blocks app`: layar penuh dengan tombol "Perbarui", dan child tidak ada di tree (`find.byKey(childKey)` → nothing). Tidak ada tombol "Nanti".
  - `Perbarui shows download progress`: fake memancarkan `Downloading(40)` → teks `40%` tampil.
  - `shows retry after installer error`: fake memancarkan `InstallFailed('Gagal mengunduh')` → pesan tampil dan tombol "Coba lagi" memanggil `install` lagi (hitung panggilan = 2). Berlaku untuk mode optional dan required.
  - `update overlay is not built while locked`: susun `LockGate(child: UpdateGate(...))` dengan lock aktif (ikuti pola `test/security/lock_gate_test.dart`) → teks overlay tidak ada.
- [ ] **Step 2:** test → FAIL.
- [ ] **Step 3: Implementasi.** `UpdateGate` menampilkan `Stack(child, overlay)`. Overlay berupa barrier gelap + kartu `Material` berisi versi, notes, dan tombol "Perbarui" / "Nanti". Status "Nanti" disimpan di state widget (hilang saat app dibuka ulang). Mode required menampilkan `Scaffold` penuh dengan logo `BekaraLogo`, teks wajib update, dan tombol, tanpa membangun `child`. Saat proses berjalan, tombol berubah menjadi progres (`LinearProgressIndicator` + persen).
- [ ] **Step 4:** test → PASS.
- [ ] **Step 5: Build Android.** Run: `flutter build apk --debug --dart-define-from-file=../Bekara/config/dev.json` → sukses.
  **Fallback** kalau `ota_update` gagal build dengan `builtInKotlin=false`: ganti `OtaApkInstaller` dengan unduhan via `http` ke `getTemporaryDirectory()` (sudah ada `path_provider`) plus `open_filex` untuk membuka APK, dan tambah `FileProvider` di manifest. Interface `ApkInstaller` tetap sama, jadi test tidak berubah. Catat pilihan ini di laporan task.
- [ ] **Step 6:** `flutter analyze` dan `flutter test` (seluruh suite) → hijau.
- [ ] **Step 7: Commit** `feat(update): update gate with optional/required prompt and APK install`

### Task 5: Halaman "Tentang & pembaruan"

**Files:**
- Create: `lib/features/app_update/presentation/about_update_page.dart`
- Modify: `lib/features/more/presentation/more_tab.dart` (callback baru `onAbout`, entri `Icons.system_update_outlined`, `'Tentang & pembaruan'`, di antara "Keamanan" dan "Keluar")
- Modify: `lib/features/finance/presentation/finance_home_page.dart` (`_openAbout` meniru `_openSecurity` di sekitar baris 294)
- Modify: `test/features/more_tab_test.dart` (urutan dan callback baru)
- Test: `test/features/app_update/about_update_page_test.dart`

**Interfaces:**
- Consumes: `installedVersionProvider`, `updateStatusProvider`, `updateInstallerControllerProvider`.
- Produces: `class AboutUpdatePage extends ConsumerWidget`.

- [ ] **Step 1: Tulis test yang gagal**
  - `more_tab_test`: urutan menjadi `[..., 'Keamanan', 'Tentang & pembaruan', 'Keluar']` dan tap memanggil `about`.
  - `about page shows installed version`: override `installedVersionProvider` → teks `Versi 0.1.0 (build 2)`.
  - `Cek pembaruan with none shows up-to-date`: → teks `Bekara sudah versi terbaru`.
  - `Cek pembaruan with optional shows Perbarui`: tap memanggil `start` pada controller (pakai fake installer).
  - `failed check shows message`: `UpdateStatus(checkFailed: true)` → `Tidak bisa memeriksa pembaruan. Periksa koneksi.`
- [ ] **Step 2:** test → FAIL.
- [ ] **Step 3: Implementasi** sesuai test.
- [ ] **Step 4:** `flutter analyze` dan `flutter test` → hijau.
- [ ] **Step 5: Commit** `feat(update): about & update page in More tab`

### Task 6: Script rilis dan dokumentasi

**Files:**
- Create: `tool/release.mjs`
- Create: `docs/release.md`
- Modify: `docs/collaboration-and-testing-workflow.md` (aturan migration kompatibel ke belakang)
- Modify: `README.md` (tautan ke `docs/release.md`)

**Interfaces:**
- Produces: `node tool/release.mjs [--notes "<teks>"] [--min-build <n>] [--config config/dev.json] [--dry-run]`

- [ ] **Step 1: Implementasi `tool/release.mjs`** (tanpa dependency npm):
  1. Baca `version: X+N` dari `pubspec.yaml`. Gagal kalau format tidak cocok.
  2. Pastikan `android/key.properties` ada dan working tree git bersih (`git status --porcelain` kosong). Kalau tidak, gagal dengan pesan jelas.
  3. Ambil `latest.json` yang sedang live (fetch URL publik). Kalau `build` live ≥ N → gagal ("naikkan versi di pubspec.yaml"). Kalau `--min-build` tidak diberikan, pertahankan `min_build` live (default 1 untuk rilis pertama). Kalau `--min-build` > N → gagal.
  4. Jalankan `flutter build apk --release --dart-define-from-file=<config>`.
  5. Salin APK ke folder sementara dengan nama `bekara-X.apk`. Tulis `latest.json` (field sesuai Global Constraints, `released_at` = sekarang dalam ISO).
  6. Unggah APK dulu, baru `latest.json`, dengan `npx supabase --experimental storage cp <file> ss:///app-releases/<name> --linked`. Untuk JSON tambahkan `--cache-control "max-age=60"` dan `--content-type application/json`. Cek dulu flag sebenarnya dengan `npx supabase storage cp --help`. Kalau cp menolak menimpa objek yang sudah ada, `storage rm` objek itu dulu.
  7. Fetch ulang URL publik dan pastikan `build` = N. Cetak ringkasan.
  - `--dry-run` menjalankan langkah 1–3 dan 5 (tanpa build dan unggah), lalu mencetak isi `latest.json`.
  - SUPABASE_URL dibaca dari file `--config`.
- [ ] **Step 2: Verifikasi.** Run: `node tool/release.mjs --dry-run --notes "uji"` (dari worktree, dengan `--config ../Bekara/config/dev.json`) → mencetak JSON dengan `"build": 2`. Langkah 3 menganggap manifest 404 sebagai rilis pertama.
- [ ] **Step 3: `docs/release.md`** berisi: lokasi keystore dan backup; cara rilis; kapan memakai `--min-build`; aturan "rilis APK ber-`--min-build` dulu, baru migration yang tidak kompatibel"; cara membuat bucket satu kali. Aturan yang sama diringkas di `collaboration-and-testing-workflow.md`.
- [ ] **Step 4: Commit** `feat(release): one-command APK release to Supabase Storage`

### Task 7: Rilis nyata dan uji di HP (butuh persetujuan product owner di setiap langkah production)

- [ ] **Step 1: Buat bucket** `app-releases` (publik). Tanyakan dulu ke product owner; buat lewat dashboard (Storage → New bucket → Public) atau CLI kalau tersedia.
- [ ] **Step 2: Sebelum uninstall**, minta product owner memastikan semua transaksi tersinkron (tidak ada antrian offline). Lalu merge branch ke `main` (setelah review akhir) dan jalankan `node tool/release.mjs --notes "Versi pertama dengan update otomatis"` dari `D:\Project\Bekara`.
- [ ] **Step 3: HP:** uninstall Bekara lama, unduh `bekara-0.1.0.apk` dari URL publik di HP (atau `adb push` ke `/sdcard/Download`), instal, login, lalu cek data muncul.
- [ ] **Step 4: Uji alur update.** Naikkan ke `0.1.1+3` (commit), rilis dengan `--notes "Uji update"`. Buka app di HP → overlay muncul → Perbarui → izin instal → terpasang tanpa uninstall → data tetap ada → halaman Tentang menunjukkan `0.1.1 (build 3)`.
- [ ] **Step 5:** Perbarui `docs/implementation-status.md` dan commit.
