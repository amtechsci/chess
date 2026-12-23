const http = require('http');
const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const { WebSocketServer, WebSocket } = require('ws');
const { MongoClient } = require('mongodb');
const { Chess } = require('chess.js');

const PORT = process.env.PORT || 8080;
const MONGO_URI = process.env.MONGO_URI || 'mongodb://127.0.0.1:27017';
const DB_NAME = process.env.DB_NAME || 'chess_db';

// Phone sign-in codes. Each request makes a fresh random code that lasts a few
// minutes and allows only a few wrong tries. The code is sent by an SMS
// gateway set with OTP_WEBHOOK_URL. With no gateway, phone sign-in is off,
// except in local testing with OTP_DEV_MODE=1 (never when NODE_ENV=production),
// where the code comes back in the response so it can be typed in.
const OTP_LENGTH = 6;
const OTP_TTL_MS = 5 * 60 * 1000;
const OTP_MAX_ATTEMPTS = 5;
const OTP_RESEND_MS = Math.max(0, Number(process.env.OTP_RESEND_MS ?? 30 * 1000));
const OTP_WEBHOOK_URL = process.env.OTP_WEBHOOK_URL || '';
const OTP_WEBHOOK_TOKEN = process.env.OTP_WEBHOOK_TOKEN || '';
const OTP_DEV_MODE = process.env.OTP_DEV_MODE === '1' && process.env.NODE_ENV !== 'production';

// Prices and rewards the server charges and pays. The app shows the same
// numbers, but only these count.
const THEME_PRICES = {
  emerald_green: 0,
  classic_wood: 300,
  modern_slate: 600,
  midnight_dark: 1000,
  royal_marble: 1800,
  cyber_neon: 3000,
};
const PIECE_SET_PRICES = {
  classic_staunton: 0,
  neo_geometric: 400,
  royal_gilded: 900,
  cyber_hologram: 1500,
};
const SHOP_OFFERS = {
  deal_daily_free: { coinsReward: 150, daily: true },
  deal_tactician_cache: { coinsReward: 500, priceGems: 15, daily: true },
  deal_royal_mystery: { coinsReward: 1200, gemsReward: 25, priceCoins: 600, daily: true },
  bundle_pouch: { coinsReward: 500, priceGems: 25 },
  bundle_coffer: { coinsReward: 1200, priceGems: 50 },
  bundle_vault: { coinsReward: 2800, priceGems: 100 },
  bundle_treasury: { coinsReward: 6500, priceGems: 200 },
  bundle_hoard: { coinsReward: 15000, priceGems: 400 },
  pack_cyber_neon: { coinsReward: 500, priceGems: 60, unlockThemeId: 'cyber_neon', unlockAvatar: '⚡' },
  pack_royal_dynasty: { coinsReward: 800, priceGems: 50, unlockThemeId: 'royal_marble', unlockAvatar: '👑' },
  pack_beast_masters: { coinsReward: 1000, priceGems: 40, unlockAvatar: '🦁' },
};
const DAILY_BONUS_REWARD = { coins: 200, xp: 30 };
const DAILY_PUZZLE_REWARD = { coins: 150, xp: 50 };

const ALLOWED_TIMES = new Set([0, 60, 180, 300, 600, 900]);
const CLUB_COST = 500;

// Play tab chest: one claim per cooldown window, checked here, not in the app.
const CHEST_COOLDOWN_MS = Math.max(1000, Number(process.env.CHEST_COOLDOWN_MS) || 24 * 60 * 60 * 1000);
const CHEST_REWARD = { coins: 100, gems: 10 };

// Bot and pass-and-play games are played on the phone, so the server cannot
// see the moves. They never change rating, wins, losses or streaks. Bot games
// still earn practice coins and XP, up to this many games a day (UTC).
const PRACTICE_REWARDS_PER_DAY = Math.max(0, Number(process.env.PRACTICE_REWARDS_PER_DAY ?? 10));
const PRACTICE_REWARDS = {
  win: { coins: 100, xp: 80 },
  draw: { coins: 30, xp: 30 },
  loss: { coins: 10, xp: 15 },
};

const app = express();
app.use(cors());
app.use(express.json({ limit: '32kb' }));

const server = http.createServer(app);
const wss = new WebSocketServer({ server });

let db = null;
let usersCollection = null;
let clubsCollection = null;

const memoryUsers = new Map();
const rooms = new Map();
const matchmakingQueue = [];
const authHits = new Map();

function cleanName(value, fallback) {
  const name = String(value || '').replace(/\s+/g, ' ').trim().slice(0, 24);
  return name || fallback;
}

function cleanAvatar(value) {
  const avatar = String(value || '').trim().slice(0, 8);
  return avatar || '♚';
}

function cleanKey(value, fallback) {
  const key = String(value || '');
  return /^[a-z0-9_]{1,40}$/i.test(key) ? key : fallback;
}

function cleanTime(value) {
  const n = Number(value);
  return ALLOWED_TIMES.has(n) ? n : 600;
}

function isSquare(value) {
  return typeof value === 'string' && /^[a-h][1-8]$/.test(value);
}

function secondsLeft(ms) {
  return Math.max(0, Math.ceil(ms / 1000));
}

function eloDelta(rating, opponentRating, score) {
  const expected = 1 / (1 + 10 ** ((opponentRating - rating) / 400));
  return Math.round(32 * (score - expected));
}

function publicUser(user) {
  if (!user) return null;
  return {
    id: user.id,
    name: user.name,
    phoneNumber: user.phoneNumber || '',
    avatar: user.avatar || '♚',
    rating: user.rating,
    coins: user.coins,
    gems: user.gems,
    xp: user.xp,
    wins: user.wins,
    losses: user.losses,
    draws: user.draws,
    currentStreak: user.currentStreak || 0,
    bestStreak: user.bestStreak || 0,
    puzzlesSolved: user.puzzlesSolved || 0,
    lastDailyBonusDate: user.lastDailyBonusDate || '',
    unlockedThemes: user.unlockedThemes || ['emerald_green'],
    equippedThemeId: user.equippedThemeId || 'emerald_green',
    unlockedPieceSets: user.unlockedPieceSets || ['classic_staunton'],
    equippedPieceSetId: user.equippedPieceSetId || 'classic_staunton',
    eloHistory: user.eloHistory || [1200],
    isGuest: !!user.isGuest,
    clubId: user.clubId || null,
    lastChestClaimAt: user.lastChestClaimAt || 0,
    lastDailyPuzzleDate: user.lastDailyPuzzleDate || '',
    shopDealsDay: user.shopDealsDay || '',
    shopDealsClaimed: Array.isArray(user.shopDealsClaimed) ? user.shopDealsClaimed : [],
  };
}

function ownsTheme(user, themeId) {
  return themeId === 'emerald_green' || (Array.isArray(user.unlockedThemes) && user.unlockedThemes.includes(themeId));
}

function ownsPieceSet(user, pieceSetId) {
  return pieceSetId === 'classic_staunton'
    || (Array.isArray(user.unlockedPieceSets) && user.unlockedPieceSets.includes(pieceSetId));
}

function unlockTheme(user, themeId) {
  const list = Array.isArray(user.unlockedThemes) ? user.unlockedThemes.slice() : ['emerald_green'];
  if (!list.includes(themeId)) list.push(themeId);
  user.unlockedThemes = list;
}

function unlockPieceSet(user, pieceSetId) {
  const list = Array.isArray(user.unlockedPieceSets) ? user.unlockedPieceSets.slice() : ['classic_staunton'];
  if (!list.includes(pieceSetId)) list.push(pieceSetId);
  user.unlockedPieceSets = list;
}

function chestReadyAt(user) {
  const last = Number(user.lastChestClaimAt) || 0;
  return last ? last + CHEST_COOLDOWN_MS : 0;
}

function utcDay(now) {
  return new Date(now).toISOString().slice(0, 10);
}

function practiceRewardsUsed(user, day) {
  return user.practiceRewardDay === day ? Number(user.practiceRewardsToday) || 0 : 0;
}

function blankUser({ id, name, phoneNumber, avatar, isGuest }) {
  return {
    id,
    name,
    phoneNumber: phoneNumber || '',
    avatar: avatar || '♚',
    rating: 1200,
    coins: 600,
    gems: 50,
    xp: 0,
    wins: 0,
    losses: 0,
    draws: 0,
    currentStreak: 0,
    bestStreak: 0,
    puzzlesSolved: 0,
    lastDailyBonusDate: '',
    unlockedThemes: ['emerald_green'],
    equippedThemeId: 'emerald_green',
    unlockedPieceSets: ['classic_staunton'],
    equippedPieceSetId: 'classic_staunton',
    eloHistory: [1150, 1170, 1160, 1185, 1200],
    isGuest: !!isGuest,
    clubId: null,
    lastChestClaimAt: 0,
    practiceRewardDay: '',
    practiceRewardsToday: 0,
    lastDailyPuzzleDate: '',
    shopDealsDay: '',
    shopDealsClaimed: [],
    settledGames: [],
    authToken: null,
    createdAt: new Date(),
    updatedAt: new Date(),
  };
}

function applyMatch(user, outcome, delta) {
  if (outcome === 'win') {
    user.wins += 1;
    user.coins += 100;
    user.xp += 80;
    user.rating = Math.max(400, user.rating + delta);
    user.currentStreak = (user.currentStreak || 0) + 1;
    user.bestStreak = Math.max(user.bestStreak || 0, user.currentStreak);
  } else if (outcome === 'draw') {
    user.draws += 1;
    user.coins += 30;
    user.xp += 30;
    user.rating = Math.max(400, user.rating + delta);
    user.currentStreak = 0;
  } else {
    user.losses += 1;
    user.coins += 10;
    user.xp += 15;
    user.rating = Math.max(400, user.rating + delta);
    user.currentStreak = 0;
  }

  const history = Array.isArray(user.eloHistory) ? user.eloHistory.slice() : [1200];
  history.push(user.rating);
  if (history.length > 15) history.shift();
  user.eloHistory = history;
  user.updatedAt = new Date();
}

async function saveUser(user) {
  memoryUsers.set(user.id, user);
  if (usersCollection) {
    const stored = { ...user };
    delete stored._id;
    await usersCollection.updateOne({ id: user.id }, { $set: stored }, { upsert: true });
  }
  return user;
}

async function findUserById(id) {
  if (!id) return null;
  if (usersCollection) {
    const doc = await usersCollection.findOne({ id });
    if (doc) {
      memoryUsers.set(doc.id, doc);
      return doc;
    }
  }
  return memoryUsers.get(id) || null;
}

async function findUserByToken(token) {
  if (!token || typeof token !== 'string' || token.length < 20) return null;
  for (const user of memoryUsers.values()) {
    if (user.authToken === token) return user;
  }
  if (usersCollection) {
    const doc = await usersCollection.findOne({ authToken: token });
    if (doc) {
      memoryUsers.set(doc.id, doc);
      return doc;
    }
  }
  return null;
}

function issueToken(user) {
  user.authToken = crypto.randomBytes(32).toString('hex');
  user.updatedAt = new Date();
  return user.authToken;
}

function readToken(req) {
  const header = req.headers.authorization || '';
  if (header.startsWith('Bearer ')) return header.slice(7).trim();
  return null;
}

async function requireUser(req, res) {
  const user = await findUserByToken(readToken(req));
  if (!user) {
    res.status(401).json({ success: false, message: 'Login required' });
    return null;
  }
  return user;
}

function allowAuthAttempt(req) {
  const ip = req.ip || req.socket.remoteAddress || 'local';
  const now = Date.now();
  const hit = authHits.get(ip) || { count: 0, reset: now + 60000 };
  if (now > hit.reset) {
    hit.count = 0;
    hit.reset = now + 60000;
  }
  hit.count += 1;
  authHits.set(ip, hit);
  return hit.count <= 30;
}

// Pending phone codes, keyed by the phone's digits. Only a hash of each code
// is kept.
const otpCodes = new Map();

function phoneDigits(value) {
  const digits = String(value || '').replace(/\D/g, '');
  return digits.length >= 6 && digits.length <= 15 ? digits : '';
}

function hashOtp(digits, code) {
  return crypto.createHash('sha256').update(`${digits}:${code}`).digest();
}

function phoneSignInEnabled() {
  return !!OTP_WEBHOOK_URL || OTP_DEV_MODE;
}

async function deliverOtp(phoneNumber, code) {
  if (!OTP_WEBHOOK_URL) return;
  const res = await fetch(OTP_WEBHOOK_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(OTP_WEBHOOK_TOKEN ? { Authorization: `Bearer ${OTP_WEBHOOK_TOKEN}` } : {}),
    },
    body: JSON.stringify({ phoneNumber, code, message: `Your Chess sign-in code is ${code}` }),
    signal: AbortSignal.timeout(8000),
  });
  if (!res.ok) throw new Error(`SMS gateway answered ${res.status}`);
}

// Checks a code once. A right code is used up; wrong ones count toward the
// limit, after which a new code has to be requested.
function checkOtp(digits, code, now) {
  const entry = otpCodes.get(digits);
  if (!entry || now > entry.expiresAt) {
    otpCodes.delete(digits);
    return 'expired';
  }
  if (entry.attempts >= OTP_MAX_ATTEMPTS) {
    otpCodes.delete(digits);
    return 'locked';
  }
  entry.attempts += 1;
  const given = hashOtp(digits, String(code || '').trim());
  if (!crypto.timingSafeEqual(given, entry.hash)) return 'wrong';
  otpCodes.delete(digits);
  return 'ok';
}

setInterval(() => {
  const now = Date.now();
  for (const [digits, entry] of otpCodes) {
    if (now > entry.expiresAt) otpCodes.delete(digits);
  }
  for (const [ip, hit] of authHits) {
    if (now > hit.reset) authHits.delete(ip);
  }
}, 60 * 1000).unref();

const TITLES = [
  'Grandmaster', 'Royal', 'Blitz', 'Shadow', 'Iron', 'Mystic',
  'Thunder', 'Golden', 'Crimson', 'Titan', 'Storm', 'Valkyrie',
  'Apex', 'Silent', 'Frozen', 'Dragon', 'Cyber', 'Noble',
  'Phantom', 'Cosmic', 'Solar', 'Lunar', 'Silver', 'Vanguard',
];

const NOUNS = [
  'Knight', 'King', 'Queen', 'Bishop', 'Rook', 'Pawn',
  'Gambit', 'Tactician', 'Master', 'Champion', 'Crusher',
  'Warrior', 'Strategist', 'Striker', 'Hunter', 'Sniper',
  'Monarch', 'Hero', 'Wizard', 'Ninja', 'General', 'Captain',
];

function generateRandomName() {
  const title = TITLES[Math.floor(Math.random() * TITLES.length)];
  const noun = NOUNS[Math.floor(Math.random() * NOUNS.length)];
  const num = Math.floor(100 + Math.random() * 900);
  return `${title}${noun}_${num}`;
}

async function initMongo() {
  try {
    const client = new MongoClient(MONGO_URI);
    await client.connect();
    db = client.db(DB_NAME);
    usersCollection = db.collection('users');
    clubsCollection = db.collection('clubs');

    await usersCollection.createIndex({ id: 1 }, { unique: true });
    await usersCollection.createIndex({ rating: -1 });
    await usersCollection.createIndex({ authToken: 1 }, { unique: true, sparse: true });
    await clubsCollection.createIndex({ id: 1 }, { unique: true });

    for (const user of memoryUsers.values()) {
      const stored = { ...user };
      delete stored._id;
      await usersCollection.updateOne({ id: user.id }, { $set: stored }, { upsert: true });
    }

    console.log(`[ChessServer] Connected to MongoDB database: ${DB_NAME}`);
    await seedDefaultClubs();
  } catch (err) {
    console.error('[ChessServer] MongoDB connection error:', err.message);
  }
}

async function seedDefaultClubs() {
  if (!clubsCollection) return;
  const count = await clubsCollection.countDocuments();
  if (count > 0) return;

  await clubsCollection.insertMany([
    {
      id: 'club_kings_gambit',
      name: "King's Gambit",
      badge: '👑',
      description: 'Elite competitive grandmasters striving for global top 100.',
      memberCount: 48,
      trophies: 28400,
      requiredElo: 1800,
      isPublic: true,
      createdAt: new Date(),
    },
    {
      id: 'club_shadow_knights',
      name: 'Shadow Knights',
      badge: '⚔️',
      description: 'Active rapid and blitz tournaments every weekend.',
      memberCount: 45,
      trophies: 24100,
      requiredElo: 1400,
      isPublic: true,
      createdAt: new Date(),
    },
    {
      id: 'club_checkmate_titans',
      name: 'Checkmate Titans',
      badge: '🛡️',
      description: 'Learn, climb ranks, and conquer the boards together.',
      memberCount: 39,
      trophies: 19800,
      requiredElo: 1200,
      isPublic: true,
      createdAt: new Date(),
    },
    {
      id: 'club_blitz_beasts',
      name: 'Blitz Beasts',
      badge: '⚡',
      description: '1-minute and 3-minute blitz specialists.',
      memberCount: 50,
      trophies: 31200,
      requiredElo: 1600,
      isPublic: false,
      createdAt: new Date(),
    },
  ]);
  console.log('[ChessServer] Seeded default chess clubs into MongoDB');
}

app.get('/api/health', (req, res) => {
  res.json({
    status: 'ok',
    uptime: process.uptime(),
    mongo: !!db,
    activeRooms: rooms.size,
    timestamp: new Date().toISOString(),
  });
});

app.post('/api/auth/guest', async (req, res) => {
  try {
    if (!allowAuthAttempt(req)) {
      return res.status(429).json({ success: false, message: 'Too many attempts. Try again shortly.' });
    }

    const nickname = cleanName(req.body?.nickname, '');
    const chosenName = !nickname || nickname.toLowerCase() === 'grandmaster' || nickname.toLowerCase() === 'royalknight'
      ? generateRandomName()
      : nickname;
    const user = blankUser({
      id: `guest_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`,
      name: chosenName,
      avatar: cleanAvatar(req.body?.avatar),
      isGuest: true,
    });
    const token = issueToken(user);
    await saveUser(user);
    res.json({ success: true, token, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error in /api/auth/guest:', err);
    res.status(500).json({ success: false, message: 'Internal server error creating guest' });
  }
});

app.post('/api/auth/otp/request', async (req, res) => {
  try {
    if (!allowAuthAttempt(req)) {
      return res.status(429).json({ success: false, message: 'Too many attempts. Try again shortly.' });
    }
    if (!phoneSignInEnabled()) {
      return res.status(503).json({
        success: false,
        message: 'Phone sign-in is not available yet. You can play as a guest.',
      });
    }

    const cleanPhone = String(req.body?.phoneNumber || '').trim().slice(0, 20);
    const digits = phoneDigits(cleanPhone);
    if (!digits) {
      return res.status(400).json({ success: false, message: 'Enter a valid phone number' });
    }

    const now = Date.now();
    const existing = otpCodes.get(digits);
    if (existing && now < existing.expiresAt && now - existing.sentAt < OTP_RESEND_MS) {
      return res.status(429).json({
        success: false,
        message: 'A code was just sent. Wait a moment before asking for another.',
        retryInMs: OTP_RESEND_MS - (now - existing.sentAt),
      });
    }

    const code = String(crypto.randomInt(0, 10 ** OTP_LENGTH)).padStart(OTP_LENGTH, '0');
    await deliverOtp(cleanPhone, code);
    otpCodes.set(digits, {
      hash: hashOtp(digits, code),
      expiresAt: now + OTP_TTL_MS,
      sentAt: now,
      attempts: 0,
    });

    const payload = { success: true, expiresInMs: OTP_TTL_MS, codeLength: OTP_LENGTH };
    if (OTP_DEV_MODE) payload.devCode = code;
    res.json(payload);
  } catch (err) {
    console.error('[ChessServer] Error in /api/auth/otp/request:', err.message);
    res.status(502).json({ success: false, message: 'Could not send the code. Try again.' });
  }
});

app.post('/api/auth/login', async (req, res) => {
  try {
    if (!allowAuthAttempt(req)) {
      return res.status(429).json({ success: false, message: 'Too many attempts. Try again shortly.' });
    }

    const cleanPhone = String(req.body?.phoneNumber || '').trim().slice(0, 20);
    const digits = phoneDigits(cleanPhone);
    if (!digits) {
      return res.status(400).json({ success: false, message: 'Enter a valid phone number' });
    }
    const check = checkOtp(digits, req.body?.otp, Date.now());
    if (check === 'wrong') {
      return res.status(400).json({ success: false, message: 'That code is not right. Check it and try again.' });
    }
    if (check !== 'ok') {
      return res.status(400).json({ success: false, message: 'That code has run out. Ask for a new one.' });
    }

    const userId = `phone_${digits}`;
    let user = null;
    if (usersCollection) {
      user = await usersCollection.findOne({ $or: [{ id: userId }, { phoneNumber: cleanPhone }] });
    }
    if (!user) user = memoryUsers.get(userId) || null;

    if (!user) {
      user = blankUser({
        id: userId,
        name: cleanName(req.body?.name, generateRandomName()),
        phoneNumber: cleanPhone,
        avatar: cleanAvatar(req.body?.avatar),
        isGuest: false,
      });
    } else {
      user.isGuest = false;
      user.phoneNumber = cleanPhone;
      user.updatedAt = new Date();
    }

    const token = issueToken(user);
    await saveUser(user);
    res.json({ success: true, token, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error in /api/auth/login:', err);
    res.status(500).json({ success: false, message: 'Internal server error in login' });
  }
});

app.get('/api/user/profile/:id', async (req, res) => {
  try {
    const user = await findUserById(req.params.id);
    if (!user) return res.status(404).json({ success: false, message: 'User not found' });
    const viewer = await findUserByToken(readToken(req));
    const payload = publicUser(user);
    if (!viewer || viewer.id !== user.id) delete payload.phoneNumber;
    res.json({ success: true, user: payload });
  } catch (err) {
    console.error('[ChessServer] Error fetching user profile:', err);
    res.status(500).json({ success: false, message: 'Error fetching profile' });
  }
});

app.post('/api/user/profile', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;

    if (req.body?.name) user.name = cleanName(req.body.name, user.name);
    if (req.body?.avatar) user.avatar = cleanAvatar(req.body.avatar);
    // Only something the player owns can be equipped.
    if (req.body?.equippedThemeId) {
      const themeId = cleanKey(req.body.equippedThemeId, '');
      if (themeId && ownsTheme(user, themeId)) user.equippedThemeId = themeId;
    }
    if (req.body?.equippedPieceSetId) {
      const pieceSetId = cleanKey(req.body.equippedPieceSetId, '');
      if (pieceSetId && ownsPieceSet(user, pieceSetId)) user.equippedPieceSetId = pieceSetId;
    }
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error updating profile:', err);
    res.status(500).json({ success: false, message: 'Error updating profile' });
  }
});

// Everything below changes coins or gems. The server checks the price and
// the balance and sends back the whole profile, which the app then shows, so
// the phone and the server always agree.
function walletError(res, status, code, message, user) {
  return res.status(status).json({ success: false, code, message, user: publicUser(user) });
}

app.post('/api/user/themes/buy', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const themeId = cleanKey(req.body?.themeId, '');
    if (!themeId || !Object.prototype.hasOwnProperty.call(THEME_PRICES, themeId)) {
      return walletError(res, 404, 'unknown_item', 'That theme does not exist', user);
    }
    if (!ownsTheme(user, themeId)) {
      const price = THEME_PRICES[themeId];
      if ((user.coins || 0) < price) {
        return walletError(res, 400, 'not_enough_coins', 'Not enough coins', user);
      }
      user.coins -= price;
      unlockTheme(user, themeId);
    }
    user.equippedThemeId = themeId;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error buying theme:', err);
    res.status(500).json({ success: false, message: 'Error buying theme' });
  }
});

app.post('/api/user/piece-sets/buy', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const pieceSetId = cleanKey(req.body?.pieceSetId, '');
    if (!pieceSetId || !Object.prototype.hasOwnProperty.call(PIECE_SET_PRICES, pieceSetId)) {
      return walletError(res, 404, 'unknown_item', 'That piece set does not exist', user);
    }
    if (!ownsPieceSet(user, pieceSetId)) {
      const price = PIECE_SET_PRICES[pieceSetId];
      if ((user.coins || 0) < price) {
        return walletError(res, 400, 'not_enough_coins', 'Not enough coins', user);
      }
      user.coins -= price;
      unlockPieceSet(user, pieceSetId);
    }
    user.equippedPieceSetId = pieceSetId;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error buying piece set:', err);
    res.status(500).json({ success: false, message: 'Error buying piece set' });
  }
});

app.post('/api/shop/buy', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const offerId = cleanKey(req.body?.offerId, '');
    const offer = offerId && Object.prototype.hasOwnProperty.call(SHOP_OFFERS, offerId) ? SHOP_OFFERS[offerId] : null;
    if (!offer) {
      return walletError(res, 404, 'unknown_item', 'That offer does not exist', user);
    }

    const day = utcDay(Date.now());
    const claimed = user.shopDealsDay === day && Array.isArray(user.shopDealsClaimed)
      ? user.shopDealsClaimed.slice()
      : [];
    if (offer.daily && claimed.includes(offerId)) {
      return walletError(res, 409, 'already_claimed', 'You already took this deal today', user);
    }
    if ((offer.priceGems || 0) > (user.gems || 0)) {
      return walletError(res, 400, 'not_enough_gems', 'Not enough gems', user);
    }
    if ((offer.priceCoins || 0) > (user.coins || 0)) {
      return walletError(res, 400, 'not_enough_coins', 'Not enough coins', user);
    }

    user.gems = (user.gems || 0) - (offer.priceGems || 0) + (offer.gemsReward || 0);
    user.coins = (user.coins || 0) - (offer.priceCoins || 0) + (offer.coinsReward || 0);
    if (offer.unlockThemeId) {
      unlockTheme(user, offer.unlockThemeId);
      user.equippedThemeId = offer.unlockThemeId;
    }
    if (offer.unlockAvatar) user.avatar = offer.unlockAvatar;
    if (offer.daily) {
      claimed.push(offerId);
      user.shopDealsDay = day;
      user.shopDealsClaimed = claimed;
    }
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error buying shop offer:', err);
    res.status(500).json({ success: false, message: 'Error buying offer' });
  }
});

// Daily login bonus: once per UTC day.
app.post('/api/user/daily-bonus/claim', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const day = utcDay(Date.now());
    if (user.lastDailyBonusDate === day) {
      return walletError(res, 409, 'already_claimed', 'You already took today\'s bonus', user);
    }
    user.coins = (user.coins || 0) + DAILY_BONUS_REWARD.coins;
    user.xp = (user.xp || 0) + DAILY_BONUS_REWARD.xp;
    user.lastDailyBonusDate = day;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, reward: { ...DAILY_BONUS_REWARD }, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error claiming daily bonus:', err);
    res.status(500).json({ success: false, message: 'Error claiming bonus' });
  }
});

// Daily puzzle reward. The puzzle is solved on the phone, so the server can
// only make sure it pays once per UTC day.
app.post('/api/user/daily-puzzle/claim', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const day = utcDay(Date.now());
    if (user.lastDailyPuzzleDate === day) {
      return walletError(res, 409, 'already_claimed', 'You already took today\'s puzzle reward', user);
    }
    user.coins = (user.coins || 0) + DAILY_PUZZLE_REWARD.coins;
    user.xp = (user.xp || 0) + DAILY_PUZZLE_REWARD.xp;
    user.puzzlesSolved = (user.puzzlesSolved || 0) + 1;
    user.lastDailyPuzzleDate = day;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, reward: { ...DAILY_PUZZLE_REWARD }, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error claiming puzzle reward:', err);
    res.status(500).json({ success: false, message: 'Error claiming puzzle reward' });
  }
});

// Results of games played only on the phone (vs the bot, pass and play).
// The server never saw these moves, so it cannot trust who won. They are
// unrated: rating, wins, losses, draws and streaks only change from online
// games that the server refereed move by move. Bot games earn capped
// practice coins and XP; pass and play earns nothing.
app.post('/api/user/match-result', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;

    const gameKey = String(req.body?.clientGameId || '').trim().slice(0, 80);
    const settled = Array.isArray(user.settledGames) ? user.settledGames : [];
    const now = Date.now();
    const day = utcDay(now);
    const left = () => Math.max(0, PRACTICE_REWARDS_PER_DAY - practiceRewardsUsed(user, day));
    if (gameKey && settled.includes(gameKey)) {
      return res.json({
        success: true,
        duplicate: true,
        rated: false,
        reward: { coins: 0, xp: 0 },
        practiceRewardsLeft: left(),
        user: publicUser(user),
      });
    }

    const isDraw = req.body?.isDraw === true;
    const isWin = req.body?.isWin === true && !isDraw;
    const outcome = isDraw ? 'draw' : isWin ? 'win' : 'loss';
    const mode = req.body?.mode === 'passAndPlay' ? 'passAndPlay' : 'vsBot';

    let reward = { coins: 0, xp: 0 };
    if (mode === 'vsBot' && left() > 0) {
      reward = { ...PRACTICE_REWARDS[outcome] };
      user.coins = (user.coins || 0) + reward.coins;
      user.xp = (user.xp || 0) + reward.xp;
      user.practiceRewardsToday = practiceRewardsUsed(user, day) + 1;
      user.practiceRewardDay = day;
    }
    if (gameKey) {
      settled.push(gameKey);
      if (settled.length > 40) settled.shift();
      user.settledGames = settled;
    }
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({
      success: true,
      rated: false,
      ratingDelta: 0,
      reward,
      practiceRewardsLeft: left(),
      user: publicUser(user),
    });
  } catch (err) {
    console.error('[ChessServer] Error recording match result:', err);
    res.status(500).json({ success: false, message: 'Error recording match' });
  }
});

app.post('/api/user/chest/claim', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;

    const now = Date.now();
    const readyAt = chestReadyAt(user);
    if (readyAt && now < readyAt) {
      return res.status(429).json({
        success: false,
        message: 'Chest is not ready yet',
        nextChestAt: readyAt,
        user: publicUser(user),
      });
    }

    // With MongoDB, claim with a conditional write so two quick taps (or two
    // server processes) cannot both pay out.
    if (usersCollection) {
      const result = await usersCollection.updateOne(
        {
          id: user.id,
          $or: [
            { lastChestClaimAt: { $exists: false } },
            { lastChestClaimAt: { $lte: now - CHEST_COOLDOWN_MS } },
          ],
        },
        { $set: { lastChestClaimAt: now } },
      );
      if (result.modifiedCount !== 1) {
        const fresh = await findUserById(user.id);
        return res.status(429).json({
          success: false,
          message: 'Chest is not ready yet',
          nextChestAt: chestReadyAt(fresh || user),
          user: publicUser(fresh || user),
        });
      }
    }

    user.lastChestClaimAt = now;
    user.coins = (user.coins || 0) + CHEST_REWARD.coins;
    user.gems = (user.gems || 0) + CHEST_REWARD.gems;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({
      success: true,
      reward: { ...CHEST_REWARD },
      nextChestAt: chestReadyAt(user),
      user: publicUser(user),
    });
  } catch (err) {
    console.error('[ChessServer] Error claiming chest:', err);
    res.status(500).json({ success: false, message: 'Error claiming chest' });
  }
});

app.get('/api/community/leaderboard', async (req, res) => {
  try {
    let topUsers = [];
    if (usersCollection) {
      topUsers = await usersCollection
        .find({})
        .sort({ rating: -1 })
        .limit(50)
        .project({ _id: 0, id: 1, name: 1, avatar: 1, rating: 1, wins: 1, losses: 1, draws: 1 })
        .toArray();
    } else {
      topUsers = [...memoryUsers.values()]
        .sort((a, b) => b.rating - a.rating)
        .slice(0, 50)
        .map((user) => ({
          id: user.id,
          name: user.name,
          avatar: user.avatar,
          rating: user.rating,
          wins: user.wins,
          losses: user.losses,
          draws: user.draws,
        }));
    }
    res.json({ success: true, leaderboard: topUsers });
  } catch (err) {
    console.error('[ChessServer] Error fetching leaderboard:', err);
    res.status(500).json({ success: false, message: 'Error fetching leaderboard' });
  }
});

app.get('/api/community/clubs', async (req, res) => {
  try {
    let clubs = [];
    if (clubsCollection) {
      clubs = await clubsCollection.find({}).sort({ trophies: -1 }).project({ _id: 0 }).toArray();
    }
    res.json({ success: true, clubs });
  } catch (err) {
    console.error('[ChessServer] Error fetching clubs:', err);
    res.status(500).json({ success: false, message: 'Error fetching clubs' });
  }
});

app.post('/api/community/clubs', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const name = cleanName(req.body?.name, '');
    if (!name) return res.status(400).json({ success: false, message: 'Missing club name' });
    if ((user.coins || 0) < CLUB_COST) {
      return res.status(400).json({ success: false, message: 'Not enough coins' });
    }
    if (!clubsCollection && !db) {
      // Still allow the in-memory path when MongoDB is down.
    }

    const newClub = {
      id: `club_${Date.now()}_${crypto.randomBytes(2).toString('hex')}`,
      name,
      badge: cleanAvatar(req.body?.badge || '🛡️'),
      description: String(req.body?.description || 'New Chess Club').replace(/\s+/g, ' ').trim().slice(0, 140) || 'New Chess Club',
      memberCount: 1,
      trophies: 1200,
      requiredElo: Math.max(0, Math.min(3000, Number(req.body?.requiredElo) || 1200)),
      isPublic: req.body?.isPublic !== false,
      ownerId: user.id,
      createdAt: new Date(),
    };

    if (clubsCollection) await clubsCollection.insertOne({ ...newClub });
    user.coins -= CLUB_COST;
    user.clubId = newClub.id;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, club: newClub, user: publicUser(user) });
  } catch (err) {
    console.error('[ChessServer] Error creating club:', err);
    res.status(500).json({ success: false, message: 'Error creating club' });
  }
});

app.post('/api/community/clubs/join', async (req, res) => {
  try {
    const user = await requireUser(req, res);
    if (!user) return;
    const clubId = String(req.body?.clubId || '').trim();
    if (!clubId) return res.status(400).json({ success: false, message: 'Missing club id' });

    let club = null;
    if (clubsCollection) club = await clubsCollection.findOne({ id: clubId });
    if (!club) return res.status(404).json({ success: false, message: 'Club not found' });
    if ((user.rating || 0) < (club.requiredElo || 0)) {
      return res.status(403).json({ success: false, message: 'Rating too low for this club' });
    }

    if (user.clubId && user.clubId !== club.id) {
      await clubsCollection.updateOne({ id: user.clubId, memberCount: { $gt: 0 } }, { $inc: { memberCount: -1 } });
    }
    if (user.clubId !== club.id) {
      await clubsCollection.updateOne({ id: club.id }, { $inc: { memberCount: 1 } });
    }
    user.clubId = club.id;
    user.updatedAt = new Date();
    await saveUser(user);
    res.json({ success: true, user: publicUser(user), clubId: club.id });
  } catch (err) {
    console.error('[ChessServer] Error joining club:', err);
    res.status(500).json({ success: false, message: 'Error joining club' });
  }
});

class Room {
  constructor(code, timeControl) {
    this.code = code;
    this.timeControl = timeControl;
    this.chess = new Chess();
    this.white = null;
    this.black = null;
    this.turn = 'white';
    this.started = false;
    this.isGameOver = false;
    this.drawOfferBy = null;
    this.rematchFrom = null;
    this.timer = null;
    this.turnStartedAt = 0;
    this.settlePromise = Promise.resolve();
    this.rated = false;
  }

  activePlayer() {
    return this.turn === 'white' ? this.white : this.black;
  }

  stopClock() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }

  beginTurn() {
    const active = this.activePlayer();
    this.turnStartedAt = Date.now();
    if (active) active.timeAtTurnStartMs = active.timeMs;
  }

  commitElapsed() {
    if (this.isGameOver || this.timeControl <= 0 || !this.turnStartedAt) return;
    const active = this.activePlayer();
    if (!active) return;
    const elapsed = Date.now() - this.turnStartedAt;
    active.timeMs = Math.max(0, active.timeAtTurnStartMs - elapsed);
    if (active.timeMs <= 0) {
      this.finish('timeout', this.turn === 'white' ? 'black' : 'white');
    }
  }

  startClock() {
    this.stopClock();
    this.beginTurn();
    if (this.timeControl <= 0) return;
    this.timer = setInterval(() => this.commitElapsed(), 200);
  }

  timePayload() {
    return {
      whiteTime: this.white ? secondsLeft(this.white.timeMs) : 0,
      blackTime: this.black ? secondsLeft(this.black.timeMs) : 0,
    };
  }

  send(player, message) {
    if (!player || !player.ws || player.ws.readyState !== WebSocket.OPEN) return;
    try {
      player.ws.send(JSON.stringify(message));
    } catch (err) {
      console.error('[ChessServer] Send failed:', err.message);
    }
  }

  broadcast(message) {
    this.send(this.white, message);
    this.send(this.black, message);
  }

  sendGameStart() {
    this.started = true;
    this.isGameOver = false;
    this.drawOfferBy = null;
    this.rematchFrom = null;
    this.rated = isRatedPairing(this.white, this.black);
    this.startClock();
    const baseInfo = {
      type: 'game_start',
      rated: this.rated,
      roomCode: this.code,
      white: this.white ? this.white.name : 'White Player',
      black: this.black ? this.black.name : 'Black Player',
      timeControl: this.timeControl,
      ...this.timePayload(),
      turn: 'white',
      fen: this.chess.fen(),
    };

    this.send(this.white, {
      ...baseInfo,
      yourColor: 'white',
      yourName: this.white.name,
      opponentName: this.black ? this.black.name : 'Opponent',
    });
    this.send(this.black, {
      ...baseInfo,
      yourColor: 'black',
      yourName: this.black.name,
      opponentName: this.white ? this.white.name : 'Opponent',
    });
  }

  finish(reason, winner) {
    if (this.isGameOver) return this.settlePromise;
    this.isGameOver = true;
    this.drawOfferBy = null;
    this.stopClock();
    this.settlePromise = this.settleAndNotify(reason, winner);
    return this.settlePromise;
  }

  async settleAndNotify(reason, winner) {
    // Take the seats now: a rematch swaps this.white and this.black, and it
    // must never land between the two saves below and settle one player twice.
    const white = this.white;
    const black = this.black;
    const rated = this.rated;
    const times = this.timePayload();
    let whiteStats = { persisted: false, rated: false };
    let blackStats = { persisted: false, rated: false };
    if (rated) {
      whiteStats = await settlePlayer(white, black?.rating || 1200, outcomeFor('white', winner));
      blackStats = await settlePlayer(black, white?.rating || 1200, outcomeFor('black', winner));
    }
    const base = {
      type: 'game_over',
      reason,
      winner,
      authoritative: true,
      rated,
      ...times,
    };
    this.send(white, { ...base, ...whiteStats });
    this.send(black, { ...base, ...blackStats });
  }

  resetForRematch() {
    const previousWhite = this.white;
    const previousBlack = this.black;
    if (!previousWhite || !previousBlack) return;

    previousWhite.ws.playerColor = 'black';
    previousBlack.ws.playerColor = 'white';
    this.white = { ...previousBlack, timeMs: this.timeControl * 1000, timeAtTurnStartMs: this.timeControl * 1000 };
    this.black = { ...previousWhite, timeMs: this.timeControl * 1000, timeAtTurnStartMs: this.timeControl * 1000 };
    this.chess = new Chess();
    this.turn = 'white';
    this.sendGameStart();
  }

  destroy() {
    this.stopClock();
    rooms.delete(this.code);
  }
}

// Rated games change rating, wins and coins. Both seats must belong to
// accounts that signed in with a phone number: free guest accounts can be
// made without limit, so a game with a guest in it would let one player farm
// rating and coins by beating throwaway guests. Guests still play, unrated.
function isRatedPairing(white, black) {
  if (!white?.userId || !black?.userId) return false;
  if (white.isGuest || black.isGuest) return false;
  return white.userId !== black.userId;
}

function outcomeFor(color, winner) {
  if (!winner) return 'draw';
  return winner === color ? 'win' : 'loss';
}

// Tests only: slows each save down so a test can land a rematch mid-save.
const SETTLE_TEST_DELAY_MS = process.env.NODE_ENV === 'test'
  ? Math.max(0, Number(process.env.SETTLE_TEST_DELAY_MS) || 0)
  : 0;

async function settlePlayer(player, opponentRating, outcome) {
  if (!player?.userId) return { persisted: false, rated: false };
  if (SETTLE_TEST_DELAY_MS) await new Promise((resolve) => setTimeout(resolve, SETTLE_TEST_DELAY_MS));
  const user = await findUserById(player.userId);
  if (!user) return { persisted: false, rated: false };
  const score = outcome === 'win' ? 1 : outcome === 'draw' ? 0.5 : 0;
  const delta = eloDelta(user.rating || 1200, opponentRating || 1200, score);
  applyMatch(user, outcome, delta);
  await saveUser(user);
  player.rating = user.rating;
  return { persisted: true, rated: true, ratingDelta: delta, ...publicUser(user) };
}

function generateRoomCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  do {
    code = 'CHESS-';
    for (let i = 0; i < 5; i += 1) {
      code += chars.charAt(Math.floor(Math.random() * chars.length));
    }
  } while (rooms.has(code));
  return code;
}

function removeFromQueue(ws) {
  const index = matchmakingQueue.findIndex((entry) => entry.ws === ws);
  if (index !== -1) matchmakingQueue.splice(index, 1);
}

function seatPlayer(ws, name, user, timeControl) {
  return {
    ws,
    name,
    userId: user?.id || null,
    isGuest: !user || !!user.isGuest,
    rating: user?.rating || 1200,
    timeMs: timeControl * 1000,
    timeAtTurnStartMs: timeControl * 1000,
  };
}

function releaseSocket(ws, { forfeit }) {
  const room = ws.currentRoom;
  if (!room) return Promise.resolve();
  const color = ws.playerColor;
  let pending = Promise.resolve();
  if (forfeit && room.started && !room.isGameOver) {
    pending = room.finish('disconnect', color === 'white' ? 'black' : 'white');
  }
  return pending.finally(() => {
    if (color === 'white' && room.white?.ws === ws) room.white = null;
    if (color === 'black' && room.black?.ws === ws) room.black = null;
    if (ws.currentRoom === room) {
      ws.currentRoom = null;
      ws.playerColor = null;
    }
    if (!room.white && !room.black) room.destroy();
    else if (!room.started) room.destroy();
  });
}

function promotionFor(chess, from, to, requested) {
  const piece = chess.get(from);
  if (!piece || piece.type !== 'p' || !isSquare(to)) return undefined;
  const lastRank = (piece.color === 'w' && to[1] === '8') || (piece.color === 'b' && to[1] === '1');
  if (!lastRank) return undefined;
  const letter = String(requested || 'q').toLowerCase().charAt(0);
  return 'qrbn'.includes(letter) ? letter : 'q';
}

function endReason(chess) {
  if (chess.isCheckmate()) {
    return { reason: 'checkmate', winner: chess.turn() === 'w' ? 'black' : 'white' };
  }
  if (chess.isStalemate()) return { reason: 'stalemate', winner: null };
  if (chess.isThreefoldRepetition()) return { reason: 'threefold', winner: null };
  if (chess.isInsufficientMaterial()) return { reason: 'insufficient_material', winner: null };
  if (chess.isDrawByFiftyMoves()) return { reason: 'fifty_move', winner: null };
  if (chess.isDraw()) return { reason: 'draw', winner: null };
  return null;
}

wss.on('connection', (ws) => {
  ws.currentRoom = null;
  ws.playerColor = null;
  ws.playerName = 'Player';
  ws.userId = null;

  let chain = Promise.resolve();
  ws.on('message', (data) => {
    chain = chain.then(async () => {
      if (Buffer.byteLength(data) > 8192) return;
      const msg = JSON.parse(data.toString());
      await handleMessage(ws, msg);
    }).catch((err) => {
      console.error('[ChessServer] Error handling message:', err);
    });
  });

  ws.on('close', () => {
    removeFromQueue(ws);
    releaseSocket(ws, { forfeit: true });
  });

  async function handleMessage(socket, msg) {
    switch (msg.type) {
      case 'create_room': {
        if (socket.currentRoom?.started && !socket.currentRoom.isGameOver) {
          socket.send(JSON.stringify({ type: 'error', message: 'You are already in a game.' }));
          return;
        }
        await releaseSocket(socket, { forfeit: false });
        removeFromQueue(socket);

        const roomCode = generateRoomCode();
        const timeControl = cleanTime(msg.timeControl);
        const playerName = cleanName(msg.playerName, 'Player 1');
        const user = await findUserByToken(msg.token);
        let hostColor = msg.colorPreference;
        if (hostColor !== 'white' && hostColor !== 'black') {
          hostColor = Math.random() < 0.5 ? 'white' : 'black';
        }

        const room = new Room(roomCode, timeControl);
        rooms.set(roomCode, room);
        socket.currentRoom = room;
        socket.playerColor = hostColor;
        socket.playerName = user?.name || playerName;
        socket.userId = user?.id || null;
        const player = seatPlayer(socket, socket.playerName, user, timeControl);
        if (hostColor === 'white') room.white = player;
        else room.black = player;

        socket.send(JSON.stringify({
          type: 'room_created',
          roomCode,
          assignedColor: hostColor,
          timeControl,
        }));
        break;
      }

      case 'join_room': {
        const roomCode = String(msg.roomCode || '').trim().toUpperCase();
        const room = rooms.get(roomCode);
        if (!room || !/^CHESS-[A-Z0-9]{4,8}$/.test(roomCode)) {
          socket.send(JSON.stringify({ type: 'error', message: `Room "${roomCode}" not found.` }));
          return;
        }
        if (socket.currentRoom === room) {
          socket.send(JSON.stringify({ type: 'error', message: 'You are already in this room.' }));
          return;
        }
        if (socket.currentRoom) {
          await releaseSocket(socket, {
            forfeit: socket.currentRoom.started && !socket.currentRoom.isGameOver,
          });
        }
        if (!rooms.has(roomCode) || room.started || (room.white && room.black)) {
          socket.send(JSON.stringify({ type: 'error', message: 'Room is already full.' }));
          return;
        }

        const guestColor = room.white ? 'black' : 'white';
        const heldSeat = seatPlayer(socket, cleanName(msg.playerName, 'Player 2'), null, room.timeControl);
        if (guestColor === 'white') room.white = heldSeat;
        else room.black = heldSeat;
        socket.currentRoom = room;
        socket.playerColor = guestColor;
        removeFromQueue(socket);

        const user = await findUserByToken(msg.token);
        const other = guestColor === 'white' ? room.black : room.white;
        if (user && other?.userId && other.userId === user.id) {
          if (guestColor === 'white') room.white = null;
          else room.black = null;
          socket.currentRoom = null;
          socket.playerColor = null;
          socket.send(JSON.stringify({ type: 'error', message: 'You are already in this room.' }));
          return;
        }

        socket.playerName = user?.name || heldSeat.name;
        socket.userId = user?.id || null;
        const player = seatPlayer(socket, socket.playerName, user, room.timeControl);
        if (guestColor === 'white') room.white = player;
        else room.black = player;
        if (room.white && room.black && !room.started) room.sendGameStart();
        break;
      }

      case 'quick_match': {
        if (socket.currentRoom?.started && !socket.currentRoom.isGameOver) {
          socket.send(JSON.stringify({ type: 'error', message: 'You are already in a game.' }));
          return;
        }
        await releaseSocket(socket, { forfeit: false });
        removeFromQueue(socket);

        const timeControl = cleanTime(msg.timeControl);
        const user = await findUserByToken(msg.token);
        const playerName = user?.name || cleanName(msg.playerName, 'Player');
        const matchIdx = matchmakingQueue.findIndex((entry) => (
          entry.timeControl === timeControl
          && entry.ws.readyState === WebSocket.OPEN
          && entry.ws !== socket
          && (!user || entry.userId !== user.id)
        ));

        if (matchIdx === -1) {
          matchmakingQueue.push({
            ws: socket,
            timeControl,
            playerName,
            userId: user?.id || null,
            user,
          });
          socket.send(JSON.stringify({ type: 'searching_match', message: 'Searching for opponent...' }));
          return;
        }

        const opponent = matchmakingQueue.splice(matchIdx, 1)[0];
        const roomCode = generateRoomCode();
        const room = new Room(roomCode, timeControl);
        rooms.set(roomCode, room);
        const hostIsWhite = Math.random() < 0.5;

        socket.currentRoom = room;
        socket.playerColor = hostIsWhite ? 'white' : 'black';
        socket.playerName = playerName;
        socket.userId = user?.id || null;
        opponent.ws.currentRoom = room;
        opponent.ws.playerColor = hostIsWhite ? 'black' : 'white';
        opponent.ws.playerName = opponent.playerName;
        opponent.ws.userId = opponent.userId;

        const playerObj = seatPlayer(socket, playerName, user, timeControl);
        const opponentObj = seatPlayer(opponent.ws, opponent.playerName, opponent.user, timeControl);
        if (hostIsWhite) {
          room.white = playerObj;
          room.black = opponentObj;
        } else {
          room.white = opponentObj;
          room.black = playerObj;
        }
        room.sendGameStart();
        break;
      }

      case 'make_move': {
        const room = socket.currentRoom;
        if (!room || !room.started || room.isGameOver) return;
        if (room.turn !== socket.playerColor) {
          socket.send(JSON.stringify({ type: 'error', message: 'Not your turn.' }));
          return;
        }

        room.commitElapsed();
        if (room.isGameOver) return;
        if (!isSquare(msg.from) || !isSquare(msg.to)) {
          socket.send(JSON.stringify({
            type: 'move_rejected',
            message: 'Illegal move',
            fen: room.chess.fen(),
          }));
          return;
        }

        const promotion = promotionFor(room.chess, msg.from, msg.to, msg.promotion);
        let move = null;
        try {
          move = room.chess.move({ from: msg.from, to: msg.to, promotion });
        } catch (_) {
          move = null;
        }
        if (!move) {
          socket.send(JSON.stringify({
            type: 'move_rejected',
            message: 'Illegal move',
            fen: room.chess.fen(),
          }));
          return;
        }

        room.drawOfferBy = null;
        room.turn = room.chess.turn() === 'w' ? 'white' : 'black';
        room.beginTurn();
        room.broadcast({
          type: 'move_made',
          byColor: socket.playerColor,
          from: move.from,
          to: move.to,
          promotion: move.promotion || null,
          san: move.san,
          uci: `${move.from}${move.to}${move.promotion || ''}`,
          fen: room.chess.fen(),
          turn: room.turn,
          ...room.timePayload(),
        });

        const ended = endReason(room.chess);
        if (ended) room.finish(ended.reason, ended.winner);
        break;
      }

      case 'offer_draw': {
        const room = socket.currentRoom;
        if (!room || !room.started || room.isGameOver) return;
        room.drawOfferBy = socket.playerColor;
        const opponent = socket.playerColor === 'white' ? room.black : room.white;
        room.send(opponent, { type: 'draw_offered', by: socket.playerColor });
        break;
      }

      case 'accept_draw': {
        const room = socket.currentRoom;
        if (!room || !room.started || room.isGameOver) return;
        if (!room.drawOfferBy || room.drawOfferBy === socket.playerColor) return;
        room.finish('draw_agreed', null);
        break;
      }

      case 'decline_draw': {
        const room = socket.currentRoom;
        if (!room || !room.drawOfferBy || room.drawOfferBy === socket.playerColor) return;
        const offerer = room.drawOfferBy === 'white' ? room.white : room.black;
        room.drawOfferBy = null;
        room.send(offerer, { type: 'draw_declined' });
        break;
      }

      case 'resign': {
        const room = socket.currentRoom;
        if (!room || !room.started || room.isGameOver) return;
        const winner = socket.playerColor === 'white' ? 'black' : 'white';
        room.finish('resignation', winner);
        break;
      }

      case 'game_over_client':
        // The server decides the result from the position, the clock, or a resignation.
        break;

      case 'rematch_request': {
        const room = socket.currentRoom;
        if (!room || !room.isGameOver) return;
        room.rematchFrom = socket.playerColor;
        const opponent = socket.playerColor === 'white' ? room.black : room.white;
        room.send(opponent, { type: 'rematch_requested', by: socket.playerColor });
        break;
      }

      case 'rematch_accept': {
        const room = socket.currentRoom;
        if (!room || !room.isGameOver) return;
        if (!room.rematchFrom || room.rematchFrom === socket.playerColor) return;
        // Wait until the last game's result is saved before the seats swap.
        await room.settlePromise;
        if (socket.currentRoom !== room || !room.isGameOver) return;
        if (!room.rematchFrom || room.rematchFrom === socket.playerColor) return;
        if (!room.white || !room.black) return;
        room.resetForRematch();
        break;
      }

      default:
        break;
    }
  }
});

server.listen(PORT, async () => {
  console.log(`[ChessServer] Running on port ${PORT} (HTTP REST API + WebSockets)`);
  await initMongo();
});
