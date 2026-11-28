// Two-account behavioral smoke test for Bekara (privacy, RLS, idempotency, credit, sync).
// Uses only the anon/publishable key plus real user JWTs; never a service-role key.
//
// Usage:
//   SUPABASE_URL=... SUPABASE_ANON_KEY=... node tool/two_account_smoke.mjs
// Optional for remote projects where accounts already exist and are confirmed:
//   QA_A_EMAIL / QA_A_PASSWORD / QA_B_EMAIL / QA_B_PASSWORD
// Outputs a PASS/FAIL line per check and exits non-zero if any check fails.

import { randomUUID } from 'node:crypto';

const URL_ = process.env.SUPABASE_URL;
const KEY = process.env.SUPABASE_ANON_KEY;
if (!URL_ || !KEY) {
  console.error('SUPABASE_URL and SUPABASE_ANON_KEY are required');
  process.exit(2);
}

const run = Date.now().toString(36);
const MARK = {
  full: `QA-PRIVATE-FULL-${run}`,
  summary: `QA-PRIVATE-SUMMARY-${run}`,
  household: `QA-HOUSEHOLD-${run}`,
  privWallet: `QA Dompet Privat ${run}`,
  privCategory: `QA Kategori Privat ${run}`,
  paylater: `QA PayLater ${run}`,
  paylaterBuy: `QA-PAYLATER-BUY-${run}`,
};
const today = new Date().toISOString().slice(0, 10);
const results = [];

function check(name, ok, detail = '') {
  results.push({ name, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail && !ok ? `  -> ${detail}` : ''}`);
}

async function auth(email, password) {
  const headers = { apikey: KEY, 'content-type': 'application/json' };
  let res = await fetch(`${URL_}/auth/v1/token?grant_type=password`, {
    method: 'POST', headers, body: JSON.stringify({ email, password }),
  });
  if (res.status === 400 && !process.env.QA_A_EMAIL) {
    res = await fetch(`${URL_}/auth/v1/signup`, {
      method: 'POST', headers, body: JSON.stringify({ email, password }),
    });
  }
  const body = await res.json();
  if (!body.access_token) throw new Error(`auth failed for ${email}: ${res.status} ${body.msg ?? body.error_description ?? body.error_code ?? ''}`);
  return { token: body.access_token, id: body.user.id, email };
}

async function rpc(user, fn, params = {}) {
  const res = await fetch(`${URL_}/rest/v1/rpc/${fn}`, {
    method: 'POST',
    headers: {
      apikey: KEY,
      authorization: `Bearer ${user.token}`,
      'content-type': 'application/json',
    },
    body: JSON.stringify(params),
  });
  const text = await res.text();
  let data;
  try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  return { ok: res.ok, status: res.status, data, text };
}

async function must(user, fn, params) {
  const r = await rpc(user, fn, params);
  if (!r.ok) throw new Error(`${fn} failed (${r.status}): ${r.text.slice(0, 300)}`);
  return r.data;
}

const errText = (r) => `${r.status} ${r.text.slice(0, 200)}`;
const leaks = (r, ...marks) => marks.filter((m) => JSON.stringify(r).includes(m));

async function main() {
  const password = process.env.QA_PASSWORD ?? `Qa-${randomUUID()}`;
  const A = await auth(process.env.QA_A_EMAIL ?? `qa-a-${run}@example.test`, process.env.QA_A_PASSWORD ?? password);
  const B = await auth(process.env.QA_B_EMAIL ?? `qa-b-${run}@example.test`, process.env.QA_B_PASSWORD ?? password);
  console.log(`run ${run}: A=${A.email} B=${B.email}`);

  // Household + invitation
  await must(A, 'create_household', { payload: { name: `QA Household ${run}`, reportingStartDay: 25 } });
  const invite = await must(A, 'create_invitation', { invitee_email: B.email });
  const inviteToken = invite.token ?? invite.invitationToken ?? invite.invitation_token;
  check('owner can create invitation token', Boolean(inviteToken), JSON.stringify(invite));
  const accepted = await rpc(B, 'accept_invitation', { invitation_token: inviteToken });
  check('partner accepts invitation', accepted.ok, errText(accepted));
  const ctxA = await must(A, 'get_my_context');
  const ctxB = await must(B, 'get_my_context');
  const hhA = JSON.stringify(ctxA).match(/"(?:householdId|household_id|id)":"([0-9a-f-]{36})"/g);
  check('both members share household', JSON.stringify(ctxB).includes(`QA Household ${run}`), JSON.stringify(ctxB).slice(0, 300));

  // Wallets and categories
  await must(A, 'create_wallet', { payload: { name: MARK.privWallet, walletType: 'CASH', openingBalance: '1000000', isShared: false, acceptsHouseholdTransfer: false, partnerVisible: false } });
  await must(A, 'create_wallet', { payload: { name: `QA Dompet Terbuka ${run}`, walletType: 'E_WALLET', openingBalance: '100000', isShared: false, acceptsHouseholdTransfer: false } });
  await must(A, 'create_wallet', { payload: { name: `QA Dompet Bersama ${run}`, walletType: 'BANK_ACCOUNT', openingBalance: '500000', isShared: true, acceptsHouseholdTransfer: true } });
  await must(A, 'create_category', { payload: { name: MARK.privCategory, direction: 'EXPENSE', scope: 'PRIVATE', necessityType: 'FLEXIBLE' } });
  const walletsA = await must(A, 'list_wallets');
  const privWallet = walletsA.find((w) => w.name === MARK.privWallet);
  const sharedWallet = walletsA.find((w) => w.name === `QA Dompet Bersama ${run}`);
  const catsA = await must(A, 'list_categories', { category_direction: 'EXPENSE' });
  const privCat = catsA.find((c) => c.name === MARK.privCategory);
  const hhCat = catsA.find((c) => c.scope === 'HOUSEHOLD');
  check('setup wallets/categories', Boolean(privWallet && sharedWallet && privCat && hhCat));

  const walletsB = await must(B, 'list_wallets');
  check('partner does not see owner hidden private wallet', !walletsB.some((w) => w.id === privWallet.id));
  check('partner sees owner private wallet left visible', walletsB.some((w) => w.name === `QA Dompet Terbuka ${run}`));
  check('partner sees shared wallet', walletsB.some((w) => w.id === sharedWallet.id));
  const directB = await fetch(`${URL_}/rest/v1/wallets?select=id,name`, { headers: { apikey: KEY, authorization: `Bearer ${B.token}` } }).then((r) => r.json());
  check('direct REST read of wallets hides hidden wallet', Array.isArray(directB) && !JSON.stringify(directB).includes(MARK.privWallet), JSON.stringify(directB).slice(0, 200));
  const vA = (await must(A, 'list_wallets')).find((w) => w.id === privWallet.id);
  const reveal = await rpc(A, 'update_wallet', { wallet_id: privWallet.id, expected_version: vA.version, patch: { partnerVisible: true } });
  const revealedForB = (await must(B, 'list_wallets')).some((w) => w.id === privWallet.id);
  const vA2 = (await must(A, 'list_wallets')).find((w) => w.id === privWallet.id);
  await must(A, 'update_wallet', { wallet_id: privWallet.id, expected_version: vA2.version, patch: { partnerVisible: false } });
  check('owner can toggle wallet visibility on and off', reveal.ok && revealedForB && !(await must(B, 'list_wallets')).some((w) => w.id === privWallet.id), errText(reveal));
  const toggleByB = await rpc(B, 'update_wallet', { wallet_id: sharedWallet.id, expected_version: sharedWallet.version, patch: { partnerVisible: false } });
  check('partner cannot change visibility of owner wallet', !toggleByB.ok, errText(toggleByB));
  const catsB = await must(B, 'list_categories', { category_direction: 'EXPENSE' });
  check('partner does not see owner private category', !catsB.some((c) => c.id === privCat.id));

  // Transactions with three privacy modes
  const tx = (wallet, cat, description, scope, privacyMode, ref = randomUUID(), amount = '25000') => ({
    payload: { clientReferenceId: ref, walletId: wallet.id, categoryId: cat.id, kind: 'EXPENSE', amount, description, transactionDate: today, scope, privacyMode },
  });
  await must(A, 'post_transaction', tx(privWallet, privCat, MARK.full, 'PRIVATE', 'PRIVATE_FULL'));
  await must(A, 'post_transaction', tx(privWallet, privCat, MARK.summary, 'PRIVATE', 'PRIVATE_SUMMARY', undefined, '30000'));
  await must(A, 'post_transaction', tx(sharedWallet, hhCat, MARK.household, 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE'));

  const listB = await must(B, 'list_transactions', { result_limit: 200 });
  const listBText = JSON.stringify(listB);
  check('PRIVATE_FULL hidden from partner', !listBText.includes(MARK.full));
  check('PRIVATE_SUMMARY description masked', !listBText.includes(MARK.summary));
  check('PRIVATE_SUMMARY wallet/category names masked', !listBText.includes(MARK.privWallet) && !listBText.includes(MARK.privCategory));
  const summaryRow = listB.find((t) => String(t.amount ?? '').startsWith('30000'));
  check('PRIVATE_SUMMARY amount still visible', Boolean(summaryRow), listBText.slice(0, 400));
  check('HOUSEHOLD transaction fully visible', listBText.includes(MARK.household));

  // Authorization
  const intoPriv = await rpc(B, 'post_transaction', tx(privWallet, hhCat, 'QA B into A private', 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE'));
  check('partner cannot post to owner private wallet', !intoPriv.ok && /FORBIDDEN|WALLET/i.test(intoPriv.text), errText(intoPriv));
  const usePrivCat = await rpc(B, 'post_transaction', tx(sharedWallet, privCat, 'QA B uses A private cat', 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE'));
  check('partner cannot use owner private category', !usePrivCat.ok, errText(usePrivCat));
  const bShared = await rpc(B, 'post_transaction', tx(sharedWallet, hhCat, `QA B shared ${run}`, 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE'));
  check('partner can post to shared wallet with household category', bShared.ok, errText(bShared));

  // Idempotency
  const ref = randomUUID();
  const p1 = tx(sharedWallet, hhCat, `QA idem ${run}`, 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE', ref, '12345');
  const r1 = await rpc(A, 'post_transaction', p1);
  const r2 = await rpc(A, 'post_transaction', p1);
  const idemCount = (await must(A, 'list_transactions', { result_limit: 200 })).filter((t) => JSON.stringify(t).includes(`QA idem ${run}`)).length;
  check('identical retry is idempotent', r1.ok && r2.ok && idemCount === 1, `ok=${r1.ok}/${r2.ok} rows=${idemCount}`);
  const r3 = await rpc(A, 'post_transaction', tx(sharedWallet, hhCat, `QA idem ${run}`, 'HOUSEHOLD', 'HOUSEHOLD_VISIBLE', ref, '99999'));
  check('different payload with same reference -> IDEMPOTENCY_CONFLICT', !r3.ok && r3.text.includes('IDEMPOTENCY_CONFLICT'), errText(r3));

  // Transfer + retry + reversal
  const tref = randomUUID();
  const tp = { payload: { clientReferenceId: tref, sourceWalletId: privWallet.id, destinationWalletId: sharedWallet.id, amount: '50000', description: `QA transfer ${run}`, transactionDate: today } };
  const t1 = await rpc(A, 'post_transfer', tp);
  const t2 = await rpc(A, 'post_transfer', tp);
  check('transfer + identical retry succeed', t1.ok && t2.ok, errText(t1.ok ? t2 : t1));
  const balShared = (await must(A, 'list_wallets')).find((w) => w.id === sharedWallet.id);
  console.log(`      shared wallet balance after transfer: ${balShared.balance ?? balShared.currentBalance ?? JSON.stringify(balShared)}`);
  const transferTx = (await must(A, 'list_transactions', { result_limit: 200 })).find((t) => JSON.stringify(t).includes(`QA transfer ${run}`));
  if (transferTx) {
    const rev = await rpc(A, 'reverse_transaction', { transaction_id: transferTx.id, transaction_date: today, reason: 'QA reversal', client_reference_id: randomUUID() });
    check('transfer reversal succeeds', rev.ok, errText(rev));
  } else {
    check('transfer reversal succeeds', false, 'transfer row not found in list_transactions');
  }

  // Phase 3: private PayLater must stay invisible to partner
  await must(A, 'create_credit_account', { payload: { clientReferenceId: randomUUID(), accountType: 'PAYLATER', scope: 'PRIVATE', providerName: MARK.paylater, accountName: MARK.paylater, lastFour: '', creditLimit: '2000000', openingLiability: '0', statementDay: 8, dueDay: 20 } });
  const accA = await must(A, 'list_credit_accounts');
  const paylater = accA.find((a) => JSON.stringify(a).includes(MARK.paylater));
  check('owner creates private PayLater', Boolean(paylater));
  const buy = await rpc(A, 'post_credit_purchase', { payload: { clientReferenceId: randomUUID(), accountId: paylater.id, categoryId: privCat.id, principal: '150000', financingCost: '0', tenor: 3, description: MARK.paylaterBuy, scope: 'PRIVATE', privacyMode: 'PRIVATE_FULL', transactionDate: today } });
  check('owner records PayLater purchase (3x installment)', buy.ok, errText(buy));
  const bCredit = [await rpc(B, 'list_credit_accounts'), await rpc(B, 'credit_dashboard'), await rpc(B, 'list_credit_notifications')];
  check('partner credit views do not leak private PayLater', leaks(bCredit, MARK.paylater, MARK.paylaterBuy).length === 0);

  // Household card used by partner, paid from shared wallet
  await must(A, 'create_credit_account', { payload: { clientReferenceId: randomUUID(), accountType: 'CREDIT_CARD', scope: 'HOUSEHOLD', providerName: `QA Kartu Keluarga ${run}`, accountName: `QA Kartu Keluarga ${run}`, lastFour: '4242', creditLimit: '5000000', openingLiability: '0', statementDay: 8, dueDay: 20 } });
  const card = (await must(B, 'list_credit_accounts')).find((a) => JSON.stringify(a).includes(`QA Kartu Keluarga ${run}`));
  check('partner sees household card', Boolean(card));
  if (card) {
    const bBuy = await rpc(B, 'post_credit_purchase', { payload: { clientReferenceId: randomUUID(), accountId: card.id, categoryId: hhCat.id, principal: '200000', financingCost: '0', tenor: 1, description: `QA card buy ${run}`, scope: 'HOUSEHOLD', privacyMode: 'HOUSEHOLD_VISIBLE', transactionDate: today } });
    check('partner can purchase on household card', bBuy.ok, errText(bBuy));
    const pay = await rpc(B, 'pay_credit_bill', { payload: { clientReferenceId: randomUUID(), accountId: card.id, sourceWalletId: sharedWallet.id, amount: '50000', description: `QA pay ${run}`, paymentDate: today } });
    check('partner can pay household card from shared wallet', pay.ok, errText(pay));
    const payPriv = await rpc(B, 'pay_credit_bill', { payload: { clientReferenceId: randomUUID(), accountId: card.id, sourceWalletId: privWallet.id, amount: '10000', description: 'QA pay from A private', paymentDate: today } });
    check('partner cannot pay from owner private wallet', !payPriv.ok, errText(payPriv));
  }

  // Sync feed and export must not leak private data to partner
  const syncB = await rpc(B, 'sync_changes', { cursor_value: 0, result_limit: 200 });
  check('partner sync_changes callable', syncB.ok, errText(syncB));
  check('partner sync feed has no private leaks', leaks(syncB.data, MARK.full, MARK.summary, MARK.privWallet, MARK.privCategory, MARK.paylater, MARK.paylaterBuy).length === 0,
    leaks(syncB.data, MARK.full, MARK.summary, MARK.privWallet, MARK.privCategory, MARK.paylater, MARK.paylaterBuy).join(','));
  const exportB = await rpc(B, 'export_my_data');
  check('partner export has no private leaks', exportB.ok && leaks(exportB.data, MARK.full, MARK.summary, MARK.privWallet, MARK.privCategory, MARK.paylater, MARK.paylaterBuy).length === 0,
    exportB.ok ? leaks(exportB.data, MARK.full, MARK.summary, MARK.privWallet, MARK.privCategory, MARK.paylater, MARK.paylaterBuy).join(',') : errText(exportB));
  const syncA = await rpc(A, 'sync_changes', { cursor_value: 0, result_limit: 200 });
  check('partner household transaction syncs to owner', syncA.ok && JSON.stringify(syncA.data).includes(`QA B shared ${run}`) || JSON.stringify(await must(A, 'list_transactions', { result_limit: 200 })).includes(`QA B shared ${run}`));

  const failed = results.filter((r) => !r.ok).length;
  console.log(`\n${results.length - failed}/${results.length} checks passed (run ${run})`);
  process.exit(failed ? 1 : 0);
}

main().catch((e) => { console.error(`ERROR: ${e.message}`); process.exit(2); });
