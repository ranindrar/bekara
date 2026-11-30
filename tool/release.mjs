#!/usr/bin/env node
// Builds a signed release APK and publishes it to the public `app-releases`
// Supabase Storage bucket, then updates latest.json so installed apps offer
// the update. See docs/release.md.
//
//   node tool/release.mjs --notes "Edit transaksi" [--min-build 3]
//        [--config config/dev.json] [--universal] [--keep 3] [--dry-run]

import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const bucket = 'app-releases';
const flutter = process.env.FLUTTER ?? 'C:\\Development\\flutter\\bin\\flutter.bat';

function fail(message) {
  console.error(`\n✗ ${message}`);
  process.exit(1);
}

function parseArgs(argv) {
  const args = { notes: '', minBuild: null, config: 'config/dev.json', dryRun: false, universal: false, keep: 3 };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    const next = () => {
      if (i + 1 >= argv.length) fail(`${a} butuh nilai`);
      return argv[++i];
    };
    if (a === '--notes') args.notes = next();
    else if (a === '--min-build') args.minBuild = Number(next());
    else if (a === '--config') args.config = next();
    else if (a === '--keep') args.keep = Number(next());
    else if (a === '--dry-run') args.dryRun = true;
    else if (a === '--universal') args.universal = true;
    else fail(`argumen tidak dikenal: ${a}`);
  }
  if (args.minBuild !== null && !(Number.isInteger(args.minBuild) && args.minBuild > 0)) {
    fail('--min-build harus bilangan bulat positif');
  }
  if (!(Number.isInteger(args.keep) && args.keep >= 1)) fail('--keep minimal 1');
  return args;
}

function run(cmd, cmdArgs, { allowFail = false } = {}) {
  const quoted = cmdArgs.map((x) => (/[\s"]/.test(x) ? `"${x.replace(/"/g, '\\"')}"` : x));
  console.log(`$ ${cmd} ${quoted.join(' ')}`);
  const r = spawnSync(cmd, quoted, { cwd: root, stdio: 'inherit', shell: true });
  if (r.status !== 0 && !allowFail) fail(`perintah gagal (exit ${r.status})`);
  return r.status === 0;
}

function capture(cmd, cmdArgs) {
  const r = spawnSync(cmd, cmdArgs, { cwd: root, encoding: 'utf8', shell: true });
  return { ok: r.status === 0, out: `${r.stdout ?? ''}${r.stderr ?? ''}` };
}

function readVersion() {
  const pubspec = readFileSync(join(root, 'pubspec.yaml'), 'utf8');
  const m = pubspec.match(/^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$/m);
  if (!m) fail('pubspec.yaml: version harus berbentuk X.Y.Z+N');
  return { version: m[1], build: Number(m[2]) };
}

function readSupabaseUrl(configPath) {
  const file = resolve(root, configPath);
  if (!existsSync(file)) fail(`config tidak ditemukan: ${file}`);
  const url = JSON.parse(readFileSync(file, 'utf8')).SUPABASE_URL;
  if (!url || !/^https:\/\//.test(url)) fail(`${configPath}: SUPABASE_URL harus URL https production`);
  return url.replace(/\/+$/, '');
}

async function fetchLive(baseUrl) {
  const url = `${baseUrl}/storage/v1/object/public/${bucket}/latest.json?t=${Date.now()}`;
  const res = await fetch(url);
  if (res.status === 404 || res.status === 400) return null; // first release
  if (!res.ok) fail(`gagal membaca latest.json yang live (HTTP ${res.status})`);
  return res.json();
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const { version, build } = readVersion();
  const baseUrl = readSupabaseUrl(args.config);

  if (!args.dryRun) {
    if (!existsSync(join(root, 'android', 'key.properties'))) {
      fail('android/key.properties tidak ada: keystore release dibutuhkan (lihat docs/release.md)');
    }
    const status = capture('git', ['status', '--porcelain', '--untracked-files=no']);
    if (!status.ok || status.out.trim() !== '') fail('working tree belum bersih: commit dulu perubahan sebelum rilis');
  }

  const live = await fetchLive(baseUrl);
  if (live && Number(live.build) >= build) {
    fail(`build live ${live.build} >= build lokal ${build}: naikkan versi di pubspec.yaml`);
  }
  const minBuild = args.minBuild ?? (live ? Number(live.min_build) || 1 : 1);
  if (minBuild > build) fail(`--min-build ${minBuild} lebih besar dari build ${build}`);

  // Unique per build: a reused name could be served stale by the CDN and
  // reinstall the old build (an update loop under --min-build).
  const apkName = `bekara-${version}-b${build}.apk`;
  const manifest = {
    version,
    build,
    min_build: minBuild,
    apk: apkName,
    notes: args.notes,
    released_at: new Date().toISOString(),
  };
  // Relative to root: Supabase CLI misreads absolute Windows paths (C:...) as remote.
  process.chdir(root);
  const outDir = `build/release-${build}`;
  mkdirSync(outDir, { recursive: true });
  const manifestPath = `${outDir}/latest.json`;
  writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);

  console.log(`\nRilis ${version} (build ${build}), min_build ${minBuild}`);
  console.log(live ? `Live sekarang: ${live.version} (build ${live.build})` : 'Belum ada rilis live (rilis pertama).');
  console.log(JSON.stringify(manifest, null, 2));
  if (args.dryRun) {
    console.log('\n--dry-run: tidak build dan tidak mengunggah.');
    return;
  }

  const buildArgs = ['build', 'apk', '--release', `--dart-define-from-file=${args.config}`];
  if (!args.universal) buildArgs.push('--target-platform', 'android-arm64');
  run(flutter, buildArgs);
  const builtApk = join(root, 'build', 'app', 'outputs', 'flutter-apk', 'app-release.apk');
  if (!existsSync(builtApk)) fail(`APK tidak ditemukan: ${builtApk}`);
  const apkPath = `${outDir}/${apkName}`;
  copyFileSync(builtApk, apkPath);

  // APK first, so latest.json never points at a file that is not there yet.
  run('npx', ['supabase', 'storage', 'cp', apkPath, `ss:///${bucket}/${apkName}`, '--remote', '--experimental', '--yes',
    '--content-type', 'application/vnd.android.package-archive', '--cache-control', 'max-age=86400']);
  const jsonArgs = ['supabase', 'storage', 'cp', manifestPath, `ss:///${bucket}/latest.json`, '--remote', '--experimental', '--yes',
    '--cache-control', 'max-age=60', '--content-type', 'application/json'];
  if (!run('npx', jsonArgs, { allowFail: true })) {
    console.log('Menimpa latest.json gagal; hapus lalu unggah ulang.');
    run('npx', ['supabase', 'storage', 'rm', `ss:///${bucket}/latest.json`, '--remote', '--experimental', '--yes']);
    run('npx', jsonArgs);
  }

  const after = await fetchLive(baseUrl);
  if (!after || Number(after.build) !== build) fail('latest.json live belum menunjukkan build baru; cek bucket di dashboard');

  // Keep the newest APKs only: Storage on the Free plan is 1 GB.
  const listing = capture('npx', ['supabase', 'storage', 'ls', `ss:///${bucket}/`, '--remote', '--experimental']);
  const buildOf = (name) => Number(name.match(/-b(\d+)\.apk$/)[1]);
  const apks = [...new Set(listing.out.match(/bekara-\d+\.\d+\.\d+-b\d+\.apk/g) ?? [])]
    .sort((a, b) => buildOf(b) - buildOf(a));
  for (const old of apks.slice(args.keep)) {
    if (old === apkName) continue;
    run('npx', ['supabase', 'storage', 'rm', `ss:///${bucket}/${old}`, '--remote', '--experimental', '--yes'], { allowFail: true });
  }

  console.log(`\n✓ Bekara ${version} (build ${build}) sudah live.`);
  console.log(`  APK: ${baseUrl}/storage/v1/object/public/${bucket}/${apkName}`);
}

main().catch((e) => fail(e?.stack ?? String(e)));
