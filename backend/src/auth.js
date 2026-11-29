const { auth } = require('./firebase');

async function requireUser(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Missing token' });

  try {
    req.user = await auth.verifyIdToken(token);
    return next();
  } catch {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }
}

function requireAdmin(req, res, next) {
  if (req.user?.admin !== true) return res.status(403).json({ error: 'Admin access required' });
  return next();
}

module.exports = { requireUser, requireAdmin };
