# Paket Akun Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pengguna bisa mengubah nama, mengganti kata sandi, memulihkan kata sandi lewat kode 8 digit di email, dan mengonfirmasi email saat daftar lewat kode yang sama. Kedua anggota keluarga bisa mengubah awal periode keluarga dari halaman Profil. Template email dan konfigurasi Auth production disiapkan di repo, tetapi tidak diterapkan.

**Architecture:** Server: satu RPC profil (`update_my_profile`), satu RPC periode keluarga (`set_household_period_start_day`) yang memakai helper bersama `rebuild_future_periods` (juga dipakai `set_my_period_start_day`), dan `ensure_financial_period` yang mencari periode yang sudah ada dulu sehingga periode tidak pernah tumpang tindih. App: `AuthService` ditambah verifikasi OTP, kirim ulang, ganti kata sandi, dan re-auth. Galat auth dipetakan di satu fungsi murni. Layar baru di `lib/features/auth/presentation/` (kode, lupa kata sandi, kata sandi baru) dan `lib/features/profile/presentation/` (halaman Profil + tiga lembar). Session pemulihan dijaga oleh `passwordRecoveryProvider` (flag yang juga disimpan di preferences); `AuthGate` menampilkan layar kata sandi baru selama flag aktif, dan bootstrap menghapus session pemulihan yang tertinggal.

**Tech Stack:** Flutter, Riverpod 2, `supabase_flutter` 2.16 (gotrue 2.26), Supabase Postgres + pgTAP, Node (`tool/apply_auth_config.mjs`, `node:test`).

**Spec:** `docs/superpowers/specs/2026-12-01-account-package-design.md`

## Global Constraints

- Worktree: `D:\Project\Bekara-account`, branch `feat/account`. Flutter: `C:\Development\flutter\bin\flutter.bat`. Supabase CLI: `npx supabase`. Python tidak tersedia.
- **Tidak menyentuh production.** Tidak ada `db push`, `config push`, panggilan Management API, atau rilis APK. `tool/apply_auth_config.mjs` default-nya hanya mencetak body (`--dry-run`); `--apply` hanya dijalankan product owner.
- Tidak ada secret di repo (app password Gmail, token).
- Migration baru: `supabase/migrations/202612010001_account_profile.sql` dan `202612010002_household_period_start_day.sql`. Keduanya kompatibel mundur: APK 0.1.0 tetap jalan.
- Stack lokal tetap **tanpa** konfirmasi email (`enable_confirmations = false`), `otp_length` lokal tidak diubah. Layar kode diuji dengan `AuthService` palsu.
- Teks UI bahasa Indonesia. Kata sandi minimal 8 karakter (sama dengan form daftar). Nama 2–80 karakter.
- Hanya galat jaringan yang memakai pesan "Tidak ada koneksi".
- Panjang kode OTP: 8 digit, satu field angka (keputusan builder: satu field lebih mudah ditempel dari email daripada 8 kotak).
- Kirim ulang kode: nonaktif 60 detik dengan hitung mundur. Untuk pemulihan, kirim ulang = `resetPasswordForEmail` lagi.
- Kartu profil ditaruh paling atas tab **Lainnya** (susunan tab Pengaturan adalah paket berikutnya).
- `site_url` pengganti: URL project Supabase sendiri (`https://<ref>.supabase.co`), dihitung script dari project ref.
- Commit per task, akhiri pesan commit dengan baris `Co-Authored-By`. Tidak push.

## Review Focus

1. **Session pemulihan tidak boleh masuk ke aplikasi sebelum kata sandi baru tersimpan**, termasuk setelah aplikasi ditutup paksa. → Flag `passwordRecoveryProvider` dinyalakan *sebelum* `verifyOtp(recovery)`; `AuthGate` menampilkan `NewPasswordPage` selama flag aktif; keluar dari layar itu memanggil `signOut`; bootstrap memanggil `clearStaleRecoverySession`. Test: Task 5 `stale recovery flag signs out on start`, Task 7 `recovery session shows new password page, not the app` dan `leaving new password page signs out`.
2. **Periode tanpa tumpang tindih atau celah setelah awal periode diubah**, juga setelah `list_periods()`/`generate_periods()` dan trigger transaksi berjalan lagi. → `ensure_financial_period` mencari periode yang memuat tanggal dulu dan memotong periode baru agar tidak menimpa tetangganya. Test: Task 2 `no overlaps or gaps after regenerate + list_periods`.
3. **Budget tidak hilang** saat periode masa depan dihapus. → Budget dipindah ke periode baru yang memuat tanggal mulai periode lama sebelum periode lama dihapus; tabrakan target digabung (jumlah dijumlahkan). Test: Task 2 `future budget moves to covering period`.
4. **Pesan galat jelas**: kata sandi salah ≠ tidak ada koneksi; kode salah/kedaluwarsa punya pesan sendiri. → Task 4 tabel test `authErrorMessage`.
5. **Hak akses RPC**: `update_my_profile` hanya baris sendiri dan tidak bisa dipanggil `anon`; `set_household_period_start_day` hanya anggota `ACTIVE` (pemilik maupun pasangan). → Task 1 dan Task 2 pgTAP.

---

### Task 1: RPC `update_my_profile` dan konteks profil

**Files:**
- Create: `supabase/migrations/202612010001_account_profile.sql`
- Test: `supabase/tests/account_profile.sql`

**Interfaces:**
- Produces:
  - `public.update_my_profile(display_name text) returns jsonb` → `{displayName, version}`. Trim; panjang < 2 atau > 80 → `VALIDATION_ERROR: display name`. `auth.uid()` null → `FORBIDDEN`. `security definer`, grant hanya `authenticated`.
  - `get_my_context()` ditambah `household.periodStartDayChange`: `{byName, at}` dari audit log terbaru `entity_type='HOUSEHOLD'`, `action='SET_PERIOD_START_DAY'`, atau `null`. Field lama tidak berubah.

- [ ] **Step 1: Tulis pgTAP yang gagal** (`account_profile.sql`, pola `wallet_visibility.sql`):
  - `rejects name shorter than 2` (`' a '`) dan `rejects name longer than 80` → `throws_ok ... 'VALIDATION_ERROR: display name'`.
  - `updates own profile and trims` → `profiles.display_name = 'Asqa Baru'`, `version` naik.
  - `does not touch other profiles` → profil pengguna lain tetap.
  - `get_my_context returns new displayName`.
  - `anon cannot execute` → `has_function_privilege('anon', 'public.update_my_profile(text)', 'execute')` false; `authenticated` true.
  - `periodStartDayChange is null before any change`.
- [ ] **Step 2:** `npx supabase db reset && npx supabase test db` → FAIL (fungsi belum ada).
- [ ] **Step 3: Implementasi** migration.
- [ ] **Step 4:** test → PASS.
- [ ] **Step 5: Commit** `feat(db): update_my_profile RPC`

### Task 2: Awal periode keluarga bisa diubah anggota

**Files:**
- Create: `supabase/migrations/202612010002_household_period_start_day.sql`
- Test: `supabase/tests/household_period_start_day.sql`

**Interfaces:**
- Produces:
  - `ensure_financial_period(...)` (signature sama): kalau sudah ada periode bertipe sama yang memuat `target_date`, kembalikan itu. Kalau belum, hitung `period_bounds` lalu potong agar tidak melewati periode tetangga (mulai ≥ akhir periode sebelumnya + 1, berakhir ≤ mulai periode berikutnya − 1).
  - `rebuild_future_periods(target_household uuid, target_member uuid, target_type period_type, new_day integer) returns integer` (internal, tidak di-grant): periode berjalan (memuat `current_date`) tetap. Periode dengan `start_date > current_date` dihapus. Periode baru: transisi `[akhir_berjalan + 1, period_bounds(akhir_berjalan + 1, new_day).end_date]`, lalu periode normal sampai menutupi `greatest(akhir periode lama terjauh, current_date + 3 bulan)`. Budget pada periode lama dipindah ke periode baru yang memuat `start_date` lama (tabrakan target aktif → jumlahkan ke budget yang ada, budget pindahan dinonaktifkan). Tiap periode yang dihapus dicatat `sync_changes` `TOMBSTONE`.
  - `set_household_period_start_day(requested_day integer) returns jsonb` → `{startDay, version, changedAt, changedByName}`. Anggota `ACTIVE` mana pun. 1–31, selain itu `VALIDATION_ERROR: start day`. Bukan anggota → `FORBIDDEN`. Pastikan periode berjalan ada (dengan tanggal lama) sebelum mengubah `households.reporting_start_day`, lalu rebuild, lalu `audit_logs(entity_type 'HOUSEHOLD', action 'SET_PERIOD_START_DAY', before {startDay}, after {startDay})`. Tanggal sama → tanpa perubahan dan tanpa audit.
  - `set_my_period_start_day` diperbaiki dengan aturan yang sama untuk periode `PERSONAL` (return shape lama tetap).

- [ ] **Step 1: Tulis pgTAP yang gagal** (fixture: household tanggal 25, pemilik + pasangan `MEMBER`, satu non-anggota; `generate_periods()` dulu; budget keluarga di periode masa depan pertama):
  - `partner (not owner) can change household start day` → `lives_ok`, `households.reporting_start_day = 10`.
  - `non-member is rejected` → `throws_ok ... 'FORBIDDEN'`; `invalid day is rejected` (0, 32).
  - `current period keeps its dates` → `start_date`/`end_date` periode berjalan sama dengan sebelum perubahan.
  - `future periods regenerated without gaps or overlaps` → untuk semua periode HOUSEHOLD, `lead(start_date) = end_date + 1`; dan setelah `list_periods()` dipanggil lagi tetap begitu (tidak ada periode baru yang tumpang tindih).
  - `transition period starts the day after current period` dan `periods after transition start on day 10`.
  - `future budget moves to covering period` → jumlah budget aktif dan total `amount` sama; `period_id`-nya periode baru yang memuat tanggal mulai lama.
  - `audit log records change` → 1 baris `SET_PERIOD_START_DAY` dengan `before_value->>'startDay' = '25'`, `after_value->>'startDay' = '10'`, `actor_id` = pasangan.
  - `get_my_context shows who changed it` → `periodStartDayChange.byName = 'Pasangan'`.
  - `personal start day fix` → `set_my_period_start_day(5)`: periode pribadi berjalan tetap, masa depan mulai tanggal 5, tanpa celah/tumpang tindih.
  - `anon cannot execute set_household_period_start_day`.
- [ ] **Step 2:** `npx supabase db reset && npx supabase test db` → FAIL.
- [ ] **Step 3: Implementasi** migration.
- [ ] **Step 4:** test → PASS (semua file pgTAP, termasuk yang lama).
- [ ] **Step 5: Commit** `feat(db): household period start day editable by members`

### Task 3: Template email dan script konfigurasi Auth

**Files:**
- Create: `supabase/templates/confirmation.html`, `supabase/templates/recovery.html`
- Modify: `supabase/config.toml` (`[auth.email.template.confirmation]` dan `[auth.email.template.recovery]` dengan `subject` + `content_path`; setelan lain tidak diubah)
- Create: `tool/apply_auth_config.mjs`, `tool/apply_auth_config.test.mjs`
- Modify: `docs/release.md` (bagian "Konfigurasi Auth production (paket akun)")

**Interfaces:**
- Produces:
  - Template: Indonesia, tanpa link/`{{ .ConfirmationURL }}`, kode `{{ .Token }}` menonjol. Subjek: "Kode konfirmasi Bekara" / "Kode reset kata sandi Bekara".
  - `export function buildAuthPatch({ projectRef, templatesDir })` → objek dengan **hanya** `site_url`, `mailer_otp_exp: 3600`, `mailer_subjects_confirmation`, `mailer_templates_confirmation_content`, `mailer_subjects_recovery`, `mailer_templates_recovery_content`.
  - CLI: `node tool/apply_auth_config.mjs [--project-ref <ref>] [--apply]`. Default dry-run: cetak body JSON + perintah `config diff` yang harus dijalankan sebelum/sesudah. `--apply`: `PATCH https://api.supabase.com/v1/projects/<ref>/config/auth` dengan token dari `SUPABASE_ACCESS_TOKEN` (atau file token CLI); tanpa token → gagal dengan pesan jelas.

- [ ] **Step 1: Tulis test yang gagal** (`node --test tool/apply_auth_config.test.mjs`):
  - `patch contains only targeted fields` → kunci tepat enam di atas.
  - `templates use token and no links` → konten memuat `{{ .Token }}` dan tidak memuat `ConfirmationURL`/`href`.
  - `site_url derives from project ref` → `https://abc.supabase.co`.
  - `dry run is default` → `parseArgs([])` → `{ apply: false }`.
- [ ] **Step 2:** test → FAIL.
- [ ] **Step 3: Implementasi** template, script, `config.toml`, `docs/release.md`.
- [ ] **Step 4:** test → PASS; `node tool/apply_auth_config.mjs --project-ref abc` mencetak body tanpa jaringan.
- [ ] **Step 5: Commit** `feat(auth): OTP email templates and targeted auth config script`

### Task 4: Pemetaan galat auth

**Files:**
- Create: `lib/features/auth/domain/auth_errors.dart`
- Test: `test/features/auth/auth_errors_test.dart`

**Interfaces:**
- Produces:
  - `String authErrorMessage(Object error)`; `bool isNetworkError(Object error)`; `bool isEmailNotConfirmed(Object error)`.
  - Tabel desain, ditambah: `user_already_exists`/`email_exists` → "Email sudah terdaftar", `same_password` → "Kata sandi baru harus berbeda", `over_request_rate_limit` → "Terlalu banyak percobaan, coba lagi beberapa menit lagi". `AuthRetryableFetchException` tanpa status, `SocketException`, `ClientException`, `TimeoutException` → "Tidak ada koneksi". `AuthRetryableFetchException` 5xx → "Server sedang bermasalah, coba lagi nanti". Lainnya → "Terjadi kesalahan, coba lagi".

- [ ] **Step 1: Tulis test yang gagal:** satu `test` per baris tabel (`invalid_credentials`, `otp_expired`, `over_email_send_rate_limit`, `email_address_not_authorized`, `weak_password`, network) dan `unknown auth error does not mention koneksi`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** PASS.
- [ ] **Step 5: Commit** `feat(auth): clear auth error messages`

### Task 5: AuthService, flag pemulihan, dan pembersihan saat start

**Files:**
- Modify: `lib/features/auth/data/auth_service.dart`
- Create: `lib/features/auth/application/password_recovery.dart`
- Modify: `lib/app/bootstrap.dart`
- Test: `test/features/auth/password_recovery_test.dart`

**Interfaces:**
- Produces (AuthService):
  - `String? get currentEmail`
  - `Future<void> verifySignupCode(String email, String code)` → `verifyOTP(type: OtpType.signup)`
  - `Future<void> verifyRecoveryCode(String email, String code)` → `verifyOTP(type: OtpType.recovery)`
  - `Future<void> resendSignupCode(String email)` → `resend(type: OtpType.signup)`
  - `Future<void> updatePassword(String password)` → `updateUser(UserAttributes(password:))`
  - `Future<void> reauthenticate(String email, String password)` → `signInWithPassword`
  - `resetPassword` tetap (dipakai juga untuk kirim ulang kode pemulihan).
- Produces (recovery):
  - `final passwordRecoveryProvider = NotifierProvider<PasswordRecoveryNotifier, bool>`; `Future<void> begin()`, `Future<void> end()`; disimpan di `themePreferencesProvider` dengan kunci `auth.recovery_pending` (`'1'`/`'0'`).
  - `Future<bool> clearStaleRecoverySession(ThemePreferences prefs, Future<void> Function() signOut)` → kalau flag `'1'`: `signOut` (galat diabaikan), flag `'0'`, return true.

- [ ] **Step 1: Tulis test yang gagal:** `begin persists flag and end clears it`; `stale recovery flag signs out on start`; `no flag => no sign out`; `sign out failure still clears flag`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi; panggil `clearStaleRecoverySession` di `bootstrapApplication` setelah `Supabase.initialize`. **Step 4:** PASS.
- [ ] **Step 5: Commit** `feat(auth): OTP service calls and recovery session guard`

### Task 6: Layar "Masukkan kode"

**Files:**
- Create: `lib/features/auth/presentation/otp_code_page.dart`
- Test: `test/features/auth/otp_code_page_test.dart`

**Interfaces:**
- Produces: `enum OtpPurpose { signup, recovery }`; `class OtpCodePage extends ConsumerStatefulWidget { const OtpCodePage({required String email, required OtpPurpose purpose, Duration resendCooldown = const Duration(seconds: 60)}) }`.
  - Satu `TextField` (key `otp-code`), `FilteringTextInputFormatter.digitsOnly` + `LengthLimitingTextInputFormatter(8)`; **Konfirmasi** aktif hanya saat 8 digit.
  - **Kirim ulang kode** nonaktif dengan label "Kirim ulang kode (59)" … sampai 0; setelah ditekan, hitung mundur mulai lagi.
  - Signup: `verifySignupCode`. Recovery: `passwordRecovery.begin()` lalu `verifyRecoveryCode`; galat → `end()` dan pesan dari `authErrorMessage`.

- [ ] **Step 1: Tulis test yang gagal:** `accepts only 8 digits` (masukkan `12ab345678901` → field `12345678`); `confirm disabled until 8 digits`; `resend locked for 60s with countdown` (pump 59 s → masih nonaktif, pump 1 s → aktif, tap → `resendSignupCode` dipanggil sekali dan terkunci lagi); `recovery resend calls resetPassword`; `wrong code shows otp_expired message and clears recovery flag`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** PASS.
- [ ] **Step 5: Commit** `feat(auth): OTP code screen`

### Task 7: Alur daftar, masuk belum terkonfirmasi, lupa kata sandi

**Files:**
- Modify: `lib/features/auth/presentation/auth_page.dart`, `auth_controller.dart`, `auth_gate.dart`
- Create: `lib/features/auth/presentation/forgot_password_page.dart`, `new_password_page.dart`
- Create: `lib/features/auth/domain/password_rules.dart` (`String? validateNewPassword(String password, String repeat, {String? current})`)
- Test: `test/features/auth/auth_flow_test.dart`, `test/features/auth/password_rules_test.dart`

**Interfaces:**
- Produces:
  - `AuthController.signIn` → `Future<SignInOutcome>` (`success`, `needsConfirmation`, `failed`); `email_not_confirmed` tidak menjadi galat.
  - `AuthGate`: `userId == null` → `AuthPage`; `passwordRecoveryProvider == true` → `NewPasswordPage`; selain itu `HouseholdGate`.
  - `ForgotPasswordPage({String initialEmail})`: field email terisi, **Kirim kode** → `resetPassword` → push `OtpCodePage(recovery)`.
  - `NewPasswordPage`: baru + ulangi (`validateNewPassword`), **Simpan** → `updatePassword` → `passwordRecovery.end()`. **Batal**/back → `signOut` lalu `end()`.
  - `validateNewPassword`: < 8 → "Kata sandi minimal 8 karakter"; beda → "Ulangi kata sandi baru belum sama"; sama dengan `current` → "Kata sandi baru harus berbeda".

- [ ] **Step 1: Tulis test yang gagal** (fake `AuthService` dengan stream event, override `themePreferencesProvider` in-memory, `HouseholdGate` diganti lewat `householdContextProvider` override):
  - `password_rules_test`: tiga pesan di atas dan `null` untuk input valid.
  - `signup without session opens code screen` → tampil "Masukkan kode" dan email.
  - `signup code verified goes to onboarding` → fake membuat session → `AuthGate` menampilkan halaman onboarding.
  - `unconfirmed sign in opens code screen and resends code`.
  - `forgot password: email -> code -> new password -> app` → email terisi dari form masuk; setelah kode, tampil `NewPasswordPage` (bukan app); setelah simpan, `updatePassword('rahasia-baru')` dipanggil dan app tampil.
  - `recovery session shows new password page, not the app`.
  - `leaving new password page signs out` → `signOut` dipanggil, kembali ke `AuthPage`, flag bersih.
  - `wrong password shows Email atau kata sandi salah` (bukan pesan koneksi).
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** PASS (termasuk `account_switch_test`).
- [ ] **Step 5: Commit** `feat(auth): signup and password recovery with email codes`

### Task 8: Data profil di app

**Files:**
- Modify: `lib/features/household/domain/household_context.dart`, `lib/features/household/data/household_service.dart`
- Create: `lib/features/profile/domain/profile_rules.dart`
- Test: `test/household_context_test.dart` (tambah), `test/features/profile/profile_rules_test.dart`

**Interfaces:**
- Produces:
  - `HouseholdContext` + `int? reportingStartDay`, `String? periodStartDayChangedBy`, `DateTime? periodStartDayChangedAt`, `String get roleLabel` (`Pemilik`/`Anggota`).
  - `HouseholdService.updateMyProfile(String name)`, `HouseholdService.setHouseholdPeriodStartDay(int day)`.
  - `String? validateDisplayName(String)` ("Nama minimal 2 karakter" / "Nama maksimal 80 karakter"); `String initialsOf(String name)` (dua kata pertama, huruf besar, `?` bila kosong — sama dengan mockup).

- [ ] **Step 1: Tulis test yang gagal:** `parses reportingStartDay and change info`; `missing change info is null`; `validateDisplayName bounds (1, 2, 80, 81 chars, trims)`; `initialsOf('randy saputra wijaya') == 'RS'`, `initialsOf('  ') == '?'`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** PASS.
- [ ] **Step 5: Commit** `feat(profile): household context and profile rules`

### Task 9: Halaman Profil dan lembar-lembarnya

**Files:**
- Create: `lib/features/profile/presentation/profile_page.dart`, `profile_sheets.dart`
- Test: `test/features/profile/profile_page_test.dart`

**Interfaces:**
- Consumes: `householdContextProvider`, `householdServiceProvider`, `authServiceProvider`.
- Produces:
  - `ProfilePage` (sesuai mockup `#/profile`): inisial besar, nama, email; bagian **Akun**: Nama (lembar "Ubah nama"), Email (hanya tampil, "dipakai untuk masuk"), Ganti kata sandi; bagian **Keluarga**: nama keluarga · "Peran: Pemilik/Anggota", "Awal periode keluarga" "Tanggal N · terakhir diubah oleh X, d MMM yyyy" (atau "· diatur saat keluarga dibuat") yang bisa diubah semua anggota.
  - `showEditNameSheet`, `showChangePasswordSheet`, `showHouseholdPeriodSheet` (pilihan "Tanggal 1–31", teks "Berlaku mulai periode berikutnya. Periode yang sedang berjalan tetap sampai tanggal akhirnya.").
  - Ganti kata sandi: `validateNewPassword` dulu, lalu `reauthenticate(email, lama)`; `invalid_credentials` → "Kata sandi saat ini salah" tanpa `updatePassword`; lalu `updatePassword(baru)`; SnackBar "Kata sandi diganti."
  - Setelah simpan nama/tanggal → `ref.invalidate(householdContextProvider)`.

- [ ] **Step 1: Tulis test yang gagal:** `shows initials, name, email, household and role`; `edit name validates and saves then reloads context`; `wrong current password does not call updatePassword`; `change password success keeps user signed in` (tidak ada `signOut`); `member can change household period start day` (role `MEMBER`, pilih 10 → `setHouseholdPeriodStartDay(10)`); `shows last changed by`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** PASS.
- [ ] **Step 5: Commit** `feat(profile): profile page with name, password and household period`

### Task 10: Kartu profil di tab Lainnya

**Files:**
- Modify: `lib/features/more/presentation/more_tab.dart`, `lib/features/finance/presentation/finance_home_page.dart`
- Test: `test/features/more_tab_test.dart`

**Interfaces:**
- Produces: `MoreTab` + `required ProfileSummary profile`, `required VoidCallback onProfile`; `class ProfileSummary { name, email, householdLabel }`. Kartu (inisial, nama, email, "Keluarga · Peran") di atas semua entri; tap → `ProfilePage`.

- [ ] **Step 1: Tulis test yang gagal:** `profile card is the first entry and opens profile` (posisi y < 'Cash Flow'; callback dipanggil); `finance home opens profile page from Lainnya`.
- [ ] **Step 2:** FAIL. **Step 3:** implementasi. **Step 4:** PASS.
- [ ] **Step 5: Commit** `feat(profile): profile card on Lainnya tab`

### Task 11: Verifikasi penuh dan review diff

- [ ] `flutter.bat analyze` → bersih.
- [ ] `flutter.bat test` → semua lulus.
- [ ] `node --test tool/apply_auth_config.test.mjs` → lulus.
- [ ] `npx supabase db reset && npx supabase test db` → semua file lulus.
- [ ] `git diff main...feat/account` dibandingkan dengan spec; perbaiki celah, commit `fix(...)` bila ada.

## Langkah production (bukan bagian eksekusi ini; product owner)

1. `npx supabase config diff` → simpan hasil.
2. Deploy migration `202612010001`/`0002` (`npx supabase db push` setelah backup).
3. `node tool/apply_auth_config.mjs` (tinjau body) → `node tool/apply_auth_config.mjs --apply` → `config diff` lagi.
4. Dashboard → Authentication → SMTP: `smtp.gmail.com`, port 465, user/sender = alamat Gmail, password = app password, sender name `Bekara`.
5. Rilis APK lewat `tool/release.mjs`, lalu uji manual (daftar akun Asqa, lupa kata sandi, ganti kata sandi).
