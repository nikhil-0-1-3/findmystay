// Make a user an admin:  node scripts/grant-admin.js <uid-or-email>
require('../src/firebase');
const { auth } = require('../src/firebase');
(async () => {
  const id = process.argv[2];
  if (!id) { console.error('Usage: node scripts/grant-admin.js <uid-or-email>'); process.exit(1); }
  const user = id.includes('@') ? await auth.getUserByEmail(id) : await auth.getUser(id);
  await auth.setCustomUserClaims(user.uid, { admin: true });
  console.log(`✅ ${user.email || user.uid} is now an admin. Sign out and back in to refresh the token.`);
  process.exit(0);
})().catch((e) => { console.error(e.message); process.exit(1); });
