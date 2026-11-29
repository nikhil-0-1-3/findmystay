const express = require('express');
const { db, FV, Timestamp } = require('../firebase');
const { doc, notify } = require('../util');

const router = express.Router();
const latest = async (col, field = 'at', limit = 300) => (await db.collection(col).orderBy(field, 'desc').limit(limit).get()).docs.map(doc);

// ---- dashboard
router.get('/stats', async (_req, res) => {
  const count = async (q) => (await q.count().get()).data().count;
  const P = db.collection('properties');
  const [users, props, pg, hostel, flat, room, verified, posts, pendingVer, newEnq, openReports, visits] = await Promise.all([
    count(db.collection('users')), count(P),
    count(P.where('type', '==', 'PG')), count(P.where('type', '==', 'Hostel')),
    count(P.where('type', '==', 'Flat')), count(P.where('type', '==', 'Room')),
    count(P.where('verified', '==', true)), count(db.collection('roommatePosts')),
    count(db.collection('verificationRequests').where('status', '==', 'pending')),
    count(db.collection('enquiries').where('status', '==', 'new')),
    count(db.collection('reports').where('status', '==', 'open')),
    count(db.collection('visits')),
  ]);
  res.json({ users, props, pg, hostel, flat, room, verified, posts, pendingVer, newEnq, openReports, visits });
});

// ---- roommate posts
router.get('/posts', async (_req, res) => res.json(await latest('roommatePosts', 'createdAt')));
router.patch('/posts/:id', async (req, res) => {
  await db.collection('roommatePosts').doc(req.params.id).update({ active: req.body.active === true });
  res.json({ ok: true });
});
router.delete('/posts/:id', async (req, res) => { await db.collection('roommatePosts').doc(req.params.id).delete(); res.json({ ok: true }); });

// ---- listing verification requests (flats/rooms submitted from the app)
router.get('/verifications', async (_req, res) => {
  const s = await db.collection('verificationRequests').where('status', '==', 'pending').get();
  res.json(s.docs.map(doc));
});
router.post('/verifications/:pid', async (req, res) => {
  const approve = req.body.approve === true;
  const pRef = db.collection('properties').doc(req.params.pid);
  const p = await pRef.get();
  if (!p.exists) return res.status(404).json({ error: 'Listing not found' });
  await pRef.update({ verified: approve });
  await db.collection('verificationRequests').doc(req.params.pid).set({ status: approve ? 'approved' : 'rejected', reviewedAt: FV.serverTimestamp() }, { merge: true });
  await notify(p.get('ownerId'), {
    title: approve ? 'Listing verified ✅' : 'Verification declined',
    body: approve ? `${p.get('title')} now shows the Verified badge` : `${p.get('title')} could not be verified. Check your photos and details.`,
    type: 'verification', refId: req.params.pid,
  });
  res.json({ ok: true });
});

// ---- enquiries on PG / hostel listings
router.get('/enquiries', async (_req, res) => res.json(await latest('enquiries')));
router.patch('/enquiries/:id', async (req, res) => {
  if (!['new', 'contacted', 'closed'].includes(req.body.status)) return res.status(400).json({ error: 'bad status' });
  await db.collection('enquiries').doc(req.params.id).update({ status: req.body.status });
  res.json({ ok: true });
});

// ---- reports from users
router.get('/reports', async (_req, res) => res.json((await latest('reports')).map((r) => ({ ...r, status: r.status || 'open' }))));
router.patch('/reports/:id', async (req, res) => {
  await db.collection('reports').doc(req.params.id).update({ status: req.body.status === 'resolved' ? 'resolved' : 'open' });
  res.json({ ok: true });
});

// ---- visits (read-only overview)
router.get('/visits', async (_req, res) => res.json(await latest('visits', 'createdAt')));

module.exports = router;
