# Logo dan Ikon Aplikasi Bekara — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ganti ikon bawaan Flutter, splash putih, dan ikon dompet generik dengan logo Bekara (rumah + "B" + keluarga) berwarna varian B.

**Architecture:** Skrip PowerShell (WIC + System.Drawing, tanpa Python) mengolah satu sumber webp menjadi PNG transparan berwarna terkunci. PNG itu dipakai `flutter_launcher_icons` untuk ikon Android dan oleh widget `BekaraLogo` di layar-layar bermerek. Splash Android memakai drawable per densitas dan warna per mode terang/gelap.

**Tech Stack:** Flutter (Material 3), `flutter_launcher_icons` (dev), PowerShell 5.1 + C# `Add-Type`, Android resources.

**Spec:** `docs/superpowers/specs/2026-11-29-brand-logo-design.md`

## Global Constraints

- Teal rumah/"B": `#2A9D8F`. Oranye keluarga: `#E07A3F`. Tidak ada warna lain pada simbol.
- Latar adaptive icon dan splash terang: `#FFF8EF`. Splash gelap: `#1B1A1F`.
- Tulisan "Bekara": Plus Jakarta Sans, `FontWeight.w800`, warna `palette.ink`.
- Palet/tema tidak diubah. Hanya Android (ios: false).
- Flutter: `C:\Development\flutter\bin\flutter.bat`. Python tidak tersedia.
- Sumber logo disalin ke repo: `tool/brand/source/bekara_logo_source.webp` (dari `%USERPROFILE%\Downloads\8a4de10f-ec14-4e73-b3cb-f2fc4386c51e.webp`, 1024×1024, logo di atas putih; bbox simbol ≈ (166,134)–(860,886); tinta sumber terukur teal ≈ `#319D92`, oranye ≈ `#F19030`).

## Review Focus

1. Mode gelap: tulisan "Bekara" harus terbaca (warna = `malamHangat.ink`), simbol tetap berwarna asli → test di Task 2.
2. `BootstrapErrorApp` memakai `MaterialApp` polos tanpa `BekaraPalette`; `BekaraLogo` tidak boleh crash di sana → test di Task 2.
3. Teks diperbesar (text scale 2.0) di layar login tidak boleh overflow → test di Task 2.
4. Masker ikon bulat (launcher Pixel) tidak boleh memotong atap/cerobong → cek manual emulator di Task 4.
5. Themed icon Android 13+ harus menampilkan siluet utuh, bukan kotak → cek manual emulator di Task 4.

---

### Task 1: Pipeline aset logo

**Files:**
- Create: `tool/brand/source/bekara_logo_source.webp` (salinan sumber)
- Create: `tool/brand/make_brand_assets.ps1`
- Create (output, di-commit): `assets/brand/bekara_mark.png`, `tool/brand/out/icon_foreground.png`, `tool/brand/out/icon_monochrome.png`, `tool/brand/out/icon_legacy.png`, `android/app/src/main/res/drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/launch_logo.png`
- Test: `test/brand/brand_assets_test.dart`

**Interfaces:**
- Produces: `assets/brand/bekara_mark.png` (512×512, transparan, simbol mengisi persegi dengan margin 2%); `tool/brand/out/icon_foreground.png` (1024×1024 transparan, simbol diskalakan ke 52% lebar kanvas, di tengah); `icon_monochrome.png` (sama dengan foreground, semua piksel putih, alfa sama); `icon_legacy.png` (1024×1024, latar `#FFF8EF` opak penuh, simbol 70%); `launch_logo.png` 96dp = 96/144/192/288/384 px, transparan.

- [ ] **Step 1: Write the failing test** `test/brand/brand_assets_test.dart`

Helper `Future<(int w, int h, Uint8List rgba)> _decode(String path)` memakai `File(path).readAsBytes()` → `ui.instantiateImageCodec` → `toByteData(format: ui.ImageByteFormat.rawRgba)`, dijalankan di dalam `t.runAsync`.

```dart
testWidgets('mark is 512 square, transparent corners, only brand inks', (t) async {
  final (w, h, px) = (await t.runAsync(() => _decode('assets/brand/bekara_mark.png')))!;
  expect((w, h), (512, 512));
  expect(_alphaAt(px, w, 0, 0), 0);
  expect(_alphaAt(px, w, w - 1, h - 1), 0);
  final opaque = _opaqueColors(px); // set of 0xRRGGBB where alpha == 255
  expect(opaque, isNotEmpty);
  expect(opaque.every((c) => _near(c, 0x2A9D8F, 3) || _near(c, 0xE07A3F, 3)), isTrue);
  expect(opaque.any((c) => _near(c, 0x2A9D8F, 3)), isTrue);
  expect(opaque.any((c) => _near(c, 0xE07A3F, 3)), isTrue);
});
testWidgets('foreground/monochrome 1024, mono opaque pixels all white, same alpha', ...);
  // (w,h)==(1024,1024) both; mono opaque colors == {0xFFFFFF}; alpha arrays identical;
  // foreground opaque bbox width <= 1024*0.53
testWidgets('legacy icon 1024 with opaque #FFF8EF corners', ...);
testWidgets('launch_logo sizes per density', ...);
  // mdpi 96, hdpi 144, xhdpi 192, xxhdpi 288, xxxhdpi 384 (square)
```
`_near(a, b, tol)`: tiap kanal RGB selisih ≤ tol.

- [ ] **Step 2: Run test to verify it fails**

Run: `C:\Development\flutter\bin\flutter.bat test test/brand/brand_assets_test.dart`
Expected: FAIL (file not found)

- [ ] **Step 3: Implement `tool/brand/make_brand_assets.ps1`**

Parameter: `-Source` (default `tool/brand/source/bekara_logo_source.webp`), dijalankan dari root repo. Decode dengan `System.Windows.Media.Imaging.BitmapDecoder` → `FormatConvertedBitmap` Bgra32. Kerja per piksel di C# (`Add-Type`), bukan loop PowerShell. Per piksel, hitung cakupan tinta relatif putih untuk tiap tinta sumber, ambil yang galatnya terkecil:

```
a_ink = clamp(Σk (255-c_k)(255-ink_k) / Σk (255-ink_k)², 0, 1)
err   = Σk (255 - a(255-ink_k) - c_k)²
out   = RGB tinta target (teal→#2A9D8F, oranye→#E07A3F), alpha = round(255·a)
```
Lalu: crop ke bbox piksel non-putih (R+G+B < 690) + margin 2%, pad jadi persegi transparan, skalakan (`Format32bppPArgb`, `HighQualityBicubic`) ke tiap output di atas. Monokrom = alfa sama, RGB putih. Legacy = latar `#FFF8EF` lalu simbol 70% di-composite di tengah. Skrip menulis daftar file output beserta ukurannya.

- [ ] **Step 4: Run script, then tests**

Run: `powershell -ExecutionPolicy Bypass -File tool/brand/make_brand_assets.ps1` lalu `flutter.bat test test/brand/brand_assets_test.dart`
Expected: semua PASS. Buka `assets/brand/bekara_mark.png` dan pastikan tepinya halus dan anak tetap ruang kosong.

- [ ] **Step 5: Commit**

`git add tool/brand assets/brand android/app/src/main/res/drawable-*dpi test/brand` → `feat(brand): logo asset pipeline`

---

### Task 2: Widget `BekaraLogo`

**Files:**
- Create: `lib/ui/bekara_logo.dart`
- Modify: `lib/ui/ui.dart` (export), `pubspec.yaml` (bagian `flutter:` tambah `assets: - assets/brand/bekara_mark.png`)
- Test: `test/ui/bekara_logo_test.dart`

**Interfaces:**
- Consumes: `assets/brand/bekara_mark.png` (Task 1)
- Produces: `class BekaraLogo extends StatelessWidget { const BekaraLogo({Key? key, double size = 72, bool showWordmark = false}); }` dan `const kBekaraMarkAsset = 'assets/brand/bekara_mark.png';`

- [ ] **Step 1: Write the failing tests**

```dart
testWidgets('mark only: image asset, no wordmark, semantics "Logo Bekara"', ...);
  // find.image(const AssetImage(kBekaraMarkAsset)) findsOneWidget; find.text('Bekara') findsNothing;
  // find.bySemanticsLabel('Logo Bekara') findsOneWidget; Image size == 72x72
testWidgets('wordmark uses palette ink, w800 (jingga and malamHangat)', ...);
  // for p in [paletteFor(jingga), malamHangat]: Text 'Bekara' style.color == p.ink, fontWeight == w800
testWidgets('works without BekaraPalette (plain MaterialApp)', ...);
  // pump MaterialApp(home: BekaraLogo(showWordmark: true)); expect(t.takeException(), isNull)
testWidgets('no overflow at text scale 2.0 in 360px wide column', ...);
  // MediaQuery textScaler TextScaler.linear(2.0), SizedBox(width: 360), size 72 → takeException null
```

- [ ] **Step 2: Run to verify fail** — `flutter.bat test test/ui/bekara_logo_test.dart` → FAIL (undefined `BekaraLogo`)

- [ ] **Step 3: Implement `BekaraLogo`**

`Column(mainAxisSize: min)`: `Image.asset(kBekaraMarkAsset, width: size, height: size, filterQuality: FilterQuality.medium, semanticLabel: 'Logo Bekara')`; bila `showWordmark`, jarak `size * 0.15` lalu `Text('Bekara', textAlign: center, style: fontSize size * 0.42, w800, color: ink)` dengan `ink = Theme.of(context).extension<BekaraPalette>()?.ink ?? Theme.of(context).colorScheme.onSurface`. Saat wordmark tampil, bungkus dengan `Semantics(label: 'Bekara', container: true)` dan `excludeSemantics: true`.

- [ ] **Step 4: Run to verify pass** — test file PASS, `flutter.bat analyze` bersih.

- [ ] **Step 5: Commit** — `feat(ui): BekaraLogo widget`

---

### Task 3: Pasang logo di layar bermerek

**Files:**
- Modify: `lib/features/auth/presentation/auth_page.dart:55-68` (IconTile dompet + teks "Bekara" → `BekaraLogo(size: 88, showWordmark: true)`)
- Modify: `lib/app/security/lock_gate.dart:82` (`PrivacyCover`: `BekaraLogo(size: 104)`), `:134` (`LockScreen`: `BekaraLogo(size: 88)` menggantikan gembok besar; teks "Bekara terkunci" tetap)
- Modify: `lib/app/bootstrap_error_app.dart` (`Icon(Icons.error_outline, size: 48)` → `BekaraLogo(size: 72)`; widget tidak lagi `const` bila perlu)
- Modify: `lib/features/household/presentation/household_onboarding_page.dart` (sebelum teks "Selamat datang!": `Align(alignment: Alignment.centerLeft, child: BekaraLogo(size: 56))` + `SizedBox(height: 12)`)
- Test: `test/security/lock_gate_test.dart`, `test/ui/bekara_logo_test.dart`

**Interfaces:**
- Consumes: `BekaraLogo` (Task 2)

- [ ] **Step 1: Write the failing tests**

Di `lock_gate_test.dart`, tambah assertion pada test yang sudah memunculkan `LockScreen` dan `PrivacyCover`: `expect(find.byType(BekaraLogo), findsOneWidget)` dan `expect(find.byIcon(Icons.account_balance_wallet_outlined), findsNothing)`. Di `bekara_logo_test.dart`: `testWidgets('BootstrapErrorApp shows logo', ...)` → pump `const BootstrapErrorApp()`, `find.byType(BekaraLogo)` findsOneWidget, teks 'Bekara tidak dapat dimulai' tetap ada.

- [ ] **Step 2: Run to verify fail** — `flutter.bat test test/security/lock_gate_test.dart test/ui/bekara_logo_test.dart` → FAIL

- [ ] **Step 3: Apply the four replacements above.** Hapus import `IconTile`/`ui.dart` yang tidak terpakai lagi.

- [ ] **Step 4: Run full suite** — `flutter.bat analyze` bersih; `flutter.bat test` semua PASS.

- [ ] **Step 5: Commit** — `feat(ui): brand logo on auth, lock, bootstrap error and onboarding`

---

### Task 4: Ikon launcher dan splash Android

**Files:**
- Modify: `pubspec.yaml` (dev dependency via `flutter.bat pub add --dev flutter_launcher_icons`; blok config di bawah)
- Generated: `android/app/src/main/res/mipmap-*/ic_launcher.png`, `mipmap-anydpi-v26/ic_launcher.xml`, `drawable-*/ic_launcher_foreground.png`, `ic_launcher_monochrome.png`, `values/colors.xml`
- Modify: `android/app/src/main/res/drawable/launch_background.xml`, `drawable-v21/launch_background.xml`
- Create: `values/colors.xml` entri `splash_background` (`#FFF8EF`) — gabung dengan file yang dibuat generator bila ada; `values-night/colors.xml` (`splash_background` `#1B1A1F`); `values-v31/styles.xml`, `values-night-v31/styles.xml`
- Modify: `docs/implementation-status.md`, `CHANGELOG-AI.md`

- [ ] **Step 1: Config `flutter_launcher_icons` di `pubspec.yaml`**

```yaml
flutter_launcher_icons:
  android: true
  ios: false
  image_path: "tool/brand/out/icon_legacy.png"
  adaptive_icon_background: "#FFF8EF"
  adaptive_icon_foreground: "tool/brand/out/icon_foreground.png"
  adaptive_icon_monochrome: "tool/brand/out/icon_monochrome.png"
```

- [ ] **Step 2: Generate** — `flutter.bat pub get` lalu `C:\Development\flutter\bin\dart.bat run flutter_launcher_icons`. Expected: `mipmap-anydpi-v26/ic_launcher.xml` berisi `<background>`, `<foreground>`, `<monochrome>`.

- [ ] **Step 3: Splash**

Kedua `launch_background.xml`: item `@color/splash_background` lalu `<item><bitmap android:gravity="center" android:src="@drawable/launch_logo"/></item>`. `values-v31/styles.xml` dan `values-night-v31/styles.xml`: salin `LaunchTheme`/`NormalTheme` dari file non-v31 pasangannya (parent tetap sama), tambah `<item name="android:windowSplashScreenBackground">@color/splash_background</item>` pada `LaunchTheme`.

- [ ] **Step 4: Verify**

`flutter.bat analyze`, `flutter.bat test` PASS; `flutter.bat build apk --debug --dart-define-from-file=config/dev.json` sukses. Instal di emulator API 33+: ikon di launcher (masker bulat tidak memotong atap/cerobong; bila terpotong, turunkan skala foreground di skrip Task 1 dan generate ulang), themed icon aktif menampilkan siluet utuh, splash terang dan gelap berlogo di tengah. Ambil screenshot untuk product owner.

- [ ] **Step 5: Docs + commit**

Catat di `docs/implementation-status.md` (baris logo/ikon: DONE CODE) dan `CHANGELOG-AI.md` (entri 29 November 2026). Commit: `feat(android): brand launcher icon and splash`.
