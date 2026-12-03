const express = require('express');
const cors = require('cors');
const path = require('path');
const crypto = require('crypto');
const { users, sessions, gifts, giftStocks, messages } = require('./db');

const app = express();
const PORT = process.env.PORT || 3000;

const FRONTEND_ORIGIN = (process.env.FRONTEND_ORIGIN || '').toString().trim();

app.use(cors({
  origin: FRONTEND_ORIGIN ? FRONTEND_ORIGIN : true,
  credentials: false,
}));

app.use(express.json({ limit: '2mb' }));

app.get('/api/health', (req, res) => {
  res.json({ ok: true });
});

function nowMs() {
  return Date.now();
}

function makeToken() {
  return crypto.randomBytes(32).toString('base64url');
}

function normalizeUsername(raw) {
  const u = (raw || '').toString().trim().replace(/^@/, '');
  return u;
}

function normalizeEmail(raw) {
  return (raw || '').toString().trim().toLowerCase();
}

function escapeRegExp(str) {
  return String(str || '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function pbkdf2Hash(password) {
  const salt = crypto.randomBytes(16);
  const iterations = 100000;
  const keylen = 32;
  const digest = 'sha256';
  const hash = crypto.pbkdf2Sync(Buffer.from(String(password)), salt, iterations, keylen, digest);
  return `${iterations}:${salt.toString('base64')}:${hash.toString('base64')}`;
}

function pbkdf2Verify(password, stored) {
  try {
    const parts = String(stored || '').split(':');
    if (parts.length !== 3) return false;
    const iterations = Number(parts[0]);
    const salt = Buffer.from(parts[1], 'base64');
    const hash = Buffer.from(parts[2], 'base64');
    if (!Number.isFinite(iterations) || iterations <= 0) return false;
    const check = crypto.pbkdf2Sync(Buffer.from(String(password)), salt, iterations, hash.length, 'sha256');
    return crypto.timingSafeEqual(hash, check);
  } catch {
    return false;
  }
}

async function createSession(userId) {
  const token = makeToken();
  const session = {
    token,
    userId,
    createdAt: nowMs(),
    expiresAt: nowMs() + 24 * 60 * 60 * 1000,
  };
  await sessions.insert(session);
  return token;
}

async function getUserPublic(user) {
  if (!user) return null;
  return {
    id: user.id,
    name: user.name || 'Пользователь',
    username: user.username || '',
    email: user.email || '',
    avatarDataUrl: user.avatarDataUrl || null,
  };
}

async function authMiddleware(req, res, next) {
  const auth = req.header('authorization') || '';
  const match = auth.match(/^Bearer\s+(.+)$/i);
  const token = match ? match[1] : '';
  if (!token) {
    res.status(401).json({ error: 'unauthorized' });
    return;
  }

  const session = await sessions.findOne({ token });
  if (!session) {
    res.status(401).json({ error: 'unauthorized' });
    return;
  }

  if (nowMs() > Number(session.expiresAt || 0)) {
    await sessions.remove({ token }, { multi: false });
    res.status(401).json({ error: 'session_expired' });
    return;
  }

  const user = await users.findOne({ id: session.userId });
  if (!user) {
    res.status(401).json({ error: 'unauthorized' });
    return;
  }

  req.user = user;
  req.session = session;
  next();
}

app.post('/api/auth/signup', async (req, res) => {
  try {
    const name = (req.body?.name || '').toString().trim();
    const usernameRaw = (req.body?.username || '').toString().trim();
    const password = (req.body?.password || '').toString();
    const email = normalizeEmail(req.body?.email || '');

    const username = normalizeUsername(usernameRaw);
    if (!name || !username || !password || !email) {
      res.status(400).json({ error: 'missing_fields' });
      return;
    }

    const existingUsername = await users.findOne({ username: username.toLowerCase() });
    if (existingUsername) {
      res.status(409).json({ error: 'username_taken' });
      return;
    }

    const existingEmail = await users.findOne({ email });
    if (existingEmail) {
      res.status(409).json({ error: 'email_taken' });
      return;
    }

    const user = {
      id: String(nowMs()) + '_' + crypto.randomBytes(4).toString('hex'),
      name,
      username: username.toLowerCase(),
      email,
      passwordHash: pbkdf2Hash(password),
      avatarDataUrl: null,
      createdAt: nowMs(),
    };

    await users.insert(user);
    const token = await createSession(user.id);

    res.json({
      token,
      user: await getUserPublic(user),
    });
  } catch (e) {
    res.status(500).json({ error: 'server_error' });
  }
});

app.post('/api/auth/signin', async (req, res) => {
  try {
    const email = normalizeEmail(req.body?.email || '');

    if (!email) {
      res.status(400).json({ error: 'missing_fields' });
      return;
    }

    const user = await users.findOne({ email });
    if (!user) {
      res.status(401).json({ error: 'invalid_credentials' });
      return;
    }

    const token = await createSession(user.id);
    res.json({ token, user: await getUserPublic(user) });
  } catch {
    res.status(500).json({ error: 'server_error' });
  }
});

app.get('/api/me', authMiddleware, async (req, res) => {
  res.json({ user: await getUserPublic(req.user) });
});

app.get('/api/users/search', authMiddleware, async (req, res) => {
  const q = (req.query?.q || '').toString().trim();
  const rawUsername = normalizeUsername(q);
  const rawName = q;

  if (!rawUsername && !rawName) {
    res.json({ users: [] });
    return;
  }

  const needleUsername = rawUsername.toLowerCase();
  const usernameRe = needleUsername
    ? new RegExp('^' + escapeRegExp(needleUsername))
    : null;
  const nameRe = rawName
    ? new RegExp(escapeRegExp(rawName), 'i')
    : null;

  const query = {
    $or: [
      ...(usernameRe ? [{ username: usernameRe }] : []),
      ...(nameRe ? [{ name: nameRe }] : []),
    ]
  };

  const found = await users
    .find(query)
    .sort({ username: 1 })
    .limit(20);
  const list = [];
  for (const u of found) {
    list.push(await getUserPublic(u));
  }
  res.json({ users: list });
});

app.get('/api/users/by-email', authMiddleware, async (req, res) => {
  try {
    const email = normalizeEmail(req.query?.email || '');
    if (!email) {
      res.status(400).json({ error: 'missing_fields' });
      return;
    }

    const user = await users.findOne({ email });
    if (!user) {
      res.status(404).json({ error: 'not_found' });
      return;
    }

    res.json({ user: await getUserPublic(user) });
  } catch {
    res.status(500).json({ error: 'server_error' });
  }
});

app.get('/api/messages/dm/:peerId', authMiddleware, async (req, res) => {
  const peerId = (req.params?.peerId || '').toString().trim();
  if (!peerId) {
    res.status(400).json({ error: 'missing_peer' });
    return;
  }

  const peer = await users.findOne({ id: peerId });
  if (!peer) {
    res.status(404).json({ error: 'not_found' });
    return;
  }

  const meId = req.user.id;
  const list = await messages
    .find({
      $or: [
        { fromUserId: meId, toUserId: peerId },
        { fromUserId: peerId, toUserId: meId },
      ]
    })
    .sort({ ts: 1 })
    .limit(200);

  res.json({
    peer: await getUserPublic(peer),
    messages: (list || []).map(m => ({
      id: m.id,
      fromUserId: m.fromUserId,
      toUserId: m.toUserId,
      text: m.text || '',
      ts: Number(m.ts || 0),
    }))
  });
});

app.post('/api/messages/dm/:peerId', authMiddleware, async (req, res) => {
  const peerId = (req.params?.peerId || '').toString().trim();
  if (!peerId) {
    res.status(400).json({ error: 'missing_peer' });
    return;
  }

  const peer = await users.findOne({ id: peerId });
  if (!peer) {
    res.status(404).json({ error: 'not_found' });
    return;
  }

  const text = (req.body?.text || '').toString();
  const trimmed = text.trim();
  if (!trimmed) {
    res.status(400).json({ error: 'empty_message' });
    return;
  }

  const meId = req.user.id;
  const msg = {
    id: String(nowMs()) + '_' + crypto.randomBytes(4).toString('hex'),
    fromUserId: meId,
    toUserId: peerId,
    text: trimmed,
    ts: nowMs(),
  };
  await messages.insert(msg);
  res.json({
    message: {
      id: msg.id,
      fromUserId: msg.fromUserId,
      toUserId: msg.toUserId,
      text: msg.text,
      ts: msg.ts,
    }
  });
});

app.get('/api/messages/threads', authMiddleware, async (req, res) => {
  const meId = req.user.id;
  const list = await messages
    .find({
      $or: [
        { fromUserId: meId },
        { toUserId: meId },
      ]
    })
    .sort({ ts: -1 })
    .limit(200);

  const threads = [];
  const seen = new Set();
  for (const m of (list || [])) {
    const peerId = String(m.fromUserId) === String(meId) ? String(m.toUserId) : String(m.fromUserId);
    if (!peerId || seen.has(peerId)) continue;
    seen.add(peerId);
    const peer = await users.findOne({ id: peerId });
    if (!peer) continue;
    threads.push({
      peer: await getUserPublic(peer),
      lastMessage: m.text || '',
      ts: Number(m.ts || 0),
    });
  }

  res.json({ threads });
});

app.get('/api/users/:username', authMiddleware, async (req, res) => {
  const username = normalizeUsername(req.params.username).toLowerCase();
  const user = await users.findOne({ username });
  if (!user) {
    res.status(404).json({ error: 'not_found' });
    return;
  }

  const list = await gifts.find({ toUserId: user.id }).sort({ ts: -1 }).limit(100);
  res.json({
    user: await getUserPublic(user),
    gifts: list.map(g => ({
      id: g.id,
      fromUserId: g.fromUserId,
      toUserId: g.toUserId,
      giftId: g.giftId,
      emoji: g.emoji,
      imageSrc: g.imageSrc || null,
      price: g.price,
      message: g.message || '',
      hideName: !!g.hideName,
      ts: g.ts,
    })),
  });
});

async function ensureGiftStock(giftId, limit) {
  const gid = (giftId || '').toString().trim();
  if (!gid) return null;
  const lim = Math.max(0, Math.floor(Number(limit) || 0));
  let doc = await giftStocks.findOne({ giftId: gid });
  if (!doc) {
    try {
      doc = await giftStocks.insert({
        giftId: gid,
        limit: lim,
        remaining: lim,
        createdAt: nowMs(),
        updatedAt: nowMs(),
      });
    } catch {
      doc = await giftStocks.findOne({ giftId: gid });
    }
  }
  return doc;
}

app.get('/api/gifts/stock/:giftId', authMiddleware, async (req, res) => {
  try {
    const giftId = (req.params.giftId || '').toString().trim();
    const limit = Math.max(0, Math.floor(Number(req.query?.limit) || 0));
    const doc = await ensureGiftStock(giftId, limit);
    if (!doc) {
      res.status(400).json({ error: 'bad_request' });
      return;
    }
    res.json({
      giftId: doc.giftId,
      limit: Number(doc.limit) || 0,
      remaining: Math.max(0, Math.floor(Number(doc.remaining) || 0)),
    });
  } catch {
    res.status(500).json({ error: 'server_error' });
  }
});

app.post('/api/gifts/consume', authMiddleware, async (req, res) => {
  try {
    const giftId = (req.body?.giftId || '').toString().trim();
    const limit = Math.max(0, Math.floor(Number(req.body?.limit) || 0));
    const doc = await ensureGiftStock(giftId, limit);
    if (!doc) {
      res.status(400).json({ error: 'bad_request' });
      return;
    }

    const remaining = Math.max(0, Math.floor(Number(doc.remaining) || 0));
    if (remaining <= 0) {
      res.status(409).json({ error: 'sold_out', remaining: 0, limit: Number(doc.limit) || 0 });
      return;
    }

    const nextRemaining = remaining - 1;
    await giftStocks.update(
      { giftId: doc.giftId, remaining },
      { $set: { remaining: nextRemaining, updatedAt: nowMs() } },
      { multi: false }
    );

    const updated = await giftStocks.findOne({ giftId: doc.giftId });
    res.json({
      giftId: doc.giftId,
      limit: Number(updated?.limit) || Number(doc.limit) || 0,
      remaining: Math.max(0, Math.floor(Number(updated?.remaining) || 0)),
    });
  } catch {
    res.status(500).json({ error: 'server_error' });
  }
});

app.post('/api/gifts/send', authMiddleware, async (req, res) => {
  try {
    const toUsername = normalizeUsername(req.body?.toUsername || '').toLowerCase();
    const giftId = (req.body?.giftId || '').toString().trim();
    const emoji = (req.body?.emoji || '').toString().trim();
    const imageSrc = (req.body?.imageSrc || '').toString().trim();
    const price = Number(req.body?.price) || 0;
    const message = (req.body?.message || '').toString();
    const hideName = !!req.body?.hideName;

    if (!toUsername || !giftId) {
      res.status(400).json({ error: 'missing_fields' });
      return;
    }

    const toUser = await users.findOne({ username: toUsername });
    if (!toUser) {
      res.status(404).json({ error: 'user_not_found' });
      return;
    }

    const g = {
      id: String(nowMs()) + '_' + crypto.randomBytes(4).toString('hex'),
      fromUserId: hideName ? null : req.user.id,
      toUserId: toUser.id,
      giftId,
      emoji: emoji || '🎁',
      imageSrc: imageSrc || null,
      price,
      message,
      hideName,
      ts: nowMs(),
    };

    await gifts.insert(g);
    res.json({ ok: true });
  } catch {
    res.status(500).json({ error: 'server_error' });
  }
});

app.use(express.static(path.join(__dirname)));

app.get('/', (req, res) => {
  res.sendFile(path.join(__dirname, 'index.html'));
});

app.listen(PORT, () => {
  console.log(`Server running: http://localhost:${PORT}`);
});
