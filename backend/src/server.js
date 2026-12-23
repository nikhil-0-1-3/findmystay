const { createServer } = require('node:http');
const express = require('express');
const cors = require('cors');
const { Server } = require('socket.io');
require('./firebase');
const { requireAdmin, requireUser } = require('./auth');

const app = express();
const origins = (process.env.ALLOWED_ORIGINS || 'http://localhost:5173').split(',').map((s) => s.trim());
const corsOptions = {
  origin(origin, callback) {
    if (!origin) return callback(null, true);

    const allowed = origins.includes(origin)
      || /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin);
    return callback(allowed ? null : new Error('Origin not allowed by CORS'), allowed);
  },
};
app.use(cors(corsOptions));
app.use(express.json({ limit: '5mb' }));

app.get('/health', (_req, res) => res.json({ ok: true }));

// Express 4 doesn't catch async errors by itself
const safe = (router) => {
  router.stack.forEach((layer) => {
    if (layer.route) layer.route.stack.forEach((l) => {
      const fn = l.handle;
      l.handle = (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
    });
  });
  return router;
};

// public: the person is not signed in yet
app.set('trust proxy', 1);
app.use('/otp', safe(require('./routes/otp')));

app.use('/app', requireUser, safe(require('./routes/mobile')));
app.use('/api', requireUser, requireAdmin, safe(require('./routes/properties')), safe(require('./routes/users')), safe(require('./routes/content')));

app.use((err, _req, res, _next) => {
  console.error(err);
  const status = err.statusCode || err.status || 500;
  const message = status >= 500 ? 'Server error. Try again later.' : err.message;
  res.status(status).json({ error: message || 'Server error' });
});

const port = process.env.PORT || 8080;
const server = createServer(app);
const io = new Server(server, { cors: { ...corsOptions, methods: ['GET', 'POST'] } });
app.set('io', io);
require('./chat-socket')(io);
server.listen(port, () => console.log(`FindMyStay API listening on :${port}`));
