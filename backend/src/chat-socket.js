const { auth } = require('./firebase');
const {
  ChatError,
  getChatForUser,
  createMessage,
  markChatRead,
} = require('./chat-service');

function configureChatSocket(io) {
  io.use(async (socket, next) => {
    const token = socket.handshake.auth?.token;
    if (typeof token !== 'string' || !token) return next(new Error('Authentication required.'));
    try {
      socket.data.user = await auth.verifyIdToken(token);
      return next();
    } catch {
      return next(new Error('Invalid or expired token.'));
    }
  });

  io.on('connection', (socket) => {
    const uid = socket.data.user.uid;
    socket.join(`user:${uid}`);

    socket.on('chat:join', async (payload = {}, acknowledge) => {
      try {
        await getChatForUser(payload.chatId, uid);
        await socket.join(`chat:${payload.chatId}`);
        if (typeof acknowledge === 'function') acknowledge({ ok: true });
      } catch (error) {
        const message = error instanceof ChatError ? error.message : 'Unable to join conversation.';
        if (typeof acknowledge === 'function') acknowledge({ ok: false, error: message });
      }
    });

    socket.on('chat:leave', (payload = {}) => {
      if (typeof payload.chatId === 'string') socket.leave(`chat:${payload.chatId}`);
    });

    socket.on('chat:send', async (payload = {}, acknowledge) => {
      try {
        const message = await createMessage(uid, payload.chatId, payload.message || {});
        io.to(`chat:${payload.chatId}`).emit('chat:message', { chatId: payload.chatId, message });
        io.to(`user:${uid}`).emit('chat:updated', { chatId: payload.chatId });
        if (typeof acknowledge === 'function') acknowledge({ ok: true, message });
      } catch (error) {
        const message = error instanceof ChatError ? error.message : 'Message could not be sent.';
        if (typeof acknowledge === 'function') acknowledge({ ok: false, error: message });
      }
    });

    socket.on('chat:read', async (payload = {}, acknowledge) => {
      try {
        await markChatRead(payload.chatId, uid);
        if (typeof acknowledge === 'function') acknowledge({ ok: true });
      } catch (error) {
        const message = error instanceof ChatError ? error.message : 'Could not mark conversation as read.';
        if (typeof acknowledge === 'function') acknowledge({ ok: false, error: message });
      }
    });
  });
}

module.exports = configureChatSocket;
