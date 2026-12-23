const http = require('http');
const assert = require('assert');
const { spawn } = require('child_process');
const { WebSocket } = require('ws');

const PORT = 18999;
const serverProc = spawn('node', ['server.js'], {
  cwd: `${__dirname}/..`,
  env: {
    ...process.env,
    PORT: String(PORT),
    DB_NAME: 'chess_db_test',
    CHEST_COOLDOWN_MS: '1500',
    PRACTICE_REWARDS_PER_DAY: '3',
    OTP_DEV_MODE: '1',
    OTP_RESEND_MS: '0',
    OTP_WEBHOOK_URL: '',
    NODE_ENV: 'test',
    SETTLE_TEST_DELAY_MS: '150',
  },
});

serverProc.stderr.on('data', (data) => {
  process.stderr.write(data);
});

function track(ws) {
  const queue = [];
  const waiters = [];
  ws.on('message', (data) => {
    const message = JSON.parse(data.toString());
    if (waiters.length > 0) waiters.shift()(message);
    else queue.push(message);
  });
  return {
    next() {
      if (queue.length > 0) return Promise.resolve(queue.shift());
      return new Promise((resolve) => waiters.push(resolve));
    },
    get pending() {
      return queue.length;
    },
  };
}

function post(path, body, token) {
  return new Promise((resolve, reject) => {
    const data = JSON.stringify(body);
    const req = http.request({
      hostname: '127.0.0.1',
      port: PORT,
      path,
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(data),
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
    }, (res) => {
      let raw = '';
      res.on('data', (chunk) => {
        raw += chunk;
      });
      res.on('end', () => {
        resolve({ status: res.statusCode, body: raw ? JSON.parse(raw) : {} });
      });
    });
    req.on('error', reject);
    req.write(data);
    req.end();
  });
}

function get(path) {
  return new Promise((resolve, reject) => {
    http.get({ hostname: '127.0.0.1', port: PORT, path }, (res) => {
      let raw = '';
      res.on('data', (chunk) => {
        raw += chunk;
      });
      res.on('end', () => resolve({ status: res.statusCode, body: raw ? JSON.parse(raw) : {} }));
    }).on('error', reject);
  });
}

async function openSocket() {
  const ws = new WebSocket(`ws://127.0.0.1:${PORT}`);
  await new Promise((resolve, reject) => {
    ws.once('open', resolve);
    ws.once('error', reject);
  });
  return { ws, inbox: track(ws) };
}

async function runTest() {
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('Server did not start')), 8000);
    const onData = (data) => {
      if (data.toString().includes('Running on port')) {
        clearTimeout(timer);
        serverProc.stdout.off('data', onData);
        resolve();
      }
    };
    serverProc.stdout.on('data', onData);
  });

  const noCode = await post('/api/auth/login', { phoneNumber: '555123', otp: '1234' });
  assert.strictEqual(noCode.status, 400);
  console.log('✓ The old fixed code 1234 no longer signs anyone in');

  const badPhone = await post('/api/auth/otp/request', { phoneNumber: 'abc' });
  assert.strictEqual(badPhone.status, 400);
  console.log('✓ A code is only sent to a real-looking phone number');

  const sent = await post('/api/auth/otp/request', { phoneNumber: '555123' });
  assert.strictEqual(sent.status, 200);
  assert.match(sent.body.devCode, /^\d{6}$/);
  const code = sent.body.devCode;
  const wrongCode = code === '000000' ? '111111' : '000000';
  const wrongOtp = await post('/api/auth/login', { phoneNumber: '555123', otp: wrongCode });
  assert.strictEqual(wrongOtp.status, 400);
  assert.ok(!/\d{4,}/.test(wrongOtp.body.message), 'error must not reveal a code');
  console.log('✓ A wrong code is refused without revealing the right one');

  const login = await post('/api/auth/login', { phoneNumber: '555123', otp: code, name: 'Ada' });
  assert.strictEqual(login.status, 200);
  assert.ok(login.body.token);
  assert.strictEqual(login.body.user.name, 'Ada');
  assert.strictEqual(login.body.user.coins, 600);
  const token = login.body.token;
  console.log('✓ The texted code signs in and issues a session token');

  const reused = await post('/api/auth/login', { phoneNumber: '555123', otp: code });
  assert.strictEqual(reused.status, 400);
  console.log('✓ A code works only once');

  const lockSent = await post('/api/auth/otp/request', { phoneNumber: '555777' });
  const lockCode = lockSent.body.devCode;
  const miss = lockCode === '000000' ? '111111' : '000000';
  for (let i = 0; i < 5; i += 1) {
    const r = await post('/api/auth/login', { phoneNumber: '555777', otp: miss });
    assert.strictEqual(r.status, 400);
  }
  const afterLock = await post('/api/auth/login', { phoneNumber: '555777', otp: lockCode });
  assert.strictEqual(afterLock.status, 400);
  console.log('✓ Five wrong tries use up the code, so it cannot be guessed');

  const unauth = await post('/api/user/profile', { name: 'Hacker', coins: 999999 });
  assert.strictEqual(unauth.status, 401);
  const profile = await post('/api/user/profile', { name: 'Ada Lovelace', coins: 999999, gems: 999999 }, token);
  assert.strictEqual(profile.status, 200);
  assert.strictEqual(profile.body.user.name, 'Ada Lovelace');
  assert.strictEqual(profile.body.user.coins, 600);
  assert.strictEqual(profile.body.user.gems, 50);
  console.log('✓ Profile updates require a token and ignore currency fields');

  const equipUnowned = await post('/api/user/profile', { equippedThemeId: 'cyber_neon', equippedPieceSetId: 'cyber_hologram' }, token);
  assert.strictEqual(equipUnowned.body.user.equippedThemeId, 'emerald_green');
  assert.strictEqual(equipUnowned.body.user.equippedPieceSetId, 'classic_staunton');
  console.log('✓ A theme or piece set that is not owned cannot be equipped');

  {
    // A separate player for the wallet checks, so the coin totals below stay put.
    const s2 = await post('/api/auth/otp/request', { phoneNumber: '555900' });
    const l2 = await post('/api/auth/login', { phoneNumber: '555900', otp: s2.body.devCode }, null);
    const t2 = l2.body.token;

    const tooDear = await post('/api/user/themes/buy', { themeId: 'cyber_neon' }, t2);
    assert.strictEqual(tooDear.status, 400);
    assert.strictEqual(tooDear.body.code, 'not_enough_coins');
    assert.strictEqual(tooDear.body.user.coins, 600);

    const theme = await post('/api/user/themes/buy', { themeId: 'classic_wood', price: 0 }, t2);
    assert.strictEqual(theme.status, 200);
    assert.strictEqual(theme.body.user.coins, 300);
    assert.ok(theme.body.user.unlockedThemes.includes('classic_wood'));
    assert.strictEqual(theme.body.user.equippedThemeId, 'classic_wood');
    const again = await post('/api/user/themes/buy', { themeId: 'classic_wood' }, t2);
    assert.strictEqual(again.body.user.coins, 300);
    const fake = await post('/api/user/themes/buy', { themeId: 'constructor' }, t2);
    assert.strictEqual(fake.status, 404);
    console.log('✓ Themes are bought on the server at the server price, once');

    const piecesShort = await post('/api/user/piece-sets/buy', { pieceSetId: 'neo_geometric' }, t2);
    assert.strictEqual(piecesShort.status, 400);
    assert.strictEqual(piecesShort.body.user.coins, 300);

    const bundle = await post('/api/shop/buy', { offerId: 'bundle_pouch', priceGems: 0 }, t2);
    assert.strictEqual(bundle.status, 200);
    assert.strictEqual(bundle.body.user.gems, 25);
    assert.strictEqual(bundle.body.user.coins, 800);

    const pieces = await post('/api/user/piece-sets/buy', { pieceSetId: 'neo_geometric' }, t2);
    assert.strictEqual(pieces.status, 200);
    assert.strictEqual(pieces.body.user.coins, 400);
    assert.ok(pieces.body.user.unlockedPieceSets.includes('neo_geometric'));
    console.log('✓ Shop bundles and piece sets are charged and paid on the server');

    const tooFewGems = await post('/api/shop/buy', { offerId: 'bundle_coffer' }, t2);
    assert.strictEqual(tooFewGems.status, 400);
    assert.strictEqual(tooFewGems.body.code, 'not_enough_gems');
    const free = await post('/api/shop/buy', { offerId: 'deal_daily_free' }, t2);
    assert.strictEqual(free.status, 200);
    assert.strictEqual(free.body.user.coins, 550);
    const freeAgain = await post('/api/shop/buy', { offerId: 'deal_daily_free' }, t2);
    assert.strictEqual(freeAgain.status, 409);
    assert.strictEqual(freeAgain.body.code, 'already_claimed');
    assert.strictEqual(freeAgain.body.user.coins, 550);
    console.log('✓ A daily deal pays once a day, and gem prices are checked');

    const bonus = await post('/api/user/daily-bonus/claim', {}, t2);
    assert.strictEqual(bonus.status, 200);
    assert.strictEqual(bonus.body.user.coins, 750);
    const bonusAgain = await post('/api/user/daily-bonus/claim', {}, t2);
    assert.strictEqual(bonusAgain.status, 409);
    assert.strictEqual(bonusAgain.body.user.coins, 750);
    console.log('✓ The daily bonus pays once a day');

    const puzzle = await post('/api/user/daily-puzzle/claim', {}, t2);
    assert.strictEqual(puzzle.status, 200);
    assert.strictEqual(puzzle.body.user.coins, 900);
    assert.strictEqual(puzzle.body.user.puzzlesSolved, 1);
    const puzzleAgain = await post('/api/user/daily-puzzle/claim', {}, t2);
    assert.strictEqual(puzzleAgain.status, 409);
    assert.strictEqual(puzzleAgain.body.user.coins, 900);
    console.log('✓ The daily puzzle reward pays once a day');

    const noAuth = await post('/api/shop/buy', { offerId: 'deal_daily_free' });
    assert.strictEqual(noAuth.status, 401);
    console.log('✓ Purchases and rewards need a signed-in player');
  }

  const unauthResult = await post('/api/user/match-result', { isWin: true, ratingDelta: 500 });
  assert.strictEqual(unauthResult.status, 401);
  const gameId = 'local-game-1';
  const result = await post('/api/user/match-result', { isWin: true, ratingDelta: 500, clientGameId: gameId, mode: 'vsBot' }, token);
  assert.strictEqual(result.status, 200);
  assert.strictEqual(result.body.rated, false);
  assert.strictEqual(result.body.ratingDelta, 0);
  assert.strictEqual(result.body.user.rating, 1200);
  assert.strictEqual(result.body.user.wins, 0);
  assert.strictEqual(result.body.user.currentStreak, 0);
  assert.deepStrictEqual(result.body.reward, { coins: 100, xp: 80 });
  assert.strictEqual(result.body.user.coins, 700);
  console.log('✓ A reported bot win earns practice coins but no rating or wins');

  const duplicate = await post('/api/user/match-result', { isWin: true, clientGameId: gameId }, token);
  assert.strictEqual(duplicate.body.duplicate, true);
  assert.strictEqual(duplicate.body.user.coins, 700);
  console.log('✓ The same reported game pays out once');

  const passAndPlay = await post('/api/user/match-result', { isWin: true, clientGameId: 'pp-1', mode: 'passAndPlay' }, token);
  assert.deepStrictEqual(passAndPlay.body.reward, { coins: 0, xp: 0 });
  assert.strictEqual(passAndPlay.body.user.coins, 700);
  assert.strictEqual(passAndPlay.body.user.wins, 0);
  console.log('✓ Pass and play results earn nothing');

  await post('/api/user/match-result', { isDraw: true, clientGameId: 'bot-2', mode: 'vsBot' }, token);
  const third = await post('/api/user/match-result', { isWin: false, clientGameId: 'bot-3', mode: 'vsBot' }, token);
  assert.strictEqual(third.body.practiceRewardsLeft, 0);
  assert.strictEqual(third.body.user.coins, 740);
  const overCap = await post('/api/user/match-result', { isWin: true, clientGameId: 'bot-4', mode: 'vsBot' }, token);
  assert.deepStrictEqual(overCap.body.reward, { coins: 0, xp: 0 });
  assert.strictEqual(overCap.body.user.coins, 740);
  assert.strictEqual(overCap.body.user.rating, 1200);
  console.log('✓ Practice rewards stop after the daily limit');

  const unauthChest = await post('/api/user/chest/claim', {});
  assert.strictEqual(unauthChest.status, 401);
  const chest = await post('/api/user/chest/claim', {}, token);
  assert.strictEqual(chest.status, 200);
  assert.deepStrictEqual(chest.body.reward, { coins: 100, gems: 10 });
  assert.strictEqual(chest.body.user.coins, 840);
  assert.strictEqual(chest.body.user.gems, 60);
  assert.ok(chest.body.nextChestAt > Date.now());
  const [again, againToo] = await Promise.all([
    post('/api/user/chest/claim', {}, token),
    post('/api/user/chest/claim', {}, token),
  ]);
  assert.strictEqual(again.status, 429);
  assert.strictEqual(againToo.status, 429);
  assert.strictEqual(again.body.nextChestAt, chest.body.nextChestAt);
  assert.strictEqual(again.body.user.coins, 840);
  console.log('✓ The chest pays once, then refuses until its timer runs out');

  await new Promise((resolve) => setTimeout(resolve, 1600));
  const later = await post('/api/user/chest/claim', {}, token);
  assert.strictEqual(later.status, 200);
  assert.strictEqual(later.body.user.coins, 940);
  console.log('✓ The chest opens again once the timer has passed');

  const white = await openSocket();
  const black = await openSocket();

  white.ws.send(JSON.stringify({
    type: 'create_room',
    timeControl: 300,
    colorPreference: 'white',
    playerName: 'Alice',
    token,
  }));
  const created = await white.inbox.next();
  assert.strictEqual(created.type, 'room_created');
  assert.strictEqual(created.assignedColor, 'white');
  const roomCode = created.roomCode;
  console.log('✓ Room created:', roomCode);

  black.ws.send(JSON.stringify({
    type: 'join_room',
    roomCode,
    playerName: 'Bob',
  }));
  const [startWhite, startBlack] = await Promise.all([white.inbox.next(), black.inbox.next()]);
  assert.strictEqual(startWhite.type, 'game_start');
  assert.strictEqual(startBlack.type, 'game_start');
  assert.strictEqual(startWhite.yourColor, 'white');
  assert.strictEqual(startBlack.yourColor, 'black');
  console.log('✓ Both players received game_start');

  black.ws.send(JSON.stringify({ type: 'make_move', from: 'e7', to: 'e5' }));
  const notYourTurn = await black.inbox.next();
  assert.strictEqual(notYourTurn.type, 'error');
  console.log('✓ Out-of-turn move rejected');

  white.ws.send(JSON.stringify({ type: 'make_move', from: 'a1', to: 'a3' }));
  const rejected = await white.inbox.next();
  assert.strictEqual(rejected.type, 'move_rejected');
  assert.ok(rejected.fen.includes('rnbqkbnr'));
  assert.strictEqual(black.inbox.pending, 0);
  console.log('✓ Illegal move rejected without changing the turn');

  white.ws.send(JSON.stringify({ type: 'make_move', from: 'e2', to: 'e4' }));
  const whiteEcho = await white.inbox.next();
  const blackMove = await black.inbox.next();
  assert.strictEqual(whiteEcho.type, 'move_made');
  assert.strictEqual(blackMove.type, 'move_made');
  assert.strictEqual(blackMove.san, 'e4');
  assert.strictEqual(blackMove.turn, 'black');
  console.log('✓ Legal move relayed as e4');

  white.ws.send(JSON.stringify({ type: 'game_over_client', reason: 'checkmate', winner: 'white' }));
  await new Promise((resolve) => setTimeout(resolve, 150));
  assert.strictEqual(black.inbox.pending, 0);
  console.log('✓ Client cannot declare its own winner');

  black.ws.send(JSON.stringify({ type: 'resign' }));
  const whiteOver = await white.inbox.next();
  const blackOver = await black.inbox.next();
  assert.strictEqual(whiteOver.type, 'game_over');
  assert.strictEqual(whiteOver.reason, 'resignation');
  assert.strictEqual(whiteOver.winner, 'white');
  assert.strictEqual(startWhite.rated, false);
  assert.strictEqual(whiteOver.rated, false);
  assert.strictEqual(whiteOver.persisted, false);
  assert.strictEqual(blackOver.persisted, false);
  const adaAfterAnon = await get(`/api/user/profile/${login.body.user.id}`);
  assert.strictEqual(adaAfterAnon.body.user.wins, 0);
  assert.strictEqual(adaAfterAnon.body.user.rating, 1200);
  console.log('✓ Resignation ends the game once, and a game against a player with no account is unrated');

  white.ws.close();
  black.ws.close();

  {
    // A free guest account can be made without limit, so beating one must
    // not pay rating or coins.
    const guestAuth = await post('/api/auth/guest', { nickname: 'Throwaway' });
    assert.strictEqual(guestAuth.status, 200);
    const guestToken = guestAuth.body.token;
    const adaBefore = (await get(`/api/user/profile/${login.body.user.id}`)).body.user;

    const a = await openSocket();
    const g = await openSocket();
    a.ws.send(JSON.stringify({ type: 'create_room', timeControl: 60, colorPreference: 'white', token }));
    const room = await a.inbox.next();
    g.ws.send(JSON.stringify({ type: 'join_room', roomCode: room.roomCode, token: guestToken }));
    const [aStart, gStart] = await Promise.all([a.inbox.next(), g.inbox.next()]);
    assert.strictEqual(aStart.rated, false);
    assert.strictEqual(gStart.rated, false);
    g.ws.send(JSON.stringify({ type: 'resign' }));
    const [aOver, gOver] = await Promise.all([a.inbox.next(), g.inbox.next()]);
    assert.strictEqual(aOver.winner, 'white');
    assert.strictEqual(aOver.rated, false);
    assert.strictEqual(aOver.persisted, false);
    assert.strictEqual(gOver.persisted, false);
    const adaAfter = (await get(`/api/user/profile/${login.body.user.id}`)).body.user;
    assert.strictEqual(adaAfter.wins, adaBefore.wins);
    assert.strictEqual(adaAfter.coins, adaBefore.coins);
    assert.strictEqual(adaAfter.rating, adaBefore.rating);
    console.log('✓ Beating a guest account is unrated and pays no coins');
    a.ws.close();
    g.ws.close();
  }

  {
    // Two phone accounts play a rated game. A rematch is accepted while the
    // result is still being saved: each player must be settled exactly once.
    const bobSent = await post('/api/auth/otp/request', { phoneNumber: '555888' });
    const bobLogin = await post('/api/auth/login', { phoneNumber: '555888', otp: bobSent.body.devCode, name: 'Bob' });
    const bobToken = bobLogin.body.token;
    const bobId = bobLogin.body.user.id;
    const adaId = login.body.user.id;
    const adaBefore = (await get(`/api/user/profile/${adaId}`)).body.user;
    const bobBefore = (await get(`/api/user/profile/${bobId}`)).body.user;

    const a = await openSocket();
    const b = await openSocket();
    a.ws.send(JSON.stringify({ type: 'create_room', timeControl: 60, colorPreference: 'white', token }));
    const room = await a.inbox.next();
    b.ws.send(JSON.stringify({ type: 'join_room', roomCode: room.roomCode, token: bobToken }));
    const [aStart] = await Promise.all([a.inbox.next(), b.inbox.next()]);
    assert.strictEqual(aStart.rated, true);

    // Bob resigns, and the rematch is asked for and accepted while the
    // result is still being saved (each save takes 150ms in tests).
    const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
    b.ws.send(JSON.stringify({ type: 'resign' }));
    await pause(40);
    a.ws.send(JSON.stringify({ type: 'rematch_request' }));
    const asked = await b.inbox.next();
    assert.strictEqual(asked.type, 'rematch_requested');
    b.ws.send(JSON.stringify({ type: 'rematch_accept' }));

    const aOver = await a.inbox.next();
    const bOver = await b.inbox.next();
    assert.strictEqual(aOver.type, 'game_over');
    assert.strictEqual(bOver.type, 'game_over');
    assert.strictEqual(aOver.rated, true);
    assert.strictEqual(aOver.persisted, true);
    assert.strictEqual(bOver.persisted, true);
    const [aNext, bNext] = await Promise.all([a.inbox.next(), b.inbox.next()]);
    assert.strictEqual(aNext.type, 'game_start');
    assert.strictEqual(bNext.type, 'game_start');
    assert.strictEqual(aNext.yourColor, 'black');

    const adaAfter = (await get(`/api/user/profile/${adaId}`)).body.user;
    const bobAfter = (await get(`/api/user/profile/${bobId}`)).body.user;
    assert.strictEqual(adaAfter.wins, adaBefore.wins + 1);
    assert.strictEqual(adaAfter.losses, adaBefore.losses);
    assert.strictEqual(adaAfter.coins, adaBefore.coins + 100);
    assert.strictEqual(bobAfter.losses, bobBefore.losses + 1);
    assert.strictEqual(bobAfter.wins, bobBefore.wins);
    assert.strictEqual(bobAfter.coins, bobBefore.coins + 10);
    console.log('✓ Two phone accounts play rated, and a quick rematch settles each player once');
    a.ws.close();
    b.ws.close();
  }

  const host = await openSocket();
  const guest = await openSocket();
  host.ws.send(JSON.stringify({
    type: 'create_room',
    timeControl: 60,
    colorPreference: 'white',
    playerName: 'Host',
  }));
  const hostRoom = await host.inbox.next();
  guest.ws.send(JSON.stringify({
    type: 'join_room',
    roomCode: hostRoom.roomCode,
    playerName: 'Guest',
  }));
  await Promise.all([host.inbox.next(), guest.inbox.next()]);
  host.ws.close();
  const forfeited = await guest.inbox.next();
  assert.strictEqual(forfeited.type, 'game_over');
  assert.strictEqual(forfeited.reason, 'disconnect');
  assert.strictEqual(forfeited.winner, 'black');
  console.log('✓ Disconnect forfeits the game to the remaining player');
  guest.ws.close();

  console.log('ALL SERVER TESTS PASSED!');
}

const timeout = setTimeout(() => {
  console.error('Test timed out');
  serverProc.kill();
  process.exit(1);
}, 20000);

runTest()
  .catch((err) => {
    console.error('Test failed:', err);
    serverProc.kill();
    process.exitCode = 1;
  })
  .finally(() => {
    clearTimeout(timeout);
    serverProc.kill();
    setTimeout(() => process.exit(process.exitCode || 0), 200);
  });
