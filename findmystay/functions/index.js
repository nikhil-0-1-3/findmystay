// Optional Cloud Functions; the Spark-only Firebase config does not deploy this file.
const { setGlobalOptions } = require('firebase-functions/v2');
const { onDocumentCreated, onDocumentUpdated, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const admin = require('firebase-admin');

admin.initializeApp();
setGlobalOptions({ region: 'asia-south1', maxInstances: 10 });
const db = admin.firestore();
const FV = admin.firestore.FieldValue;

/** Writes an in-app notification and sends a push to every device of the user. */
async function notify(uid, { title, body, type, refId = '' }) {
  await db.collection('users').doc(uid).collection('notifications').add({
    title, body, type, refId, read: false, at: FV.serverTimestamp(),
  });
  const priv = db.collection('users').doc(uid).collection('private').doc('info');
  const tokens = (await priv.get()).get('fcmTokens') || [];
  if (!tokens.length) return;
  const res = await admin.messaging().sendEachForMulticast({
    tokens, notification: { title, body }, data: { type, refId },
  });
  const dead = [];
  res.responses.forEach((r, i) => {
    const c = r.error && r.error.code;
    if (c === 'messaging/registration-token-not-registered' || c === 'messaging/invalid-registration-token') dead.push(tokens[i]);
  });
  if (dead.length) await priv.update({ fcmTokens: FV.arrayRemove(...dead) });
}

async function isBlocked(by, other) {
  return (await db.doc(`users/${by}/blocked/${other}`).get()).exists;
}

// New visit request -> tell the owner
exports.onVisitCreated = onDocumentCreated('visits/{id}', async (e) => {
  const v = e.data.data();
  if (await isBlocked(v.ownerId, v.seekerId)) return;
  await notify(v.ownerId, {
    title: 'New visit request',
    body: `${v.seekerName} wants to visit ${v.propertyTitle}`,
    type: 'visit', refId: e.params.id,
  });
});

// Visit accepted / declined / cancelled -> tell the other side
exports.onVisitUpdated = onDocumentUpdated('visits/{id}', async (e) => {
  const b = e.data.before.data(), a = e.data.after.data();
  if (b.status === a.status) return;
  if (a.status === 'cancelled') {
    return notify(a.ownerId, { title: 'Visit cancelled', body: `${a.seekerName} cancelled the visit to ${a.propertyTitle}`, type: 'visit', refId: e.params.id });
  }
  const word = a.status === 'confirmed' ? 'confirmed' : 'declined';
  return notify(a.seekerId, { title: `Visit ${word}`, body: `Your visit to ${a.propertyTitle} was ${word}`, type: 'visit', refId: e.params.id });
});

// Chat message -> push to the other participant (unless they blocked the sender)
exports.onMessageCreated = onDocumentCreated('chats/{chatId}/messages/{mid}', async (e) => {
  const m = e.data.data();
  if (m.type === 'visit') return; // covered by onVisitCreated
  const [a, b] = e.params.chatId.split('_');
  const to = m.from === a ? b : a;
  if (await isBlocked(to, m.from)) return;
  const sender = (await db.doc(`users/${m.from}`).get()).get('name') || 'Someone';
  await notify(to, {
    title: sender, body: m.type === 'image' ? '📷 Photo' : String(m.text).slice(0, 120),
    type: 'message', refId: e.params.chatId,
  });
});

// Mutual like -> create the match document and notify both people
exports.onLikeCreated = onDocumentCreated('likes/{id}', async (e) => {
  const l = e.data.data();
  if (l.type === 'pass') return;
  const back = await db.doc(`likes/${l.to}_${l.from}`).get();
  if (back.exists && back.get('type') !== 'pass') {
    const ids = [l.from, l.to].sort();
    await db.doc(`matches/${ids.join('_')}`).set({ users: ids, at: FV.serverTimestamp() });
    const names = await Promise.all(ids.map(async (id) => (await db.doc(`users/${id}`).get()).get('name') || 'Someone'));
    await notify(ids[0], { title: "It's a match! 🎉", body: `You and ${names[1]} liked each other`, type: 'match', refId: ids[1] });
    await notify(ids[1], { title: "It's a match! 🎉", body: `You and ${names[0]} liked each other`, type: 'match', refId: ids[0] });
  } else if (l.type === 'super') {
    await notify(l.to, { title: 'Someone super-liked you ⭐', body: 'Open Flatmates to see who', type: 'like' });
  }
});

// Review added / edited / removed -> recompute the rating aggregate on the property
exports.onReviewWritten = onDocumentWritten('properties/{pid}/reviews/{uid}', async (e) => {
  const ref = db.doc(`properties/${e.params.pid}`);
  if (!(await ref.get()).exists) return;
  const snap = await ref.collection('reviews').get();
  const n = snap.size;
  const avg = n ? snap.docs.reduce((s, d) => s + d.get('stars'), 0) / n : 0;
  await ref.update({ rating: avg, reviewCount: n });
  if (!e.data.before.exists && e.data.after.exists) {
    const p = (await ref.get()).data();
    await notify(p.ownerId, { title: 'New review', body: `${e.data.after.get('name')} rated ${p.title} ${e.data.after.get('stars')}★`, type: 'review', refId: e.params.pid });
  }
});

// Admin approves / rejects a verification request (caller needs the `admin` custom claim)
exports.reviewVerification = onCall(async (req) => {
  if (!req.auth || req.auth.token.admin !== true) throw new HttpsError('permission-denied', 'Admins only');
  const { propertyId, approve } = req.data || {};
  if (!propertyId) throw new HttpsError('invalid-argument', 'propertyId required');
  const pRef = db.doc(`properties/${propertyId}`);
  const p = await pRef.get();
  if (!p.exists) throw new HttpsError('not-found', 'Listing not found');
  await pRef.update({ verified: approve === true });
  await db.doc(`verificationRequests/${propertyId}`).set({ status: approve ? 'approved' : 'rejected', reviewedAt: FV.serverTimestamp() }, { merge: true });
  await notify(p.get('ownerId'), {
    title: approve ? 'Listing verified ✅' : 'Verification declined',
    body: approve ? `${p.get('title')} now shows the Verified badge` : `${p.get('title')} could not be verified. Check your photos and details.`,
    type: 'verification', refId: propertyId,
  });
  return { ok: true };
});
