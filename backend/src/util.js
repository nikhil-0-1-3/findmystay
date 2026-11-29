const { admin, Timestamp, db, FV } = require('./firebase');

const CITIES = ['Delhi NCR', 'Mumbai', 'Bengaluru', 'Pune', 'Hyderabad', 'Chennai', 'Kolkata', 'Jaipur'];
const TYPES = ['PG', 'Hostel', 'Flat', 'Room'];
const GENDERS = ['Any', 'Boys', 'Girls'];
const FURNISHING = ['Furnished', 'Semi', 'Unfurnished'];

/** Firestore Timestamps -> ISO strings so documents can be sent as JSON. */
function ser(v) {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (Array.isArray(v)) return v.map(ser);
  if (v && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, ser(x)]));
  return v;
}
const doc = (d) => ({ id: d.id, ...ser(d.data()) });

const num = (v) => (v === '' || v == null || isNaN(Number(v)) ? null : Number(v));
const list = (v) => (Array.isArray(v) ? v : String(v || '').split(/[;|]/)).map((x) => String(x).trim()).filter(Boolean);

/** Validates + normalises a property payload coming from the admin website or a CSV row. */
function buildProperty(b, { isNew }) {
  const errors = [];
  const type = TYPES.includes(b.type) ? b.type : null;
  if (!type) errors.push(`type must be one of ${TYPES.join(', ')}`);
  if (!b.title || String(b.title).trim().length < 3) errors.push('title is required');
  if (!CITIES.includes(b.city)) errors.push(`city must be one of ${CITIES.join(', ')}`);
  const rent = num(b.rent);
  if (!rent || rent <= 0) errors.push('rent must be a positive number');
  if (errors.length) return { errors };

  const rooms = {};
  const r = b.rooms || {};
  const sources = {
    'Single Sharing': r['Single Sharing'] ?? b.single,
    'Double Sharing': r['Double Sharing'] ?? b.double,
    'Triple Sharing': r['Triple Sharing'] ?? b.triple,
  };
  for (const [k, v] of Object.entries(sources)) if (num(v)) rooms[k] = Math.round(num(v));

  const managed = b.managed === true || b.managed === 'true' || b.managed === 'TRUE' || b.managed === '1' || b.managed === 1 || (b.managed == null && ['PG', 'Hostel'].includes(type));
  const data = {
    title: String(b.title).trim(), type, city: b.city,
    locality: String(b.locality || '').trim(), address: String(b.address || '').trim(),
    description: String(b.description || '').trim(),
    rent: Math.round(rent), deposit: Math.round(num(b.deposit) || 0),
    gender: GENDERS.includes(b.gender) ? b.gender : 'Any',
    furnishing: FURNISHING.includes(b.furnishing) ? b.furnishing : 'Furnished',
    amenities: list(b.amenities), photos: list(b.photos ?? b.photoUrls), rooms,
    contactPhone: String(b.contactPhone || '').replace(/\D/g, ''),
    lat: num(b.lat), lng: num(b.lng), managed,
    verified: b.verified === true || b.verified === 'true' || b.verified === 'TRUE' || b.verified === '1' || (isNew && b.verified == null),
    active: b.active == null ? true : !(b.active === false || b.active === 'false' || b.active === 'FALSE' || b.active === '0'),
    availableFrom: b.availableFrom ? Timestamp.fromDate(new Date(b.availableFrom)) : null,
    ownerId: b.ownerId ? String(b.ownerId) : 'managed',
    ownerName: b.ownerName ? String(b.ownerName) : 'FindMyStay',
    updatedAt: FV.serverTimestamp(),
  };
  if (isNew) Object.assign(data, { rating: 0, reviewCount: 0, source: 'admin', createdAt: FV.serverTimestamp() });
  return { data };
}

/** Push notification to every registered device of a user. Never throws. */
async function push(uid, { title, body, type, refId = '' }) {
  if (!uid || uid === 'managed') return;
  try {
    const priv = db.collection('users').doc(uid).collection('private').doc('info');
    const tokens = (await priv.get()).get('fcmTokens') || [];
    if (!tokens.length) return;
    const res = await admin.messaging().sendEachForMulticast({
      tokens, notification: { title, body: String(body).slice(0, 200) }, data: { type, refId: String(refId) },
    });
    const dead = [];
    res.responses.forEach((r, i) => {
      const c = r.error && r.error.code;
      if (c === 'messaging/registration-token-not-registered' || c === 'messaging/invalid-registration-token') dead.push(tokens[i]);
    });
    if (dead.length) await priv.update({ fcmTokens: FV.arrayRemove(...dead) });
  } catch (e) {
    console.error('push failed', e.message);
  }
}

/** In-app notification (shown in the bell list) + push. Never throws. */
async function notify(uid, { title, body, type, refId = '' }) {
  if (!uid || uid === 'managed') return;
  try {
    await db.collection('users').doc(uid).collection('notifications').add({ title, body, type, refId, read: false, at: FV.serverTimestamp() });
  } catch (e) {
    console.error('notify failed', e.message);
  }
  await push(uid, { title, body, type, refId });
}

module.exports = { CITIES, TYPES, ser, doc, buildProperty, notify, push, num };
