const express = require('express');
const { db, FV, Timestamp } = require('../firebase');
const { CITIES, ser, doc, notify } = require('../util');
const { ChatError, ensureChat, listMessages, markChatRead, createMessage } = require('../chat-service');

const router = express.Router();
const PROFILE_FIELDS = new Set([
  'name', 'photoUrl', 'role', 'occupation', 'area', 'city', 'moveIn', 'age',
  'budgetMin', 'budgetMax', 'interests', 'lookingForFlatmate', 'bio',
]);
const PROPERTY_TYPES = new Set(['Flat', 'Room']);
const GENDERS = new Set(['Any', 'Boys', 'Girls']);
const FURNISHING = new Set(['Furnished', 'Semi', 'Unfurnished']);

const badRequest = (message) => Object.assign(new Error(message), { statusCode: 400 });
const forbidden = (message = 'Access denied.') => Object.assign(new Error(message), { statusCode: 403 });
const notFound = (message = 'Not found.') => Object.assign(new Error(message), { statusCode: 404 });
const uidOf = (req) => req.user.uid;
const text = (value, max = 5000) => typeof value === 'string' ? value.trim().slice(0, max) : '';
const number = (value) => value == null || value === '' || !Number.isFinite(Number(value)) ? null : Number(value);
const stringList = (value, maxItems = 30, maxLength = 100) =>
  Array.isArray(value) ? value.slice(0, maxItems).map((item) => text(item, maxLength)).filter(Boolean) : [];
const parseTimestamp = (value) => {
  if (value == null || value === '') return null;
  const parsed = new Date(value);
  if (!Number.isFinite(parsed.getTime())) throw badRequest('Invalid date.');
  return Timestamp.fromDate(parsed);
};
const requireAdmin = (req, _res, next) => req.user.admin === true ? next() : next(forbidden('Admin access required.'));

function profileData(snapshot) {
  return snapshot.exists ? doc(snapshot) : null;
}

function publicProfile(snapshot) {
  const data = doc(snapshot);
  delete data.email;
  delete data.phone;
  delete data.fcmTokens;
  return data;
}

function propertyData(input, uid, ownerName, current = null) {
  const title = text(input.title, 100);
  const city = text(input.city, 40);
  const type = text(input.type, 20);
  const rent = number(input.rent);
  const deposit = number(input.deposit) ?? 0;
  const photos = stringList(input.photos, 8, 2048);
  if (title.length < 3) throw badRequest('Title must be at least 3 characters.');
  if (!PROPERTY_TYPES.has(type)) throw badRequest('Only Flat and Room listings can be submitted from the app.');
  if (!CITIES.includes(city)) throw badRequest('Choose a supported city.');
  if (rent == null || rent <= 0 || rent >= 1000000) throw badRequest('Rent must be between 1 and 999999.');
  if (deposit < 0 || deposit >= 1000000) throw badRequest('Deposit is invalid.');
  if (photos.length === 0) throw badRequest('Add at least one listing photo.');

  const rooms = {};
  if (input.rooms && typeof input.rooms === 'object' && !Array.isArray(input.rooms)) {
    for (const key of ['Single Sharing', 'Double Sharing', 'Triple Sharing']) {
      const count = number(input.rooms[key]);
      if (count != null && count > 0) rooms[key] = Math.round(count);
    }
  }
  const lat = number(input.lat);
  const lng = number(input.lng);
  if ((lat == null) !== (lng == null) || (lat != null && (lat < -90 || lat > 90 || lng < -180 || lng > 180))) {
    throw badRequest('Coordinates are invalid.');
  }

  return {
    title,
    type,
    city,
    ownerId: current?.ownerId || uid,
    ownerName: current?.ownerName || ownerName || 'User',
    gender: GENDERS.has(input.gender) ? input.gender : 'Any',
    furnishing: FURNISHING.has(input.furnishing) ? input.furnishing : 'Furnished',
    address: text(input.address, 500),
    locality: text(input.locality, 160),
    description: text(input.description, 5000),
    rent: Math.round(rent),
    deposit: Math.round(deposit),
    photos,
    amenities: stringList(input.amenities, 20, 80),
    rooms,
    verified: current?.verified === true,
    active: current?.active !== false,
    rating: number(current?.rating) ?? 0,
    reviewCount: Math.max(0, Math.round(number(current?.reviewCount) ?? 0)),
    managed: false,
    source: current?.source || 'user',
    contactPhone: text(input.contactPhone, 24).replace(/\D/g, ''),
    lat,
    lng,
    availableFrom: parseTimestamp(input.availableFrom),
    createdAt: current?.createdAt || FV.serverTimestamp(),
    updatedAt: FV.serverTimestamp(),
  };
}

async function getOwnedProperty(id, uid) {
  const ref = db.collection('properties').doc(id);
  const snapshot = await ref.get();
  if (!snapshot.exists) throw notFound('Listing not found.');
  if (snapshot.get('ownerId') !== uid || snapshot.get('managed') === true) throw forbidden('You do not own this listing.');
  return { ref, snapshot };
}

async function getOwnedPost(id, uid) {
  const ref = db.collection('roommatePosts').doc(id);
  const snapshot = await ref.get();
  if (!snapshot.exists) throw notFound('Post not found.');
  if (snapshot.get('ownerId') !== uid) throw forbidden('You do not own this post.');
  return { ref, snapshot };
}

// Account/profile
router.post('/profile/ensure', async (req, res) => {
  const uid = uidOf(req);
  const body = req.body || {};
  const ref = db.collection('users').doc(uid);
  const snapshot = await ref.get();
  if (!snapshot.exists) {
    await ref.set({
      name: text(body.name || req.user.name, 100),
      email: req.user.email || '',
      role: 'student',
      photoUrl: req.user.picture || '',
      verified: false,
      lookingForFlatmate: false,
      city: CITIES[0],
      interests: [],
      budgetMin: 0,
      budgetMax: 0,
      createdAt: FV.serverTimestamp(),
    });
  }
  res.json(profileData(await ref.get()));
});

router.get('/profile', async (req, res) => {
  res.json(profileData(await db.collection('users').doc(uidOf(req)).get()));
});

router.get('/users/:userId', async (req, res) => {
  const snapshot = await db.collection('users').doc(req.params.userId).get();
  if (!snapshot.exists) return res.json(null);
  return res.json(publicProfile(snapshot));
});

router.patch('/profile', async (req, res) => {
  const update = {};
  for (const [key, value] of Object.entries(req.body || {})) {
    if (!PROFILE_FIELDS.has(key)) continue;
    if (key === 'name' && text(value, 100).length < 1) throw badRequest('Name is required.');
    if (key === 'city' && !CITIES.includes(value)) throw badRequest('Choose a supported city.');
    if (key === 'age' || key === 'budgetMin' || key === 'budgetMax') {
      const parsed = number(value);
      if (parsed == null || parsed < 0 || parsed > 1000000) throw badRequest(`${key} is invalid.`);
      update[key] = Math.round(parsed);
    } else if (key === 'interests') {
      update[key] = stringList(value, 20, 60);
    } else if (key === 'lookingForFlatmate') {
      if (typeof value !== 'boolean') throw badRequest('lookingForFlatmate must be a boolean.');
      update[key] = value;
    } else {
      update[key] = text(value, key === 'bio' ? 2000 : 500);
    }
  }
  if (!Object.keys(update).length) throw badRequest('No profile fields to update.');
  update.email = req.user.email || '';
  await db.collection('users').doc(uidOf(req)).set(update, { merge: true });
  res.json({ ok: true });
});

router.get('/private', async (req, res) => {
  const snapshot = await db.collection('users').doc(uidOf(req)).collection('private').doc('info').get();
  res.json(snapshot.exists ? ser(snapshot.data()) : {});
});

router.patch('/private', async (req, res) => {
  if (typeof req.body.phone !== 'string' || req.body.phone.length > 32) throw badRequest('Phone number is invalid.');
  await db.collection('users').doc(uidOf(req)).collection('private').doc('info').set({ phone: text(req.body.phone, 32) }, { merge: true });
  res.json({ ok: true });
});

router.put('/fcm-token', async (req, res) => {
  const token = text(req.body.token, 4096);
  if (!token) throw badRequest('FCM token is required.');
  const ref = db.collection('users').doc(uidOf(req)).collection('private').doc('info');
  await ref.set({ fcmTokens: req.body.enabled === false ? FV.arrayRemove(token) : FV.arrayUnion(token) }, { merge: true });
  res.json({ ok: true });
});

router.delete('/account-data', async (req, res) => {
  const uid = uidOf(req);
  for (const collection of ['properties', 'roommatePosts']) {
    const snapshot = await db.collection(collection).where('ownerId', '==', uid).get();
    for (const item of snapshot.docs) await db.recursiveDelete(item.ref);
  }
  await db.recursiveDelete(db.collection('users').doc(uid));
  res.json({ ok: true });
});

// Blocked users and reports
router.get('/blocked', async (req, res) => {
  const snapshot = await db.collection('users').doc(uidOf(req)).collection('blocked').get();
  res.json(snapshot.docs.map((item) => item.id));
});

router.put('/blocked/:otherUid', async (req, res) => {
  const uid = uidOf(req);
  if (!req.params.otherUid || req.params.otherUid === uid) throw badRequest('Cannot block this account.');
  await db.collection('users').doc(uid).collection('blocked').doc(req.params.otherUid).set({ at: FV.serverTimestamp() });
  res.json({ ok: true });
});

router.delete('/blocked/:otherUid', async (req, res) => {
  await db.collection('users').doc(uidOf(req)).collection('blocked').doc(req.params.otherUid).delete();
  res.json({ ok: true });
});

router.post('/reports', async (req, res) => {
  const type = text(req.body.type, 40);
  const targetId = text(req.body.targetId, 180);
  const reason = text(req.body.reason, 300);
  if (!type || !targetId || !reason) throw badRequest('Report type, target, and reason are required.');
  const ref = await db.collection('reports').add({
    type, targetId, reason, details: text(req.body.details, 2000), by: uidOf(req),
    status: 'open', at: FV.serverTimestamp(),
  });
  res.status(201).json({ id: ref.id });
});

// Properties and reviews
router.get('/properties', async (req, res) => {
  const limit = Math.max(1, Math.min(Number(req.query.limit) || 40, 100));
  let query = db.collection('properties').where('active', '==', true);
  if (typeof req.query.city === 'string' && req.query.city) query = query.where('city', '==', req.query.city);
  const snapshot = await query.orderBy('createdAt', 'desc').limit(limit).get();
  res.json(snapshot.docs.map(doc));
});

router.get('/my/properties', async (req, res) => {
  const snapshot = await db.collection('properties').where('ownerId', '==', uidOf(req)).get();
  res.json(snapshot.docs.map(doc));
});

router.get('/properties/:propertyId', async (req, res) => {
  const snapshot = await db.collection('properties').doc(req.params.propertyId).get();
  if (!snapshot.exists) return res.json(null);
  if (snapshot.get('active') === false && snapshot.get('ownerId') !== uidOf(req) && req.user.admin !== true) {
    throw notFound('Listing not found.');
  }
  res.json(doc(snapshot));
});

router.post('/properties', async (req, res) => {
  if (req.user.email_verified !== true && !req.user.phone_number && !req.user.phoneVerified) throw forbidden('Verify your email before publishing a listing.');
  const owner = await db.collection('users').doc(uidOf(req)).get();
  const data = propertyData(req.body, uidOf(req), owner.get('name') || req.user.name);
  const ref = await db.collection('properties').add(data);
  res.status(201).json({ id: ref.id });
});

router.put('/properties/:propertyId', async (req, res) => {
  const { ref, snapshot } = await getOwnedProperty(req.params.propertyId, uidOf(req));
  const data = propertyData(req.body, uidOf(req), snapshot.get('ownerName'), snapshot.data());
  await ref.update(data);
  res.json({ ok: true });
});

router.patch('/properties/:propertyId/active', async (req, res) => {
  if (typeof req.body.active !== 'boolean') throw badRequest('active must be a boolean.');
  const { ref } = await getOwnedProperty(req.params.propertyId, uidOf(req));
  await ref.update({ active: req.body.active, updatedAt: FV.serverTimestamp() });
  res.json({ ok: true });
});

router.delete('/properties/:propertyId', async (req, res) => {
  const { ref } = await getOwnedProperty(req.params.propertyId, uidOf(req));
  await db.recursiveDelete(ref);
  res.json({ ok: true });
});

router.get('/properties/:propertyId/reviews', async (req, res) => {
  const snapshot = await db.collection('properties').doc(req.params.propertyId)
      .collection('reviews').orderBy('at', 'desc').limit(20).get();
  res.json(snapshot.docs.map(doc));
});

router.put('/properties/:propertyId/review', async (req, res) => {
  const property = await db.collection('properties').doc(req.params.propertyId).get();
  if (!property.exists) throw notFound('Listing not found.');
  if (property.get('ownerId') === uidOf(req)) throw forbidden('You cannot review your own listing.');
  const stars = Number(req.body.stars);
  if (!Number.isInteger(stars) || stars < 1 || stars > 5) throw badRequest('Rating must be between 1 and 5 stars.');
  const profile = await db.collection('users').doc(uidOf(req)).get();
  await property.ref.collection('reviews').doc(uidOf(req)).set({
    stars,
    text: text(req.body.text, 2000),
    name: text(profile.get('name'), 100) || req.user.name || 'User',
    at: FV.serverTimestamp(),
  });
  // Recompute the rating aggregate (previously done by a Cloud Function that is no longer deployed)
  const reviews = await property.ref.collection('reviews').get();
  const count = reviews.size;
  const average = count ? reviews.docs.reduce((sum, item) => sum + Number(item.get('stars') || 0), 0) / count : 0;
  await property.ref.update({ rating: average, reviewCount: count });
  await notify(property.get('ownerId'), {
    title: 'New review', body: `${text(profile.get('name'), 60) || 'Someone'} rated ${property.get('title') || 'your listing'} ${stars}★`,
    type: 'review', refId: property.id,
  });
  res.json({ ok: true });
});

router.post('/properties/:propertyId/verification', async (req, res) => {
  const { snapshot } = await getOwnedProperty(req.params.propertyId, uidOf(req));
  await db.collection('verificationRequests').doc(req.params.propertyId).set({
    ownerId: uidOf(req), title: snapshot.get('title') || '', status: 'pending', at: FV.serverTimestamp(),
  });
  res.json({ ok: true });
});

router.get('/properties/:propertyId/verification', async (req, res) => {
  const snapshot = await db.collection('verificationRequests').doc(req.params.propertyId).get();
  if (snapshot.exists && snapshot.get('ownerId') !== uidOf(req) && req.user.admin !== true) throw forbidden();
  res.json(snapshot.exists ? doc(snapshot) : { id: req.params.propertyId, exists: false });
});

router.get('/admin/verifications', requireAdmin, async (_req, res) => {
  const snapshot = await db.collection('verificationRequests').where('status', '==', 'pending').get();
  res.json(snapshot.docs.map(doc));
});

router.post('/admin/verifications/:propertyId', requireAdmin, async (req, res) => {
  if (typeof req.body.approve !== 'boolean') throw badRequest('approve must be a boolean.');
  const pid = req.params.propertyId;
  const propertyRef = db.collection('properties').doc(pid);
  const requestRef = db.collection('verificationRequests').doc(pid);
  await db.runTransaction(async (transaction) => {
    const [property, request] = await Promise.all([transaction.get(propertyRef), transaction.get(requestRef)]);
    if (!property.exists || !request.exists) throw notFound('Verification request or listing no longer exists.');
    if (request.get('status') !== 'pending') throw badRequest('This request has already been reviewed.');
    const ownerId = property.get('ownerId');
    transaction.update(propertyRef, { verified: req.body.approve, updatedAt: FV.serverTimestamp() });
    transaction.update(requestRef, {
      status: req.body.approve ? 'approved' : 'rejected',
      reviewedAt: FV.serverTimestamp(),
    });
    if (ownerId && ownerId !== 'managed') {
      const notificationRef = db.collection('users').doc(ownerId).collection('notifications').doc();
      transaction.set(notificationRef, {
        title: req.body.approve ? 'Listing verified ✅' : 'Verification declined',
        body: req.body.approve ? `${property.get('title') || 'Your listing'} is now verified.` : 'Your listing could not be verified. Check its photos and details.',
        type: 'verification', refId: pid, read: false, at: FV.serverTimestamp(),
      });
    }
  });
  res.json({ ok: true });
});

// Saved listings and notifications
router.get('/saved', async (req, res) => {
  const snapshot = await db.collection('users').doc(uidOf(req)).collection('saved').orderBy('savedAt', 'desc').get();
  res.json(snapshot.docs.map(doc));
});

router.get('/saved/:propertyId', async (req, res) => {
  const snapshot = await db.collection('users').doc(uidOf(req)).collection('saved').doc(req.params.propertyId).get();
  res.json(snapshot.exists ? { ...doc(snapshot), exists: true } : { id: req.params.propertyId, exists: false });
});

router.put('/saved/:propertyId', async (req, res) => {
  const property = await db.collection('properties').doc(req.params.propertyId).get();
  if (!property.exists) throw notFound('Listing not found.');
  const data = property.data();
  await db.collection('users').doc(uidOf(req)).collection('saved').doc(req.params.propertyId).set({
    title: data.title || '', rent: data.rent || 0, locality: data.locality || '',
    photo: Array.isArray(data.photos) ? data.photos[0] || '' : '', savedAt: FV.serverTimestamp(),
  });
  res.json({ ok: true });
});

router.delete('/saved/:propertyId', async (req, res) => {
  await db.collection('users').doc(uidOf(req)).collection('saved').doc(req.params.propertyId).delete();
  res.json({ ok: true });
});

router.get('/notifications', async (req, res) => {
  const snapshot = await db.collection('users').doc(uidOf(req)).collection('notifications')
      .orderBy('at', 'desc').limit(50).get();
  res.json(snapshot.docs.map(doc));
});

router.get('/notifications/unread-count', async (req, res) => {
  const count = await db.collection('users').doc(uidOf(req)).collection('notifications')
      .where('read', '==', false).count().get();
  res.json({ count: count.data().count });
});

router.post('/notifications/mark-read', async (req, res) => {
  const notifications = db.collection('users').doc(uidOf(req)).collection('notifications');
  let snapshot;
  do {
    snapshot = await notifications.where('read', '==', false).limit(450).get();
    if (snapshot.empty) break;
    const batch = db.batch();
    for (const item of snapshot.docs) batch.update(item.ref, { read: true });
    await batch.commit();
  } while (!snapshot.empty);
  res.json({ ok: true });
});

// Chat history is served over HTTP; live messages are sent over Socket.IO.
router.post('/chats/open', async (req, res) => {
  const chatId = await ensureChat(uidOf(req), req.body.otherUid, req.body.propertyId || 'direct', req.body.title || '');
  res.json({ id: chatId });
});

router.get('/chats', async (req, res) => {
  const snapshot = await db.collection('chats').where('participants', 'array-contains', uidOf(req)).get();
  const chats = snapshot.docs.map(doc).filter((chat) => typeof chat.lastMessage === 'string' && chat.lastMessage !== '')
      .sort((a, b) => String(b.lastTime || '').localeCompare(String(a.lastTime || '')));
  res.json(chats);
});

router.get('/chats/:chatId/messages', async (req, res) => {
  res.json(await listMessages(req.params.chatId, uidOf(req)));
});

// HTTP fallback for sending when the websocket is unavailable (e.g. Render cold start)
router.post('/chats/:chatId/messages', async (req, res) => {
  const message = await createMessage(uidOf(req), req.params.chatId, req.body || {});
  req.app.get('io').to(`chat:${req.params.chatId}`).emit('chat:message', { chatId: req.params.chatId, message });
  res.status(201).json(message);
});

router.patch('/chats/:chatId/read', async (req, res) => {
  await markChatRead(req.params.chatId, uidOf(req));
  res.json({ ok: true });
});

// Roommate posts
router.get('/posts', async (req, res) => {
  const city = text(req.query.city, 40);
  if (!CITIES.includes(city)) throw badRequest('Choose a supported city.');
  const snapshot = await db.collection('roommatePosts').where('city', '==', city)
      .where('active', '==', true).orderBy('createdAt', 'desc').limit(100).get();
  res.json(snapshot.docs.map(doc));
});

router.get('/my/posts', async (req, res) => {
  const snapshot = await db.collection('roommatePosts').where('ownerId', '==', uidOf(req)).get();
  res.json(snapshot.docs.map(doc));
});

router.post('/posts', async (req, res) => {
  if (req.user.email_verified !== true && !req.user.phone_number && !req.user.phoneVerified) throw forbidden('Verify your email before publishing a post.');
  const kind = text(req.body.kind, 20);
  const title = text(req.body.title, 100);
  const city = text(req.body.city, 40);
  const rent = number(req.body.rent);
  const roomPhotos = stringList(req.body.roomPhotos, 6, 2048);
  const selfPhotos = stringList(req.body.selfPhotos, 4, 2048);
  if (!['have_room', 'need_room'].includes(kind)) throw badRequest('Post type is invalid.');
  if (title.length < 3 || !CITIES.includes(city) || rent == null || rent < 0 || rent > 1000000) {
    throw badRequest('Title, city, or rent is invalid.');
  }
  if ((kind === 'have_room' && roomPhotos.length === 0) || (kind === 'need_room' && selfPhotos.length === 0)) {
    throw badRequest('Add the required post photo.');
  }
  const profile = await db.collection('users').doc(uidOf(req)).get();
  const lat = number(req.body.lat);
  const lng = number(req.body.lng);
  if ((lat == null) !== (lng == null) || (lat != null && (lat < -90 || lat > 90 || lng < -180 || lng > 180))) {
    throw badRequest('Coordinates are invalid.');
  }
  const ref = await db.collection('roommatePosts').add({
    kind, title, description: text(req.body.description, 3000), city,
    locality: text(req.body.locality, 160), address: text(req.body.address, 500),
    gender: ['Any', 'Male', 'Female'].includes(req.body.gender) ? req.body.gender : 'Any',
    occupation: ['Any', 'Student', 'Professional'].includes(req.body.occupation) ? req.body.occupation : 'Any',
    rent: Math.round(rent), roomPhotos, selfPhotos, lat, lng,
    moveIn: parseTimestamp(req.body.moveIn),
    ownerId: uidOf(req), ownerName: text(profile.get('name'), 100) || req.user.name || 'User',
    ownerPhoto: text(profile.get('photoUrl'), 2048), active: true, createdAt: FV.serverTimestamp(),
  });
  res.status(201).json({ id: ref.id });
});

router.patch('/posts/:postId/active', async (req, res) => {
  if (typeof req.body.active !== 'boolean') throw badRequest('active must be a boolean.');
  const { ref } = await getOwnedPost(req.params.postId, uidOf(req));
  await ref.update({ active: req.body.active });
  res.json({ ok: true });
});

router.delete('/posts/:postId', async (req, res) => {
  const { ref } = await getOwnedPost(req.params.postId, uidOf(req));
  await ref.delete();
  res.json({ ok: true });
});

// Enquiries and visits
router.post('/enquiries', async (req, res) => {
  const property = await db.collection('properties').doc(text(req.body.propertyId, 180)).get();
  if (!property.exists || !(property.get('managed') === true || ['PG', 'Hostel'].includes(property.get('type')))) throw notFound('Managed listing not found.');
  const profile = await db.collection('users').doc(uidOf(req)).get();
  const ref = await db.collection('enquiries').add({
    propertyId: property.id, propertyTitle: property.get('title') || '',
    userId: uidOf(req), userName: text(profile.get('name'), 100) || req.user.name || 'User',
    phone: text(req.body.phone, 32), message: text(req.body.message, 2000),
    status: 'new', at: FV.serverTimestamp(),
  });
  res.status(201).json({ id: ref.id });
});

router.post('/visits', async (req, res) => {
  const propertyId = text(req.body.propertyId, 180);
  const when = parseTimestamp(req.body.when);
  if (!when || when.toDate() <= new Date()) throw badRequest('Visit time must be in the future.');
  const property = await db.collection('properties').doc(propertyId).get();
  if (!property.exists || property.get('active') === false) throw notFound('Listing not available.');
  const ownerId = property.get('ownerId');
  if (!ownerId || ownerId === uidOf(req)) throw badRequest('You cannot book a visit for this listing.');
  const profile = await db.collection('users').doc(uidOf(req)).get();
  const visitRef = db.collection('visits').doc();
  const chatId = await ensureChat(uidOf(req), ownerId, propertyId, property.get('title') || '');
  await visitRef.set({
    propertyId, propertyTitle: property.get('title') || '', ownerId, seekerId: uidOf(req),
    seekerName: text(profile.get('name'), 100) || req.user.name || 'User',
    when, status: 'pending', createdAt: FV.serverTimestamp(),
  });
  const message = await createVisitMessage(uidOf(req), chatId, visitRef.id);
  req.app.get('io').to(`chat:${chatId}`).emit('chat:message', { chatId, message });
  await notify(ownerId, {
    title: 'New visit request', body: `${text(profile.get('name'), 60) || 'Someone'} wants to visit ${property.get('title') || 'your listing'}`,
    type: 'visit', refId: visitRef.id,
  });
  res.status(201).json({ id: chatId });
});

async function createVisitMessage(uid, chatId, visitId) {
  return createMessage(uid, chatId, { type: 'visit', text: 'Visit requested', extra: { visitId } });
}

router.get('/visits', async (req, res) => {
  const role = req.query.role === 'owner' ? 'ownerId' : 'seekerId';
  const snapshot = await db.collection('visits').where(role, '==', uidOf(req)).get();
  const visits = snapshot.docs.map(doc).sort((a, b) => String(b.when || '').localeCompare(String(a.when || '')));
  res.json(visits);
});

router.get('/visits/:visitId', async (req, res) => {
  const snapshot = await db.collection('visits').doc(req.params.visitId).get();
  if (!snapshot.exists) return res.json(null);
  if (![snapshot.get('seekerId'), snapshot.get('ownerId')].includes(uidOf(req))) throw forbidden();
  res.json(doc(snapshot));
});

router.patch('/visits/:visitId', async (req, res) => {
  const status = text(req.body.status, 20);
  if (!['confirmed', 'declined', 'cancelled'].includes(status)) throw badRequest('Visit status is invalid.');
  const ref = db.collection('visits').doc(req.params.visitId);
  const snapshot = await ref.get();
  if (!snapshot.exists) throw notFound('Visit not found.');
  const uid = uidOf(req);
  const isOwner = snapshot.get('ownerId') === uid;
  const isSeeker = snapshot.get('seekerId') === uid;
  if ((status === 'cancelled' && !isSeeker) || (status !== 'cancelled' && !isOwner)) throw forbidden();
  if (status === 'cancelled' && !['pending', 'confirmed'].includes(snapshot.get('status'))) throw badRequest('This visit can no longer be cancelled.');
  if (status !== 'cancelled' && snapshot.get('status') !== 'pending') throw badRequest('This visit has already been reviewed.');
  await ref.update({ status });
  const title = snapshot.get('propertyTitle') || 'your visit';
  if (status === 'cancelled') {
    await notify(snapshot.get('ownerId'), { title: 'Visit cancelled', body: `${snapshot.get('seekerName') || 'A visitor'} cancelled the visit to ${title}`, type: 'visit', refId: snapshot.id });
  } else {
    await notify(snapshot.get('seekerId'), { title: `Visit ${status}`, body: `Your visit to ${title} was ${status}`, type: 'visit', refId: snapshot.id });
  }
  res.json({ ok: true });
});

// Flatmate discovery
router.get('/flatmates/candidates', async (req, res) => {
  const city = text(req.query.city, 40);
  if (!CITIES.includes(city)) throw badRequest('Choose a supported city.');
  const uid = uidOf(req);
  const [liked, profiles, blocked] = await Promise.all([
    db.collection('likes').where('from', '==', uid).get(),
    db.collection('users').where('lookingForFlatmate', '==', true).where('city', '==', city).limit(100).get(),
    db.collection('users').doc(uid).collection('blocked').get(),
  ]);
  const done = new Set(liked.docs.map((item) => item.get('to')));
  const blockedIds = new Set(blocked.docs.map((item) => item.id));
  res.json(profiles.docs
      .filter((item) => item.id !== uid && !done.has(item.id) && !blockedIds.has(item.id))
      .slice(0, 50)
      .map(publicProfile));
});

router.post('/flatmates/swipes', async (req, res) => {
  const uid = uidOf(req);
  const other = text(req.body.otherUid, 180);
  const type = text(req.body.type, 20);
  if (!other || other === uid || !['like', 'super', 'pass'].includes(type)) throw badRequest('Swipe is invalid.');
  const blocked = await Promise.all([
    db.collection('users').doc(uid).collection('blocked').doc(other).get(),
    db.collection('users').doc(other).collection('blocked').doc(uid).get(),
  ]);
  if (blocked.some((item) => item.exists)) throw forbidden('This profile is unavailable.');
  await db.collection('likes').doc(`${uid}_${other}`).set({ from: uid, to: other, type, at: FV.serverTimestamp() });
  if (type === 'pass') return res.json({ matched: false });
  const reverse = await db.collection('likes').doc(`${other}_${uid}`).get();
  const matched = reverse.exists && reverse.get('type') !== 'pass';
  if (matched) {
    const [mine, theirs] = await Promise.all([db.collection('users').doc(uid).get(), db.collection('users').doc(other).get()]);
    await notify(uid, { title: "It's a match! 🎉", body: `You and ${theirs.get('name') || 'someone'} liked each other`, type: 'match', refId: other });
    await notify(other, { title: "It's a match! 🎉", body: `You and ${mine.get('name') || 'someone'} liked each other`, type: 'match', refId: uid });
  } else if (type === 'super') {
    await notify(other, { title: 'Someone super-liked you ⭐', body: 'Open Roommates to see who', type: 'like' });
  }
  res.json({ matched });
});

router.get('/flatmates/matches', async (req, res) => {
  const uid = uidOf(req);
  const [outgoing, incoming] = await Promise.all([
    db.collection('likes').where('from', '==', uid).get(),
    db.collection('likes').where('to', '==', uid).get(),
  ]);
  const outgoingTypes = new Map(outgoing.docs.map((item) => [item.get('to'), item.get('type')]));
  res.json(incoming.docs
      .filter((item) => item.get('type') !== 'pass' && ['like', 'super'].includes(outgoingTypes.get(item.get('from'))))
      .map((item) => item.get('from')));
});

module.exports = router;
