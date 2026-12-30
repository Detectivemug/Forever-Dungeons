// Serves the game's page and passes messages between the two people in a room.
// It never looks inside a fight: both browsers run the whole game and only swap buttons.
const http = require('http'), fs = require('fs'), path = require('path'), zlib = require('zlib'), crypto = require('crypto');
const { WebSocketServer } = require('ws');

const PORT = process.env.PORT || 8080;
const COMEBACK = Number(process.env.COMEBACK_MS || 60000);  // how long a dropped player's place is kept
const IDLE = 30 * 60 * 1000;                                // an unused room closes after this
const MAX_ROOMS = 500, MAX_PER_ADDRESS = 20, MAX_MESSAGES = 240;    // messages per second from one player

// The page and the game, compressed once at start
const load = (name, type, change = s => s) => {
  const raw = Buffer.from(change(fs.readFileSync(path.join(__dirname, 'public', name), 'utf8')));
  return { raw, gz: zlib.gzipSync(raw), type, tag: '"' + crypto.createHash('sha1').update(raw).digest('hex') + '"' };
};
const page = load('index.html', 'text/html; charset=utf-8', s => s.replace('<script src="game.js">', '<script>window.ONLINE=true</script>\n<script src="game.js">'));
const files = { '/': page, '/index.html': page, '/game.js': load('game.js', 'text/javascript; charset=utf-8') };

const server = http.createServer((req, res) => {
  const url = req.url.split('?')[0], file = files[url];
  if (url === '/health') { res.writeHead(200, { 'content-type': 'text/plain' }); return res.end('ok'); }
  if (!file || !['GET', 'HEAD'].includes(req.method)) { res.writeHead(404, { 'content-type': 'text/plain' }); return res.end('Not found'); }
  const head = { 'content-type': file.type, etag: file.tag, 'cache-control': 'no-cache', vary: 'accept-encoding', 'x-content-type-options': 'nosniff', 'referrer-policy': 'no-referrer' };
  if (req.headers['if-none-match'] === file.tag) { res.writeHead(304, head); return res.end(); }
  const small = /\bgzip\b/.test(req.headers['accept-encoding'] || ''), body = small ? file.gz : file.raw;
  if (small) head['content-encoding'] = 'gzip';
  head['content-length'] = body.length;
  res.writeHead(200, head);
  res.end(req.method === 'HEAD' ? undefined : body);
});

const rooms = new Map();        // code -> { code, seats: [{ token, ws, timer }, ...], used }
const letters = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';     // no letters that look alike
const newCode = () => { let c; do c = Array.from({ length: 5 }, () => letters[crypto.randomInt(letters.length)]).join(''); while (rooms.has(c)); return c; };
const tell = (ws, m) => { if (ws && ws.readyState === 1) ws.send(JSON.stringify(m)); };

function close(room, except) {
  rooms.delete(room.code);
  for (const s of room.seats) if (s) { clearTimeout(s.timer); if (s !== except) tell(s.ws, { t: 'gone' }); if (s.ws) { s.ws.seat = null; s.ws.close(); } }
}
function sit(ws, room, side) {
  const seat = room.seats[side];
  clearTimeout(seat.timer);
  if (seat.ws && seat.ws !== ws) { seat.ws.seat = null; seat.ws.close(); }
  seat.ws = ws; ws.seat = seat; ws.room = room; ws.side = side; room.used = Date.now();
  tell(ws, { t: 'room', code: room.code, token: seat.token, side });
  const other = room.seats[1 - side];
  if (other && other.ws) { tell(ws, { t: 'here', on: true }); tell(other.ws, { t: 'here', on: true }); }
}
const newSeat = () => ({ token: crypto.randomBytes(16).toString('hex'), ws: null, timer: null });

const sockets = new WebSocketServer({ server, path: '/play', maxPayload: 16 * 1024, perMessageDeflate: false,
  // Only this site's own page may connect
  verifyClient: ({ origin, req }) => { try { return !origin || new URL(origin).host === req.headers.host; } catch { return false; } } });
const perAddress = new Map();

sockets.on('connection', (ws, req) => {
  const from = req.socket.remoteAddress, limit = process.env.BEHIND_PROXY ? Infinity : MAX_PER_ADDRESS, count = (perAddress.get(from) || 0) + 1;
  if (count > limit) return ws.close();
  perAddress.set(from, count);
  ws.alive = true; ws.sent = 0; ws.tries = 0;
  ws.on('pong', () => { ws.alive = true; });
  ws.on('error', () => {});
  ws.on('message', (data, binary) => {
    if (binary || ++ws.sent > MAX_MESSAGES) return ws.close();
    const text = data.toString();
    if (ws.seat) {
      if (text === '{"t":"bye"}') return close(ws.room, ws.seat);
      ws.room.used = Date.now();
      const other = ws.room.seats[1 - ws.side];
      // Only kinds of message the players send each other, so nobody can fake one from the server
      if (other && other.ws && other.ws.readyState === 1 && /^\{"t":"(in|lobby|start|sync)"/.test(text)) other.ws.send(text);
      return;
    }
    let m; try { m = JSON.parse(text); } catch { return ws.close(); }
    if (!m || typeof m !== 'object' || ++ws.tries > 3) return ws.close();
    if (m.t === 'make') {
      if (rooms.size >= MAX_ROOMS) return tell(ws, { t: 'no', why: 'The server is full. Try again in a few minutes.' });
      const room = { code: newCode(), seats: [newSeat(), null], used: Date.now() };
      rooms.set(room.code, room);
      return sit(ws, room, 0);
    }
    const room = rooms.get(String(m.code || '').toUpperCase());
    if (m.t === 'join') {
      if (!room) return tell(ws, { t: 'no', why: 'There is no room with that code. Ask your friend for a new one.' });
      if (room.seats[1]) return tell(ws, { t: 'no', why: 'That room already has two people in it.' });
      room.seats[1] = newSeat();
      return sit(ws, room, 1);
    }
    if (m.t === 'back') {
      const side = room ? room.seats.findIndex(s => s && s.token === m.token) : -1;
      if (side < 0) return tell(ws, { t: 'no', why: 'That room has closed.' });
      return sit(ws, room, side);
    }
    ws.close();
  });
  ws.on('close', () => {
    const left = perAddress.get(from) - 1;
    if (left > 0) perAddress.set(from, left); else perAddress.delete(from);
    const { seat, room, side } = ws;
    if (!seat || seat.ws !== ws) return;
    seat.ws = null;
    tell(room.seats[1 - side] && room.seats[1 - side].ws, { t: 'here', on: false });
    seat.timer = setTimeout(() => close(room, seat), COMEBACK);
  });
});

// Notice dead connections, reset the message count, and tidy up unused rooms
setInterval(() => { for (const ws of sockets.clients) ws.sent = 0; }, 1000).unref();
setInterval(() => {
  for (const ws of sockets.clients) { if (!ws.alive) ws.terminate(); else { ws.alive = false; ws.ping(); } }
  for (const room of rooms.values()) if (Date.now() - room.used > IDLE) close(room);
}, 10000).unref();

server.listen(PORT, () => console.log('Stick fighter is ready at http://localhost:' + PORT));
