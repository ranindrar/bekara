#!/usr/bin/env node
// Builds the targeted Supabase Auth config change for the account package
// (email templates with an 8-digit code, site_url, OTP expiry) and, only with
// --apply, sends it to the Management API. Never use `supabase config push`
// for auth: the local [auth] section differs from production on purpose.
// See docs/release.md ("Konfigurasi Auth production").
//
//   node tool/apply_auth_config.mjs [--project-ref <ref>]          # dry run (default)
//   node tool/apply_auth_config.mjs [--project-ref <ref>] --apply  # PATCH production
//
// --apply needs SUPABASE_ACCESS_TOKEN (or the CLI token file
// ~/.supabase/access-token). SMTP credentials are never handled here.

import { existsSync, readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const templatesDir = join(root, 'supabase', 'templates');

export const SUBJECTS = {
  confirmation: 'Kode konfirmasi Bekara',
  recovery: 'Kode reset kata sandi Bekara',
};
export const OTP_EXPIRY_SECONDS = 3600;

export function parseArgs(argv) {
  const args = { apply: false, projectRef: null };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--apply') args.apply = true;
    else if (a === '--dry-run') args.apply = false;
    else if (a === '--project-ref') {
      if (i + 1 >= argv.length) throw new Error('--project-ref butuh nilai');
      args.projectRef = argv[++i];
    } else throw new Error(`argumen tidak dikenal: ${a}`);
  }
  return args;
}

/** Only these fields change; everything else in production auth stays as is. */
export function buildAuthPatch({ projectRef, dir = templatesDir }) {
  if (!/^[a-z0-9]+$/.test(projectRef ?? '')) throw new Error(`project ref tidak valid: ${projectRef}`);
  const read = (name) => readFileSync(join(dir, `${name}.html`), 'utf8');
  return {
    site_url: `https://${projectRef}.supabase.co`,
    mailer_otp_exp: OTP_EXPIRY_SECONDS,
    mailer_subjects_confirmation: SUBJECTS.confirmation,
    mailer_templates_confirmation_content: read('confirmation'),
    mailer_subjects_recovery: SUBJECTS.recovery,
    mailer_templates_recovery_content: read('recovery'),
  };
}

function readProjectRef(explicit) {
  if (explicit) return explicit;
  const file = join(root, 'supabase', '.temp', 'project-ref');
  if (existsSync(file)) return readFileSync(file, 'utf8').trim();
  throw new Error('project ref tidak diketahui: pakai --project-ref <ref> atau `npx supabase link` dulu');
}

function readAccessToken() {
  if (process.env.SUPABASE_ACCESS_TOKEN) return process.env.SUPABASE_ACCESS_TOKEN.trim();
  const file = join(homedir(), '.supabase', 'access-token');
  if (existsSync(file)) return readFileSync(file, 'utf8').trim();
  throw new Error(
    'token tidak ada: set SUPABASE_ACCESS_TOKEN (Dashboard → Account → Access Tokens), jangan disimpan di repo',
  );
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const projectRef = readProjectRef(args.projectRef);
  const patch = buildAuthPatch({ projectRef });
  const url = `https://api.supabase.com/v1/projects/${projectRef}/config/auth`;

  console.log(`PATCH ${url}`);
  console.log(JSON.stringify(patch, null, 2));
  console.log('\nSebelum dan sesudah --apply, jalankan dan tunjukkan ke product owner:');
  console.log('  npx supabase config diff');

  if (!args.apply) {
    console.log('\n(dry run: tidak ada yang dikirim. Tambah --apply untuk menerapkan.)');
    return;
  }

  const response = await fetch(url, {
    method: 'PATCH',
    headers: { Authorization: `Bearer ${readAccessToken()}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(patch),
  });
  const text = await response.text();
  if (!response.ok) throw new Error(`Management API ${response.status}: ${text}`);
  const applied = JSON.parse(text);
  for (const [key, value] of Object.entries(patch)) {
    if (applied[key] !== value) throw new Error(`nilai ${key} di production tidak sesuai setelah PATCH`);
  }
  console.log('\n✓ Konfigurasi Auth diterapkan. Jalankan `npx supabase config diff` lagi.');
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  main().catch((error) => {
    console.error(`\n✗ ${error.message}`);
    process.exit(1);
  });
}
