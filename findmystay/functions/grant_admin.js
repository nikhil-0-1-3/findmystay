// One-off script: node grant_admin.js <uid>   (needs GOOGLE_APPLICATION_CREDENTIALS pointing at a service-account key)
const admin = require('firebase-admin');
admin.initializeApp();
admin.auth().setCustomUserClaims(process.argv[2], { admin: true }).then(() => { console.log('admin granted'); process.exit(0); });
