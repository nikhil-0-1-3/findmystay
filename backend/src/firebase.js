require('dotenv').config();
const admin = require('firebase-admin');

admin.initializeApp({
  // On Cloud Run / Cloud Functions credentials are picked up automatically;
  // locally GOOGLE_APPLICATION_CREDENTIALS points at the service-account key.
  projectId: process.env.FIREBASE_PROJECT_ID,
});

module.exports = {
  admin,
  db: admin.firestore(),
  auth: admin.auth(),
  FV: admin.firestore.FieldValue,
  Timestamp: admin.firestore.Timestamp,
};
