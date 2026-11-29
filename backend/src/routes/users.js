const express = require('express');
const { db, auth, FV } = require('../firebase');
const { doc, notify } = require('../util');

const router = express.Router();

// GET /api/users?q=   (merges Firestore profiles with Auth accounts)
router.get('/users', async (req, res) => {
  const [snap, list] = await Promise.all([db.collection('users').limit(1000).get(), auth.listUsers(1000)]);
  const profiles = Object.fromEntries(snap.docs.map((d) => [d.id, doc(d)]));
  const q = String(req.query.q || '').toLowerCase();
  const out = list.users.map((u) => ({
    uid: u.uid, email: u.email || null, anonymous: u.providerData.length === 0, disabled: u.disabled,
    createdAt: u.metadata.creationTime, lastSignIn: u.metadata.lastSignInTime, emailVerified: u.emailVerified,
    admin: u.customClaims?.admin === true, ...profiles[u.uid], id: undefined,
  })).filter((u) => !u.anonymous && (!q || `${u.name || ''} ${u.email || ''}`.toLowerCase().includes(q)));
  res.json(out);
});

router.post('/users/:uid/verify', async (req, res) => {
  const verified = req.body.verified === true;
  await db.collection('users').doc(req.params.uid).set({ verified }, { merge: true });
  if (verified) await notify(req.params.uid, { title: 'Profile verified ✅', body: 'Your profile now shows the Verified badge', type: 'verification' });
  res.json({ ok: true });
});

router.post('/users/:uid/disable', async (req, res) => {
  const disabled = req.body.disabled === true;
  await auth.updateUser(req.params.uid, { disabled });
  if (disabled) await auth.revokeRefreshTokens(req.params.uid);
  res.json({ ok: true });
});

router.post('/users/:uid/admin', async (req, res) => {
  await auth.setCustomUserClaims(req.params.uid, { admin: req.body.admin === true });
  res.json({ ok: true });
});

// Delete account + everything they published
router.delete('/users/:uid', async (req, res) => {
  const uid = req.params.uid;
  if (uid === req.admin.uid) return res.status(400).json({ error: "You can't delete your own account here" });
  for (const col of ['properties', 'roommatePosts']) {
    const s = await db.collection(col).where('ownerId', '==', uid).get();
    for (const d of s.docs) await db.recursiveDelete(d.ref);
  }
  await db.recursiveDelete(db.collection('users').doc(uid));
  try { await auth.deleteUser(uid); } catch (_) { /* profile may exist without an auth account */ }
  res.json({ ok: true });
});

module.exports = router;
