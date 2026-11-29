const express = require('express');
const multer = require('multer');
const { parse } = require('csv-parse/sync');
const { db } = require('../firebase');
const { isSupportedImage, uploadImage } = require('../cloudinary');
const { doc, buildProperty } = require('../util');

const router = express.Router();
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 8 * 1024 * 1024 } });

// GET /api/properties?type=&city=&q=&managed=&limit=
router.get('/properties', async (req, res) => {
  const limit = Math.min(Number(req.query.limit) || 300, 1000);
  const snap = await db.collection('properties').orderBy('createdAt', 'desc').limit(limit).get();
  const { type, city, q, managed, verified } = req.query;
  const s = String(q || '').toLowerCase();
  const out = snap.docs.map(doc).filter((p) =>
    (!type || p.type === type) && (!city || p.city === city) &&
    (managed == null || String(p.managed === true) === managed) &&
    (verified == null || String(p.verified === true) === verified) &&
    (!s || `${p.title} ${p.locality} ${p.address}`.toLowerCase().includes(s)));
  res.json(out);
});

router.get('/properties/:id', async (req, res) => {
  const d = await db.collection('properties').doc(req.params.id).get();
  if (!d.exists) return res.status(404).json({ error: 'Not found' });
  res.json(doc(d));
});

router.post('/properties', async (req, res) => {
  const { data, errors } = buildProperty(req.body, { isNew: true });
  if (errors) return res.status(400).json({ error: errors.join('; ') });
  const ref = await db.collection('properties').add(data);
  res.status(201).json({ id: ref.id });
});

router.put('/properties/:id', async (req, res) => {
  const ref = db.collection('properties').doc(req.params.id);
  const cur = await ref.get();
  if (!cur.exists) return res.status(404).json({ error: 'Not found' });
  const { data, errors } = buildProperty({ ...cur.data(), ...req.body, availableFrom: req.body.availableFrom ?? cur.data().availableFrom?.toDate?.() }, { isNew: false });
  if (errors) return res.status(400).json({ error: errors.join('; ') });
  delete data.ownerName; // keep existing owner unless provided explicitly
  if (req.body.ownerName) data.ownerName = req.body.ownerName;
  await ref.update(data);
  res.json({ ok: true });
});

// quick toggles: { active?: bool, verified?: bool }
router.patch('/properties/:id', async (req, res) => {
  const upd = {};
  if (typeof req.body.active === 'boolean') upd.active = req.body.active;
  if (typeof req.body.verified === 'boolean') upd.verified = req.body.verified;
  if (!Object.keys(upd).length) return res.status(400).json({ error: 'Nothing to update' });
  await db.collection('properties').doc(req.params.id).update(upd);
  res.json({ ok: true });
});

router.delete('/properties/:id', async (req, res) => {
  await db.recursiveDelete(db.collection('properties').doc(req.params.id)); // also removes reviews
  res.json({ ok: true });
});

// POST /api/upload (multipart field "file") -> { url }
router.post('/upload', upload.single('file'), async (req, res) => {
  if (!req.file || !isSupportedImage(req.file.buffer)) {
    return res.status(400).json({ error: 'Send a supported image in field "file"' });
  }
  const result = await uploadImage(req.file.buffer, {
    folder: 'findmystay/properties/admin',
  });
  res.json({ url: result.secure_url });
});

// GET /api/geocode?q=address  (OpenStreetMap Nominatim, no API key needed)
router.get('/geocode', async (req, res) => {
  const q = String(req.query.q || '');
  if (!q) return res.status(400).json({ error: 'q required' });
  const r = await fetch(`https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=in&q=${encodeURIComponent(q)}`, { headers: { 'User-Agent': 'FindMyStayAdmin/1.0' } });
  const j = await r.json();
  if (!j.length) return res.status(404).json({ error: 'Address not found' });
  res.json({ lat: Number(j[0].lat), lng: Number(j[0].lon), display: j[0].display_name });
});

// POST /api/properties/import?geocode=true   body: { csv: "<file text>" }
// Columns: title,type,city,locality,address,rent,deposit,gender,furnishing,amenities,description,contactPhone,lat,lng,photoUrls,single,double,triple,managed,verified
router.post('/properties/import', async (req, res) => {
  let rows;
  try {
    rows = parse(String(req.body.csv || ''), { columns: (h) => h.map((x) => x.trim()), skip_empty_lines: true, trim: true, bom: true });
  } catch (e) {
    return res.status(400).json({ error: `CSV could not be read: ${e.message}` });
  }
  if (rows.length > 500) return res.status(400).json({ error: 'Max 500 rows per import' });
  const geocode = req.query.geocode === 'true';
  const failed = [];
  let created = 0;
  let batch = db.batch(), n = 0;
  for (let i = 0; i < rows.length; i++) {
    const row = rows[i];
    if (geocode && (!row.lat || !row.lng)) {
      try {
        const r = await fetch(`https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=in&q=${encodeURIComponent(`${row.address}, ${row.locality}, ${row.city}`)}`, { headers: { 'User-Agent': 'FindMyStayAdmin/1.0' } });
        const j = await r.json();
        if (j[0]) { row.lat = j[0].lat; row.lng = j[0].lon; }
      } catch (_) { /* leave unpinned */ }
      await new Promise((ok) => setTimeout(ok, 1100)); // Nominatim: max 1 request/second
    }
    const { data, errors } = buildProperty(row, { isNew: true });
    if (errors) { failed.push({ row: i + 2, error: errors.join('; ') }); continue; }
    batch.set(db.collection('properties').doc(), data);
    created++; n++;
    if (n === 400) { await batch.commit(); batch = db.batch(); n = 0; }
  }
  if (n) await batch.commit();
  res.json({ created, failed });
});

module.exports = router;
