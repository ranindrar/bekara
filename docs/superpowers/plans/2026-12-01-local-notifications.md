# Notifikasi Lokal Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** HP mengingatkan tanpa membuka aplikasi: tagihan kredit H-1 jam 08:00, tagihan rutin di hari jatuh tempo jam 08:00, dan pengingat catat harian (default 20:00). Semua dijadwalkan lokal oleh HP dari data lokal, jalan offline, tanpa server push.

**Architecture:** Tanpa migration, tanpa perubahan server.
- `lib/features/notifications/domain/notification_schedule.dart`: fungsi murni `buildSchedule(...)` → `List<PlannedNotification>` (id stabil, waktu `TZDateTime` Asia/Jakarta, teks, payload tujuan ketuk). Horizon 30 hari; waktu yang sudah lewat dilewati.
- `lib/features/notifications/data/notification_scheduler.dart`: interface `NotificationScheduler` (bisa dipalsukan) + `NoopNotificationScheduler` (default; test, non-Android) + `PluginNotificationScheduler` (`flutter_local_notifications`, `AndroidScheduleMode.inexactAllowWhileIdle`). Pengingat harian dijadwalkan **satu notifikasi per hari** dalam 30 hari, bukan `DateTimeComponents.time` seperti di desain: plugin Android selalu menghitung ulang notifikasi berulang ke kejadian berikutnya dari sekarang, jadi "hari ini dilewati kalau sudah ada transaksi tercatat" (subjudul mockup) tidak bisa dibuat dengan notifikasi berulang. Akibatnya pengingat harian berhenti bila app tidak dibuka/sinkron selama 30 hari.
- `lib/features/notifications/data/notification_settings.dart`: tiga sakelar (default ON) + jam pengingat (default 20:00), disimpan lewat `ThemePreferences` (SharedPreferences).
- `lib/features/notifications/data/recurring_occurrence_cache.dart`: cache sederhana occurrence Cash Flow per user (JSON di `ThemePreferences`), ditulis setiap `cashFlowDataProvider` atau penyegaran setelah sinkron mengambil `list_recurring_obligations`.
- `lib/features/notifications/application/notification_providers.dart`: pengumpul data (Drift `local_credit_bills` + `local_credit_accounts`, cache occurrence, transaksi hari ini) dan penjadwal ulang (`notificationSchedulingProvider`) yang berjalan saat app dibuka, setiap `lastSuccessAt` sinkron berubah (mendengarkan `syncStatusProvider`, tanpa mengubah engine), saat preferensi/cache berubah, dan saat cache tagihan kredit berubah. Semua jadwal tertunda dibatalkan lalu dibuat ulang. Keluar akun → `cancelAll()` (didengar dari `currentUserIdProvider` di root app, jadi semua jalur keluar tertangani).
- UI: `lib/features/notifications/presentation/notification_settings_page.dart` (sakelar, pemilih jam, "Kirim contoh notifikasi", kartu izin ditolak + tombol ke pengaturan sistem), entri "Notifikasi" di Pengaturan, perutean ketukan (Kredit / Cash Flow bagian Tagihan rutin / form Catat).

**Tech Stack:** Flutter, Riverpod 2, Drift, `flutter_local_notifications` ^22.3.3 (v23 butuh compileSdk 37 + AGP 9.1; proyek masih compileSdk 36 + AGP 9.0.1), `timezone` ^0.11.2. `flutter_timezone` tidak dipakai (zona tetap Asia/Jakarta sesuai desain).

**Spec:** `docs/superpowers/specs/2026-12-01-local-notifications-design.md` · Mockup: `docs/mockup/index.html` mode rencana `#/notif`.

## Global Constraints

- Worktree `D:\Project\Bekara-notif`, branch `feat/notif` dari `main`. Flutter `C:\Development\flutter\bin\flutter.bat`.
- Tidak menyentuh production, tidak push, tidak ada migration. Mockup tidak diubah.
- `sync_engine.dart` / `sync_providers.dart` tidak diubah (branch lain sedang memperbaiki sinkron); penjadwal hanya mendengarkan `syncStatusProvider`.
- Izin Android 13+ `POST_NOTIFICATIONS`; alarm inexact, tanpa izin exact alarm.
- Teks persis seperti desain: "Tagihan <akun> jatuh tempo besok · Rp<sisa>", "<nama tagihan> jatuh tempo hari ini · perkiraan Rp<nominal>", "Sudah catat pengeluaran hari ini?". Nominal memakai `formatRupiah` app.
- Commit per task, pesan diakhiri baris `Co-Authored-By`.
- Akhir: `flutter analyze` bersih, `flutter test` lulus, `flutter build apk --debug --dart-define-from-file=config/local.json` berhasil.

## Review Focus

1. **Tidak ada notifikasi salah.** Tagihan lunas/batal atau sisa 0 tidak dijadwalkan; occurrence selain `PENDING` tidak dijadwalkan; sakelar mati tidak menjadwalkan; waktu yang sudah lewat tidak dijadwalkan. → `notification_schedule_test.dart`.
2. **Id stabil dan tidak bentrok.** Id dari jenis + id entitas atau tanggal (hash), di atas rentang id tetap (contoh). → `notification_schedule_test.dart`.
3. **Zona waktu.** Jam 08:00/20:00 Asia/Jakarta walau zona HP lain. → `notification_schedule_test.dart`.
4. **Penjadwalan ulang tidak menghapus notifikasi yang sedang tampil** (hanya jadwal tertunda yang dibatalkan), dan keluar akun membatalkan semuanya. → `notification_providers_test.dart`.
5. **Tes widget lama tidak terganggu**: penjadwal default `Noop` tidak berjalan (tanpa timer) kecuali bootstrap memasang plugin.

---

### Task 1: Dependensi + `buildSchedule`

**Files:** Modify `pubspec.yaml`; Create `lib/features/notifications/domain/notification_schedule.dart`, `test/features/notifications/notification_schedule_test.dart`.

**Interfaces:**
- `class NotificationPrefs { creditBills, recurringBills, dailyReminder, dailyHour, dailyMinute }`
- `class CreditBillDue { billId, accountName, dueDate, outstanding, status }`, `class RecurringDue { occurrenceId, name, dueDate, estimatedAmount, status }`
- `enum NotificationTarget { credit, cashFlow, record }` (payload string)
- `class PlannedNotification { id, at, title, body, target }`
- `List<PlannedNotification> buildSchedule({now, prefs, bills, occurrences, recordedToday, horizon = 30 hari})`; `int stableNotificationId(String key)`; `const dailyReminderId`, `sampleNotificationId`.

- [ ] Test gagal: H-1 08:00 WIB; lunas/batal/sisa 0 dilewati; H-1 lewat dilewati; di luar 30 hari dilewati; occurrence PENDING saja jam 08:00 hari-H; sakelar mati; harian per hari selama 30 hari, mulai besok bila jam lewat atau sudah catat; zona Asia/Jakarta saat `now` di UTC; id stabil & unik.
- [ ] PASS → Commit `feat(notif): pure notification schedule builder`

### Task 2: Preferensi + cache occurrence

**Files:** Create `lib/features/notifications/data/notification_settings.dart`, `lib/features/notifications/data/recurring_occurrence_cache.dart`, tests; Modify `lib/features/cash_flow/presentation/cash_flow_page.dart` (simpan cache setelah `obligations()`).

**Interfaces:** `NotificationSettings` (+`copyWith`, `timeLabel`), `notificationSettingsProvider` (AsyncNotifier: `setCreditBills/ setRecurringBills/ setDailyReminder/ setDailyTime`), `RecurringOccurrenceCache.read(userId)`, `.save(userId, rows)`, `.changes`.

- [ ] Test gagal (default ON + 20:00, simpan/muat, cache per user, baris rusak diabaikan) → PASS → Commit `feat(notif): notification settings and recurring bill cache`

### Task 3: `NotificationScheduler` + Android

**Files:** Create `lib/features/notifications/data/notification_scheduler.dart`; Modify `android/app/src/main/AndroidManifest.xml` (POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, receiver plugin), `res/raw/keep.xml` (ikon kecil), `lib/app/bootstrap.dart` (init timezone + plugin, payload peluncuran).

**Interfaces:** `NotificationScheduler { enabled; taps; takeLaunchTarget(); permissionGranted(); requestPermission(); replacePending(list); cancelAll(); show(PlannedNotification); openSystemSettings() }`, `notificationSchedulerProvider` (default Noop).

- [ ] Analyze bersih → Commit `feat(notif): notification scheduler on flutter_local_notifications`

### Task 4: Penjadwal ulang otomatis + batal saat keluar

**Files:** Create `lib/features/notifications/application/notification_providers.dart`, `test/features/notifications/notification_providers_test.dart`; Modify `lib/app/bekara_app.dart` (dengar keluar akun), `finance_home_page.dart` (watch penjadwal). Cache tagihan kredit diperbarui oleh `notificationRemoteRefreshProvider` setelah sinkron sukses (maks. tiap 30 menit: `list_recurring_obligations`, `credit_dashboard`, `list_credit_bills` per akun); `credit_page.dart` tidak diubah.

**Interfaces:** `NotificationDataSource.load(userId, householdId, now)`, `notificationSchedulingProvider` (autoDispose), `notificationSignOutListener`.

- [ ] Test gagal (Drift memori + scheduler palsu: jadwal awal, ulang saat `lastSuccessAt` berubah, saat preferensi berubah, `cancelAll` saat user null, minta izin sekali) → PASS → Commit `feat(notif): reschedule on start, sync and settings; cancel on sign-out`

### Task 5: Halaman Notifikasi + perutean ketukan

**Files:** Create `lib/features/notifications/presentation/notification_settings_page.dart`, `test/features/notifications/notification_settings_page_test.dart`; Modify `settings_tab.dart` (+test), `finance_home_page.dart` (buka halaman, rute ketukan).

- [ ] Test widget gagal (tiga sakelar ON, jam 20:00 tampil/sembunyi, contoh terkirim, kartu izin + tombol pengaturan, entri di Pengaturan) → PASS → Commit `feat(notif): Notifikasi settings page and tap routing`

### Task 6: Verifikasi akhir

- [ ] `flutter analyze`, `flutter test`, build APK debug; review `git diff main...feat/notif`; Commit `docs: local notifications status` bila ada catatan.

## Status (1 Des 2026)

Selesai di `feat/notif`: `flutter analyze` bersih, `flutter test` 443 lulus (44 baru), APK debug terbangun. Belum di-merge, belum dicoba di HP.

Cek manual di HP (Android 13+):
1. Login pertama → dialog izin notifikasi muncul; tolak → Pengaturan → Notifikasi menampilkan kartu "Notifikasi Bekara belum diizinkan" + "Buka pengaturan".
2. "Kirim contoh notifikasi" → notifikasi muncul; ketuk → form Catat terbuka.
3. Kartu kredit dengan tagihan jatuh tempo besok/lusa → notifikasi H-1 jam 08:00 (toleransi beberapa menit, alarm inexact); ketuk → tab Kredit.
4. Tagihan rutin PENDING (buka Cash Flow sekali) → notifikasi hari-H 08:00; ketuk → Cash Flow bagian Tagihan rutin.
5. Ganti jam pengingat ke 2–3 menit ke depan tanpa mencatat → pengingat muncul; catat transaksi dulu → pengingat hari itu tidak muncul.
6. Reboot HP → jadwal tetap ada. Keluar akun → tidak ada notifikasi lagi.
