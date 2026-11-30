// node --test tool/apply_auth_config.test.mjs
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { buildAuthPatch, parseArgs } from './apply_auth_config.mjs';

test('patch contains only targeted fields', () => {
  const patch = buildAuthPatch({ projectRef: 'abc' });
  assert.deepEqual(Object.keys(patch).sort(), [
    'mailer_otp_exp',
    'mailer_subjects_confirmation',
    'mailer_subjects_recovery',
    'mailer_templates_confirmation_content',
    'mailer_templates_recovery_content',
    'site_url',
  ]);
  assert.equal(patch.mailer_otp_exp, 3600);
  assert.equal(patch.mailer_subjects_confirmation, 'Kode konfirmasi Bekara');
  assert.equal(patch.mailer_subjects_recovery, 'Kode reset kata sandi Bekara');
});

test('templates use token and no links', () => {
  const patch = buildAuthPatch({ projectRef: 'abc' });
  for (const content of [patch.mailer_templates_confirmation_content, patch.mailer_templates_recovery_content]) {
    assert.match(content, /\{\{ \.Token \}\}/);
    assert.doesNotMatch(content, /ConfirmationURL|TokenHash|href=/i);
  }
  assert.match(patch.mailer_templates_confirmation_content, /Berlaku 1 jam/);
  assert.match(patch.mailer_templates_recovery_content, /Abaikan/);
});

test('site_url derives from project ref', () => {
  assert.equal(buildAuthPatch({ projectRef: 'abc' }).site_url, 'https://abc.supabase.co');
});

test('dry run is default', () => {
  assert.equal(parseArgs([]).apply, false);
  assert.equal(parseArgs(['--apply']).apply, true);
  assert.equal(parseArgs(['--project-ref', 'xyz']).projectRef, 'xyz');
  assert.throws(() => parseArgs(['--push']), /argumen tidak dikenal/);
});
