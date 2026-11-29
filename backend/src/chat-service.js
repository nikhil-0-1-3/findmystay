const { db, Timestamp } = require('./firebase');
const { doc, ser, push } = require('./util');

class ChatError extends Error {
  constructor(status, message) {
    super(message);
    this.statusCode = status;
  }
}

function makeChatId(uid, otherUid, propertyId = 'direct') {
  if (typeof otherUid !== 'string' || !otherUid || otherUid.length > 128 || otherUid.includes('/') || otherUid === uid) {
    throw new ChatError(400, 'A different recipient is required.');
  }
  if (typeof propertyId !== 'string' || !propertyId || propertyId.length > 180 || propertyId.includes('/')) {
    throw new ChatError(400, 'Invalid conversation reference.');
  }
  const participants = [uid, otherUid].sort();
  return `${participants[0]}_${participants[1]}_${propertyId}`;
}

async function getChatForUser(chatId, uid) {
  if (typeof chatId !== 'string' || !chatId || chatId.length > 1500 || chatId.includes('/')) {
    throw new ChatError(400, 'Invalid conversation.');
  }
  const ref = db.collection('chats').doc(chatId);
  const snapshot = await ref.get();
  if (!snapshot.exists) throw new ChatError(404, 'Conversation not found.');
  if (!Array.isArray(snapshot.get('participants')) || !snapshot.get('participants').includes(uid)) {
    throw new ChatError(403, 'You are not a participant in this conversation.');
  }
  return { ref, snapshot, data: snapshot.data() };
}

async function ensureChat(uid, otherUid, propertyId = 'direct', title = '') {
  const chatId = makeChatId(uid, otherUid, propertyId);
  const ref = db.collection('chats').doc(chatId);
  const existing = await ref.get();
  if (existing.exists) {
    const participants = existing.get('participants');
    if (!Array.isArray(participants) || !participants.includes(uid) || !participants.includes(otherUid)) {
      throw new ChatError(403, 'Conversation participants do not match.');
    }
  }

  const blocked = await Promise.all([
    db.collection('users').doc(uid).collection('blocked').doc(otherUid).get(),
    db.collection('users').doc(otherUid).collection('blocked').doc(uid).get(),
  ]);
  if (blocked.some((snapshot) => snapshot.exists)) throw new ChatError(403, 'This conversation is unavailable.');

  await ref.set({
    participants: [uid, otherUid],
    propertyId,
    propertyTitle: String(title).slice(0, 160),
  }, { merge: true });
  return chatId;
}

async function listMessages(chatId, uid, limit = 200) {
  const { ref } = await getChatForUser(chatId, uid);
  const amount = Math.max(1, Math.min(Number(limit) || 200, 500));
  const snapshot = await ref.collection('messages').orderBy('at', 'desc').limit(amount).get();
  return snapshot.docs.reverse().map(doc);
}

async function createMessage(uid, chatId, input) {
  if (typeof chatId !== 'string' || !chatId || chatId.length > 1500 || chatId.includes('/')) {
    throw new ChatError(400, 'Invalid conversation.');
  }
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new ChatError(400, 'Invalid message.');
  }
  const chatRef = db.collection('chats').doc(chatId);
  const messageRef = chatRef.collection('messages').doc();
  const type = input.type || 'text';
  if (!['text', 'image', 'visit'].includes(type)) throw new ChatError(400, 'Unsupported message type.');

  const text = typeof input.text === 'string' ? input.text.trim() : '';
  const image = typeof input.image === 'string' ? input.image : '';
  const suppliedExtra = input.extra && typeof input.extra === 'object' && !Array.isArray(input.extra) ? input.extra : {};
  const extra = type === 'visit' ? { visitId: suppliedExtra.visitId } : {};
  if (text.length > 4000 || (type === 'text' && !text)) {
    throw new ChatError(400, 'Message text must be 1–4000 characters.');
  }
  if (type === 'image' && (!image.startsWith('https://res.cloudinary.com/') || image.length > 2048)) {
    throw new ChatError(400, 'A valid Cloudinary image URL is required.');
  }
  if (type === 'visit' && (
    typeof extra.visitId !== 'string' || !extra.visitId || extra.visitId.length > 1500 || extra.visitId.includes('/')
  )) {
    throw new ChatError(400, 'Visit message is missing its visit reference.');
  }

  let created;
  let recipient = null;
  await db.runTransaction(async (transaction) => {
    const chatSnapshot = await transaction.get(chatRef);
    if (!chatSnapshot.exists) throw new ChatError(404, 'Conversation not found.');
    const chat = chatSnapshot.data();
    if (!Array.isArray(chat.participants) || !chat.participants.includes(uid) || chat.participants.length !== 2) {
      throw new ChatError(403, 'You are not a participant in this conversation.');
    }
    const otherUid = chat.participants.find((participant) => participant !== uid);
    recipient = otherUid;
    const [blockedBySender, blockedByRecipient] = await Promise.all([
      transaction.get(db.collection('users').doc(uid).collection('blocked').doc(otherUid)),
      transaction.get(db.collection('users').doc(otherUid).collection('blocked').doc(uid)),
    ]);
    if (blockedBySender.exists || blockedByRecipient.exists) throw new ChatError(403, 'This conversation is unavailable.');
    if (type === 'visit') {
      const visitSnapshot = await transaction.get(db.collection('visits').doc(extra.visitId));
      if (!visitSnapshot.exists
          || visitSnapshot.get('propertyId') !== chat.propertyId
          || !chat.participants.includes(visitSnapshot.get('seekerId'))
          || !chat.participants.includes(visitSnapshot.get('ownerId'))) {
        throw new ChatError(403, 'Visit message is not authorized.');
      }
    }

    const at = Timestamp.now();
    const message = { from: uid, text, image, type, extra, at };
    const reads = { ...(chat.reads || {}), [uid]: at };
    transaction.set(messageRef, message);
    transaction.set(chatRef, {
      lastMessage: type === 'image' ? '📷 Photo' : type === 'visit' ? '📅 Visit request' : text,
      lastTime: at,
      lastFrom: uid,
      reads,
    }, { merge: true });
    created = { id: messageRef.id, ...ser(message) };
  });
  if (recipient && type !== 'visit') {
    // background push (the live socket already delivers it when the recipient has the chat open)
    db.collection('users').doc(uid).get().then((sender) => push(recipient, {
      title: sender.get('name') || 'New message', body: type === 'image' ? '📷 Photo' : text, type: 'message', refId: chatId,
    })).catch(() => {});
  }
  return created;
}

async function markChatRead(chatId, uid) {
  if (typeof chatId !== 'string' || !chatId || chatId.length > 1500 || chatId.includes('/')) {
    throw new ChatError(400, 'Invalid conversation.');
  }
  const ref = db.collection('chats').doc(chatId);
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    if (!snapshot.exists || !Array.isArray(snapshot.get('participants')) || !snapshot.get('participants').includes(uid)) {
      throw new ChatError(403, 'You are not a participant in this conversation.');
    }
    const reads = { ...(snapshot.get('reads') || {}), [uid]: Timestamp.now() };
    transaction.set(ref, { reads }, { merge: true });
  });
}

module.exports = { ChatError, makeChatId, getChatForUser, ensureChat, listMessages, createMessage, markChatRead };
