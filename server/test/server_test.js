const http = require('http');
const assert = require('assert');
const { spawn } = require('child_process');
const { WebSocket } = require('ws');

const PORT = 18999;
const serverProc = spawn('node', ['server.js'], {
  cwd: `${__dirname}/..`,
  env: { ...process.env, PORT: String(PORT), DB_NAME: 'chess_db_test' },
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

  const wrongOtp = await post('/api/auth/login', { phoneNumber: '555123', otp: '0000' });
  assert.strictEqual(wrongOtp.status, 400);
  console.log('✓ Demo OTP rejects a wrong code');

  const login = await post('/api/auth/login', { phoneNumber: '555123', otp: '1234', name: 'Ada' });
  assert.strictEqual(login.status, 200);
  assert.ok(login.body.token);
  assert.strictEqual(login.body.user.name, 'Ada');
  assert.strictEqual(login.body.user.coins, 600);
  const token = login.body.token;
  console.log('✓ Demo OTP 1234 issues a session token');

  const unauth = await post('/api/user/profile', { name: 'Hacker', coins: 999999 });
  assert.strictEqual(unauth.status, 401);
  const profile = await post('/api/user/profile', { name: 'Ada Lovelace', coins: 999999, gems: 999999 }, token);
  assert.strictEqual(profile.status, 200);
  assert.strictEqual(profile.body.user.name, 'Ada Lovelace');
  assert.strictEqual(profile.body.user.coins, 600);
  assert.strictEqual(profile.body.user.gems, 50);
  console.log('✓ Profile updates require a token and ignore currency fields');

  const unauthResult = await post('/api/user/match-result', { isWin: true, ratingDelta: 500 });
  assert.strictEqual(unauthResult.status, 401);
  const gameId = 'local-game-1';
  const result = await post('/api/user/match-result', { isWin: true, ratingDelta: 500, clientGameId: gameId }, token);
  assert.strictEqual(result.status, 200);
  assert.strictEqual(result.body.ratingDelta, 15);
  assert.strictEqual(result.body.user.rating, 1215);
  assert.strictEqual(result.body.user.wins, 1);
  const duplicate = await post('/api/user/match-result', { isWin: true, clientGameId: gameId }, token);
  assert.strictEqual(duplicate.body.duplicate, true);
  assert.strictEqual(duplicate.body.user.wins, 1);
  console.log('✓ Offline results use the server delta and apply once');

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
  assert.strictEqual(whiteOver.persisted, true);
  assert.strictEqual(blackOver.persisted, false);
  console.log('✓ Resignation ends the game once, and only the signed-in player is rated');

  white.ws.close();
  black.ws.close();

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
