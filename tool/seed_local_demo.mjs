// Seeds two demo accounts with sample data on the LOCAL Supabase stack only,
// so the wallet-visibility feature can be tried by hand in the app.
// Refuses to run against anything other than 127.0.0.1/localhost.
//
// Usage: SUPABASE_URL=http://127.0.0.1:54321 SUPABASE_ANON_KEY=... node tool/seed_local_demo.mjs

import { randomUUID } from 'node:crypto';

const URL_ = process.env.SUPABASE_URL ?? 'http://127.0.0.1:54321';
const KEY = process.env.SUPABASE_ANON_KEY;
if (!/^http:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(URL_)) {
  console.error('Refusing to seed: SUPABASE_URL must point to the local stack.');
  process.exit(2);
}
if (!KEY) { console.error('SUPABASE_ANON_KEY is required'); process.exit(2); }

const PASSWORD = 'bekara-demo-123';
const A_EMAIL = 'suami@bekara.local';
const B_EMAIL = 'istri@bekara.local';
const today = new Date().toISOString().slice(0, 10);

async function auth(email) {
  const headers = { apikey: KEY, 'content-type': 'application/json' };
  let res = await fetch(`${URL_}/auth/v1/token?grant_type=password`, { method: 'POST', headers, body: JSON.stringify({ email, password: PASSWORD }) });
  if (res.status === 400) res = await fetch(`${URL_}/auth/v1/signup`, { method: 'POST', headers, body: JSON.stringify({ email, password: PASSWORD, data: { display_name: email.split('@')[0] } }) });
  const body = await res.json();
  if (!body.access_token) throw new Error(`auth ${email}: ${JSON.stringify(body)}`);
  return { token: body.access_token, email };
}

async function rpc(user, fn, params = {}) {
  const res = await fetch(`${URL_}/rest/v1/rpc/${fn}`, {
    method: 'POST',
    headers: { apikey: KEY, authorization: `Bearer ${user.token}`, 'content-type': 'application/json' },
    body: JSON.stringify(params),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${fn}: ${res.status} ${text}`);
  return text ? JSON.parse(text) : null;
}

const A = await auth(A_EMAIL);
const B = await auth(B_EMAIL);
const ctx = await rpc(A, 'get_my_context');
if (JSON.stringify(ctx).includes('Rumah Demo')) {
  console.log('Demo data already seeded.');
} else {
  await rpc(A, 'create_household', { payload: { name: 'Rumah Demo', reportingStartDay: 25 } });
  const invite = await rpc(A, 'create_invitation', { invitee_email: B_EMAIL });
  await rpc(B, 'accept_invitation', { invitation_token: invite.token ?? invite.invitationToken });

  const wallet = (user, name, walletType, openingBalance, isShared, partnerVisible = true) =>
    rpc(user, 'create_wallet', { payload: { name, walletType, openingBalance, isShared, acceptsHouseholdTransfer: isShared, partnerVisible } });
  await wallet(A, 'BCA Suami', 'BANK_ACCOUNT', '8000000', false, true);
  await wallet(A, 'Tabungan Rahasia Suami', 'SAVING', '15000000', false, false);
  await wallet(A, 'Kas Rumah Tangga', 'BANK_ACCOUNT', '5000000', true);
  await wallet(B, 'GoPay Istri', 'E_WALLET', '750000', false, true);
  await wallet(B, 'Dana Darurat Istri', 'SAVING', '6000000', false, false);

  const walletsA = await rpc(A, 'list_wallets');
  const byName = (n) => walletsA.find((w) => w.name === n);
  const cats = await rpc(A, 'list_categories', { category_direction: 'EXPENSE' });
  const hhCat = cats.find((c) => c.scope === 'HOUSEHOLD');
  const tx = (user, walletId, amount, description) => rpc(user, 'post_transaction', { payload: {
    clientReferenceId: randomUUID(), walletId, categoryId: hhCat.id, kind: 'EXPENSE', amount, description,
    transactionDate: today, scope: 'HOUSEHOLD', privacyMode: 'HOUSEHOLD_VISIBLE' } });
  await tx(A, byName('Kas Rumah Tangga').id, '350000', 'Belanja mingguan');
  await tx(A, byName('Tabungan Rahasia Suami').id, '200000', 'Bayar listrik (dari tabungan)');
  await tx(B, byName('Kas Rumah Tangga').id, '120000', 'Sayur dan buah');
  console.log('Demo data seeded.');
}

console.log(`\nLogin akun demo (password sama: ${PASSWORD})`);
console.log(`  A: ${A_EMAIL}  -> dompet tersembunyi: "Tabungan Rahasia Suami"`);
console.log(`  B: ${B_EMAIL}  -> dompet tersembunyi: "Dana Darurat Istri"`);
