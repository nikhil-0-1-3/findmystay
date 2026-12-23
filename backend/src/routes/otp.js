// Phone login via Message Central VerifyNow. The provider key stays on the server.
const express = require('express');
const { randomUUID } = require('node:crypto');
const { db, auth } = require('../firebase');

const router = express.Router();
const BASE = 'https://cpaas.messagecentral.com';
let token = null;

const fail = (status, message) => Object.assign(new Error(message), { statusCode: status });

async function provider(path, params, method = 'GET', retry = true) {
  const { MC_CUSTOMER_ID: customerId, MC_PASSWORD: password } = process.env;
  if (!customerId || !password) throw fail(503, 'SMS is not configured.');
  if (!token) {
    const q = new URLSearchParams({ customerId, key: Buffer.from(password).toString('base64'), scope: 'NEW' });
    const r = await fetch(`${BASE}/auth/v1/authentication/token?${q}`, { signal: AbortSignal.timeout(15000) });
    token = (await r.json().catch(() => ({}))).token;
    if (!token) throw fail(503, 'SMS service sign-in failed.');
  }
  const res = await fetch(`${BASE}${path}?${new URLSearchParams(params)}`, {
    method, headers: { authToken: token }, signal: AbortSignal.timeout(15000),
  });
  if (res.status === 401 && retry) { token = null; return provider(path, params, method, false); }
  const body = await res.json().catch(() => ({}));
  if (!res.ok) console.error('Message Central', path, res.status, body.message);
  return body.data || {};
}

// Basic per-IP limit; the per-number limit below is stored in Firestore.
const hits = new Map();
function limitIp(req) {
  const now = Date.now();
  const list = (hits.get(req.ip) || []).filter((t) => now - t < 3600000);
  if (list.length >= 30) throw fail(429, 'Too many attempts. Try again later.');
  hits.set(req.ip, [...list, now]);
}

function readPhone(body) {
  const phone = String(body?.phone || '');
  if (!/^[6-9]\d{9}$/.test(phone)) throw fail(400, 'Enter a valid 10-digit mobile number.');
  return phone;
}

router.post('/send', async (req, res) => {
  limitIp(req);
  const phone = readPhone(req.body);
  const ref = db.collection('otpRequests').doc(phone);
  const requestId = randomUUID();

  await db.runTransaction(async (t) => {
    const d = (await t.get(ref)).data() || {};
    const now = Date.now();
    if (now - (d.sentAt || 0) < 60000) throw fail(429, 'Wait a minute before asking for another OTP.');
    const sameHour = now - (d.windowStart || 0) < 3600000;
    if (sameHour && d.count >= 5) throw fail(429, 'Too many OTPs for this number. Try again in an hour.');
    t.set(ref, {
      requestId, sentAt: now, attempts: 0, verificationId: null,
      windowStart: sameHour ? d.windowStart : now, count: sameHour ? d.count + 1 : 1,
    });
  });

  const data = await provider('/verification/v3/send',
    { countryCode: '91', flowType: 'SMS', mobileNumber: phone, otpLength: '6' }, 'POST');
  if (!data.verificationId) throw fail(503, 'Could not send the OTP. Try again shortly.');
  await ref.update({ verificationId: String(data.verificationId) });
  res.json({ requestId });
});

router.post('/verify', async (req, res) => {
  limitIp(req);
  const phone = readPhone(req.body);
  const code = String(req.body.code || '');
  if (!/^\d{6}$/.test(code)) throw fail(400, 'Enter the 6-digit OTP.');
  const ref = db.collection('otpRequests').doc(phone);

  // The number comes from our own record, so an OTP can't be reused for another number.
  const verificationId = await db.runTransaction(async (t) => {
    const d = (await t.get(ref)).data();
    if (!d?.verificationId || d.requestId !== req.body.requestId || Date.now() - d.sentAt > 600000) {
      throw fail(400, 'This OTP expired. Request a new one.');
    }
    if (d.attempts >= 5) throw fail(429, 'Too many wrong tries. Request a new OTP.');
    t.update(ref, { attempts: d.attempts + 1 });
    return d.verificationId;
  });

  const data = await provider('/verification/v3/validateOtp', { verificationId, code });
  if (data.verificationStatus !== 'VERIFICATION_COMPLETED') throw fail(400, 'Wrong or expired OTP.');
  await ref.update({ verificationId: null });

  const phoneNumber = `+91${phone}`;
  let user;
  try {
    user = await auth.getUserByPhoneNumber(phoneNumber);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
    user = await auth.createUser({ phoneNumber });
  }
  res.json({ token: await auth.createCustomToken(user.uid, { phoneVerified: true }) });
});

module.exports = router;
