require('dotenv').config();
const crypto = require('node:crypto');
const admin = require('firebase-admin');
const { db } = require('../src/firebase');
const { uploadImage } = require('../src/cloudinary');

const apply = process.argv.includes('--apply');
const maxBytes = 10 * 1024 * 1024;
const cache = new Map();
let foundUrls = 0;
let updatedDocuments = 0;

function isFirebaseStorageUrl(value) {
  if (typeof value !== 'string') return false;
  try {
    const host = new URL(value).hostname;
    return host === 'firebasestorage.googleapis.com' || host === 'storage.googleapis.com';
  } catch (_) {
    return false;
  }
}

async function copyToCloudinary(url) {
  if (!cache.has(url)) {
    cache.set(url, (async () => {
      const response = await fetch(url, { signal: AbortSignal.timeout(30000) });
      if (!response.ok || !response.body) {
        throw new Error(`Could not download an existing image (HTTP ${response.status}).`);
      }

      const contentType = response.headers.get('content-type') || '';
      if (!contentType.startsWith('image/')) {
        throw new Error('A Firebase Storage URL did not return an image.');
      }
      const declaredLength = Number(response.headers.get('content-length') || 0);
      if (declaredLength > maxBytes) {
        throw new Error('An existing image exceeds the 10 MB migration limit.');
      }

      const chunks = [];
      let size = 0;
      for await (const chunk of response.body) {
        size += chunk.length;
        if (size > maxBytes) {
          throw new Error('An existing image exceeds the 10 MB migration limit.');
        }
        chunks.push(chunk);
      }

      const publicId = `firebase_${crypto.createHash('sha256').update(url).digest('hex').slice(0, 32)}`;
      const result = await uploadImage(Buffer.concat(chunks), {
        folder: 'findmystay/migrated',
        public_id: publicId,
        overwrite: true,
      });
      return result.secure_url;
    })());
  }
  return cache.get(url);
}

async function rewrite(value) {
  if (isFirebaseStorageUrl(value)) {
    foundUrls++;
    return { value: apply ? await copyToCloudinary(value) : value, changed: apply };
  }
  if (Array.isArray(value)) {
    const results = await Promise.all(value.map(rewrite));
    const changed = results.some((result) => result.changed);
    return { value: changed ? results.map((result) => result.value) : value, changed };
  }
  if (value && Object.getPrototypeOf(value) === Object.prototype) {
    const entries = await Promise.all(
      Object.entries(value).map(async ([key, child]) => [key, await rewrite(child)]),
    );
    const changed = entries.some(([, result]) => result.changed);
    return {
      value: changed
        ? Object.fromEntries(entries.map(([key, result]) => [key, result.value]))
        : value,
      changed,
    };
  }
  return { value, changed: false };
}

async function processCollection(collection, visitDocument) {
  let cursor = null;
  while (true) {
    let query = collection
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(100);
    if (cursor) query = query.startAfter(cursor);
    const snapshot = await query.get();
    for (const document of snapshot.docs) await visitDocument(document);
    if (snapshot.size < 100) break;
    cursor = snapshot.docs[snapshot.docs.length - 1];
  }
}

async function processDocument(document) {
  const data = document.data();
  const updates = {};
  for (const [key, value] of Object.entries(data)) {
    const result = await rewrite(value);
    if (result.changed) updates[key] = result.value;
  }
  if (Object.keys(updates).length) {
    await document.ref.update(updates);
    updatedDocuments++;
  }
}

async function main() {
  if (apply && (!process.env.CLOUDINARY_CLOUD_NAME ||
      !process.env.CLOUDINARY_API_KEY || !process.env.CLOUDINARY_API_SECRET)) {
    throw new Error('Set all Cloudinary credentials in backend/.env before using --apply.');
  }

  for (const name of ['properties', 'roommatePosts', 'users']) {
    await processCollection(db.collection(name), async (document) => {
      await processDocument(document);
      if (name === 'users') {
        await processCollection(document.ref.collection('saved'), processDocument);
      }
    });
  }
  await processCollection(db.collection('chats'), async (chat) => {
    await processCollection(chat.ref.collection('messages'), processDocument);
  });

  console.log(`${apply ? 'Migrated' : 'Found'} ${foundUrls} Firebase Storage image URL(s).`);
  if (apply) console.log(`Updated ${updatedDocuments} Firestore document(s).`);
  else console.log('Dry run only. Re-run with --apply to upload images and update Firestore.');
}

main().catch((error) => {
  console.error(error.message || 'Image migration failed.');
  process.exitCode = 1;
});
