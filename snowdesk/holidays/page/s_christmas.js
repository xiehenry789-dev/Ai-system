/* Christmas: a real place behind, and in front of it snow that falls, piles up, rolls into balls and becomes snowmen. */
;(() => {
'use strict';
const engineGlow = puff, GLSTAR = star, XMAS = (window.HOLIDAY || 'christmas') === 'christmas', c2 = document.createElement('canvas'); c2.style.cssText = 'cursor:default'; document.body.insertBefore(c2, document.getElementById('hint')); const cv = c2, g = c2.getContext('2d');
const FACE = 1, HAT = 2, SCARFS = 4, ARMS = 8, BUTTONS = 16;
const COL = 3, GRAV = 1900, RMAX = 95, PI = Math.PI, TAU = PI * 2;
const rnd = (a = 1, b) => b === undefined ? Math.random() * a : a + Math.random() * (b - a);
const clamp = (v, a, b) => v < a ? a : v > b ? b : v, len = Math.hypot;
const SCARF = ['#cd343a', '#2a7a5c', '#2c60b2', '#e28e26', '#8246a0', '#1e8ca0'];
let W = 0, H = 0, G = 0, dpr = 1, now = 0, nextId = 1;
let ground = null, wins = [], balls = [], bits = [], flakes = [], shots = [], splats = [];
let held = null, magnet = null, drag = null, pend = null, carry = false, down = { x: 0, y: 0, t: 0 }, lastMove = 0, trail = [], m = { x: -999, y: -999, px: -999, py: -999, dx: 0, dy: 0 };
const set = { fall: 1, fight: true };

/* ---------- snow lying on things ---------- */
const surface = (L, T, w, win) => { const n = Math.max(1, Math.ceil(w / COL)); return { L, T, R: L + w, win, h: new Float32Array(n), sm: new Float32Array(n), slide: new Uint8Array(n), spill: [0, 0] }; };
const surfs = () => [ground, ...wins.map(w => w.s)];
const cap = s => s.win ? 46 : Math.min(150, H * .2);
const colAt = (s, x) => Math.floor((x - s.L) / COL);
const topAt = (s, x) => { const c = colAt(s, x); return c < 0 || c >= s.h.length ? s.T : s.T - s.h[c]; };
const deep = (s, x) => { const c = colAt(s, x); return c < 0 || c >= s.sm.length ? 0 : s.sm[c]; };
// Is this spot on window w hidden behind a window in front of it?
const covered = (w, x, y) => { for (let i = wins.indexOf(w) + 1; i < wins.length; i++) { const o = wins[i]; if (x > o.x && x < o.x + o.w && y > o.y && y < o.y + o.h) return true; } return false; };
function drop(x, y, vx, vy, vol) { if (bits.length < 2500 && vol > .5) bits.push({ x, y, vx, vy, r: clamp(Math.sqrt(vol / PI) * .72, 1, 7), vol }); }
function spray(x, y, wide, vx, vy, burst, vol) {
  for (let i = 0; i < 160 && vol > 1; i++) { const v = Math.min(vol, 6 + 130 * rnd() ** 4), a = rnd(TAU), s = burst * Math.sqrt(rnd()); vol -= v; drop(x + rnd(-wide, wide), y + rnd(-3, 3), vx + Math.cos(a) * s, vy + Math.sin(a) * s, v); }
}
const SOFT = [.02, .06, .12, .19, .22, .19, .12, .06, .02];
function addSnow(s, x, vol, capped = true) {
  const c = colAt(s, x), top = cap(s);
  for (let i = -4; i <= 4; i++) { const j = c + i; if (j >= 0 && j < s.h.length) s.h[j] += vol * SOFT[i + 4] / COL * (capped ? clamp(1.15 - s.h[j] / top, 0, 1) : 1); }
}
function takeSnow(s, x, half, want) {
  const a = Math.max(0, colAt(s, x - half)), b = Math.min(s.h.length - 1, colAt(s, x + half)), k = i => { const d = (s.L + (i + .5) * COL - x) / (half + COL); return Math.max(0, 1 - d * d); };
  let sum = 0; for (let i = a; i <= b; i++) sum += s.h[i] * COL * k(i);
  if (sum <= 0) return 0; const f = Math.min(.9, want / sum); for (let i = a; i <= b; i++) s.h[i] *= 1 - f * k(i); return sum * f;
}
function shed(s, frac, vx, vy) {
  for (let i = 0; i < s.h.length; i += 6) {
    let v = 0, top = 0; const f = frac >= 1 ? 1 : clamp(frac * rnd(.5, 1.5), 0, 1);
    for (let j = i; j < Math.min(s.h.length, i + 6); j++) { top = Math.max(top, s.h[j]); v += s.h[j] * f * COL; s.h[j] *= 1 - f; }
    while (v > 1) { const q = Math.min(v, rnd(15, 170)); v -= q; drop(s.L + (i + rnd(6)) * COL, s.T - rnd(top), vx + rnd(-35, 35), vy + rnd(-50, 10), q); }
  }
}
// Snow holds a steep face until it is too steep, then slides until it lies gently.
function slump(s, dt) {
  const h = s.h, n = h.length; if (n < 3) return; const k = 1 - Math.exp(-dt * 16);
  const flow = i => {
    const d = h[i] - h[i + 1], a = Math.abs(d), e = s.win && (i < 7 || i > n - 9) ? 2.6 : 1;
    if (a > 2.4 * e) s.slide[i] = 1; else if (a < .85 * e) s.slide[i] = 0; if (!s.slide[i]) return;
    let q = (a - .85 * e) * .5 * k + Math.max(0, a - 10 * e) * .3; if (d < 0) q = -q; h[i] -= q; h[i + 1] += q;
    if (a > 9 && rnd() < dt * 5) drop(s.L + i * COL, s.T - Math.max(h[i], h[i + 1]), d > 0 ? rnd(20, 80) : rnd(-80, -20), rnd(-50, 0), 4);
  };
  for (let i = 0; i < n - 1; i++) flow(i); for (let i = n - 2; i >= 0; i--) flow(i); for (let i = 0; i < n - 1; i++) flow(i);
  const soft = Math.min(.24, dt * 7); let prev = h[0]; for (let i = 1; i < n - 1; i++) { const me = h[i]; h[i] += (prev + h[i + 1] - 2 * me) * soft; prev = me; }
  const edge = s.win ? Math.min(22, n >> 1) : 0;
  for (let e = 0; e < 2 && edge; e++) {
    for (let i = 0; i < edge; i++) { const c = e ? n - 1 - i : i, q = 1 - (i + .6) / edge, over = h[c] - cap(s) * Math.sqrt(1 - q * q); if (over > 0) { const o = over * Math.min(1, dt * 3); h[c] -= o; s.spill[e] += o * COL; } }
    if (s.spill[e] > 240) { for (let q = 0; q < 4; q++) drop((e ? s.R : s.L) + rnd(-3, 3), s.T - rnd(10), e ? rnd(5, 40) : rnd(-40, -5), rnd(-10, 20), s.spill[e] * (q ? .15 : .55)); s.spill[e] = 0; }
  }
  for (let i = 0; i < n; i++) { let t = 0, c = 0; for (let j = Math.max(0, i - 3); j <= Math.min(n - 1, i + 3); j++) { t += h[j]; c++; } s.sm[i] = t / c; }
}
function crater(s, x, r, v) {
  const half = r * 1.15, f = Math.min(.6, v / 2300); let sum = 0;
  for (let c = Math.max(0, colAt(s, x - half)); c <= Math.min(s.h.length - 1, colAt(s, x + half)); c++) { const d = (s.L + (c + .5) * COL - x) / half, t = s.h[c] * f * Math.max(0, 1 - d * d); s.h[c] -= t; sum += t * COL; }
  for (const q of [-1, 1]) { for (let i = 0; i < 4; i++) addSnow(s, x + q * half * rnd(1, 1.6), sum * .075, false); spray(x + q * half * .8, topAt(s, x + q * half) - 2, 5, q * v * .13, -v * .2, v * .1, sum * .2); }
}

/* ---------- snowballs ---------- */
// Loose balls are rigid discs. Balls stuck together hang off the lowest one, sway when knocked and come apart when hit hard.
const makeBall = o => Object.assign({ id: nextId++, x: 0, y: 0, vx: 0, vy: 0, w: 0, r: 10, ang: 0, st: 'free', on: null, skip: null, sunk: 0, idle: 0, up: null, ox: 0, oy: 0, tx: 0, ty: 0, deco: 0, style: Math.floor(rnd(30)), kind: '', chute: 0, grow: [1, 1, 1, 1, 1], lean: 0, leanV: 0, rot: 0, wave: 0, hurt: 0, look: 0, lookY: 0, blink: 3, revenge: 0 }, o);
const root = b => { while (b.up) b = b.up; return b; };
const kids = b => balls.filter(k => k.up === b), lone = b => !b.up && !balls.some(k => k.up === b);
const inTree = (b, top) => { for (; b; b = b.up) if (b === top) return true; return false; };
const onTop = b => balls.find(k => k.up === b && k.ty < 0 && Math.abs(k.tx) < b.r * .35);
function place(b) {
  if (!b.up) b.rot = b.lean; const c = Math.cos(b.rot), s = Math.sin(b.rot);
  for (const k of balls) if (k.up === b) { k.x = b.x + k.ox * c - k.oy * s; k.y = b.y + k.ox * s + k.oy * c; k.rot = b.rot + k.lean; place(k); }
}
function detach(b) { if (!b.up) return; b.up = null; b.st = 'free'; b.on = null; b.ang += b.rot - b.lean; b.idle = 0; }
function crumble(b) {
  if (!balls.includes(b) || b.kind) return; if (held === b) held = null; if (magnet && magnet.o === b) magnet = null; kids(b).forEach(detach); balls.splice(balls.indexOf(b), 1);
  spray(b.x, b.y, 6, b.vx * .22, b.vy * .1 - 90, 300, PI * b.r * b.r * .8);
}
// Balls on top of each other are a snowman: the top one is his head, the next his body.
function dress(any) {
  const men = []; for (let b = root(any); b; b = onTop(b)) men.push(b); if (men.length < 2) return;
  men.forEach((b, i) => {
    const want = i === men.length - 1 ? FACE | HAT | SCARFS : i === men.length - 2 ? ARMS | BUTTONS : 0;
    for (let k = 0; k < 5; k++) if (want & ~b.deco & 1 << k) b.grow[k] = -.22 * k;
    b.style = men[0].style; b.deco = want; b.ang = 0;
  });
  const head = men[men.length - 1]; head.wave = men[men.length - 2].wave = 3.2;
  for (let i = 0; i < 26; i++) { const a = rnd(TAU); drop(head.x + Math.cos(a) * head.r, head.y + Math.sin(a) * head.r, Math.cos(a) * rnd(40, 200), Math.sin(a) * rnd(40, 200) - 90, 5); }
}
function attach(b, o, tx, ty) {
  const dx = b.x - o.x, dy = b.y - o.y, c = Math.cos(o.rot), s = Math.sin(o.rot);
  Object.assign(b, { ox: dx * c + dy * s, oy: -dx * s + dy * c, tx, ty, up: o, st: 'rest', on: null, vx: 0, vy: 0, w: 0, ang: Math.atan2(Math.sin(b.ang), Math.cos(b.ang)) });
  root(o).leanV += clamp(dx, -20, 20) * .03; place(root(o)); dress(b);
}
function spot(b, o, x, y) {
  if (b.kind || o.kind) return null; const sum = b.r + o.r, t = onTop(o), ty = -sum * .86; if (o.deco & FACE && b.r < o.r * .55) return null;   // too small to be his new head
  if (!t || t === b) { const off = len(x - o.x, (y - o.y - ty) * .8); if (off < sum * .58 + 16 && y < o.y) return { o, tx: 0, ty, off }; }
  if (b.r < o.r * .5) { const dx = x - o.x, dy = y - o.y, d = len(dx, dy) + .01, off = Math.abs(d - sum); if (off < 13) return { o, tx: dx / d * sum * .88, ty: dy / d * sum * .88, off }; }
  return null;
}
function touch(b, s) {
  if (s.win && (b.y > s.T || b.x + b.r < s.L || b.x - b.r > s.R)) return null;
  let best = b.r * b.r, bx = 0, by = 0, hit = false; const sink = Math.min(deep(s, b.x) * .5, b.r * .24);
  for (let c = Math.max(0, colAt(s, b.x - b.r)), e = Math.min(s.h.length - 1, colAt(s, b.x + b.r)); c <= e; c++) {
    const px = s.L + (c + .5) * COL, py = s.T - Math.max(0, s.sm[c] - sink), dx = b.x - px, dy = b.y - py;
    if (s.win && covered(s.win, px, py + 1)) continue;
    if (dy > 0 && Math.abs(dx) < COL) return { nx: 0, ny: -1, pen: dy + b.r };
    const d = dx * dx + dy * dy; if (d < best) { best = d; bx = dx; by = dy; hit = true; }
  }
  if (!hit) return null; const d = Math.sqrt(best) + 1e-4; return { nx: bx / d, ny: by / d, pen: b.r - d };
}
function bounce(b, nx, ny, mu, spins) {
  const vn = b.vx * nx + b.vy * ny; if (vn >= 0) return 0; const jn = -vn * (vn < -260 ? 1.16 : 1); b.vx += nx * jn; b.vy += ny * jn;
  const tx = -ny, ty = nx, px = -nx * b.r, py = -ny * b.r, vt = (b.vx - b.w * py) * tx + (b.vy + b.w * px) * ty, jt = clamp(-vt * (spins ? 1 / 3 : 1), -mu * jn, mu * jn);
  b.vx += tx * jt; b.vy += ty * jt; if (spins) b.w += (px * ty - py * tx) * jt / (.5 * b.r * b.r); return -vn;
}
function gather(b, s, moved) {
  if (b.kind || b.r >= RMAX || moved < .05) return; const got = takeSnow(s, b.x, b.r * .55, Math.min(deep(s, b.x) * .45, 8) * Math.min(moved, 40));
  b.r = Math.min(RMAX, Math.sqrt(b.r * b.r + got * 1.25 / PI));
}
function strike(b, o, nx, ny, sp) {
  const mb = b.r * b.r, mo = o.r * o.r, part = !lone(o), breaks = !b.kind && sp > (b.r < 34 ? 880 : 1650);
  if (part) {
    const top = root(o), push = mb * sp / mo, crew = balls.filter(k => root(k) === top);
    if (push > 620 && o.up) { detach(o); o.vx = -nx * push * .45; o.vy = -ny * push * .3 - 130; o.w = o.vx / o.r; }
    else if (push > 1300) for (const k of balls.filter(k => k !== o && inTree(k, o))) { detach(k); k.vx = -nx * push * rnd(.1, .3); k.vy = -rnd(60, 200); }
    else { o.leanV -= nx * Math.min(push, 700) * .009; top.leanV -= nx * Math.min(push, 700) * .004; }
    if (sp > 260) for (const k of crew) if (k.deco & (FACE | ARMS)) { k.hurt = .7; if (set.fight && k.deco & ARMS && !k.revenge) k.revenge = 1.1; }
  }
  if (breaks) { if (!part) { const k = mb / (mb + mo) * sp * .9; o.st = 'free'; o.idle = 0; o.vx -= nx * k; o.vy -= ny * k; if (mb * sp > mo * 1500) crumble(o); } crumble(b); }
  return breaks;
}
function stepLoose(b, h) {
  if (b.st !== 'free' || b.up || !balls.includes(b)) return; const tree = !lone(b), spins = !tree && (!b.kind || b.kind === 'bauble'), tough = b.deco & FACE;
  b.vy += GRAV * h; if (b.chute) { b.vy = Math.min(b.vy, 95); b.vx += (Math.sin(now * 1.3 + b.id) * 26 - b.vx) * h; } b.vx *= Math.exp(-h * .12); b.x += b.vx * h; b.y += b.vy * h;
  if (spins) b.ang += b.w * h; else { b.w = 0; b.ang -= b.ang * Math.min(1, h * 12); }
  if (b.x < b.r && b.vx < 0 || b.x > W - b.r && b.vx > 0) {
    const sp = Math.abs(b.vx), n = b.x < b.r ? 1 : -1; b.x = clamp(b.x, b.r, W - b.r); if (sp > (b.kind ? 1e9 : tough ? 3000 : 1250) && !tree) return crumble(b); bounce(b, n, 0, .4, spins);
  }
  let rests = false;
  const land = s => {
    const t = touch(b, s); if (!t) return false; b.x += t.nx * Math.min(t.pen, 14); b.y += t.ny * Math.min(t.pen, 14);
    b.chute = 0; const x0 = b.vx, y0 = b.vy, sp = bounce(b, t.nx, t.ny, tree ? .9 : .7, spins), d = Math.min(1, deep(s, b.x) / 30);
    if (sp > 230) crater(s, b.x, b.r, sp * clamp(b.r / 26, .35, 1.2));
    if (sp > (b.kind ? 1e9 : tough ? 3000 : b.r < 24 ? 1500 : 1900) - 500 * (1 - d) && !tree) { b.vx = x0; b.vy = -Math.abs(y0) * .3; crumble(b); return true; }
    if (tree && sp > 1050) { for (const k of balls.filter(k => k !== b && inTree(k, b))) { detach(k); k.vx = rnd(-220, 220); k.vy = rnd(-260, -80); } return true; }
    b.w *= Math.exp(-h * (.5 + 2.2 * d)); b.vx *= Math.exp(-h * (.25 + 1.1 * d)); rests = true; b.on = s; if (spins && Math.abs(b.vx) > 25) gather(b, s, Math.abs(b.vx) * h); return false;
  };
  if (land(ground)) return;
  let inside = false;
  for (const w of wins) {
    const R = w.x + w.w, B = w.y + w.h;
    if (b.x > w.x && b.x < R && b.y > w.y && b.y < B) { if (!b.skip) b.skip = w; if (b.skip === w) inside = true; continue; }
    if (b.skip === w) continue; if (land(w.s)) return;
    if (b.y > w.y && b.y < B) { const n = b.x <= w.x && b.x + b.r > w.x ? -1 : b.x >= R && b.x - b.r < R ? 1 : 0; if (!n) continue; if (-b.vx * n > 900 && !tree && !tough && !b.kind) return crumble(b); b.x = n < 0 ? w.x - b.r : R + b.r; bounce(b, n, 0, .4, spins); }
  }
  if (!inside) b.skip = null;
  for (const o of balls.slice()) {
    if (o === b || root(o) === b || !balls.includes(o)) continue; const dx = b.x - o.x, dy = b.y - o.y, sum = b.r + o.r, d = len(dx, dy) + 1e-4; if (d >= sum) continue;
    const nx = dx / d, ny = dy / d, top = root(o); let fixed = top.st !== 'free'; const ox = fixed ? 0 : top.vx, oy = fixed ? 0 : top.vy, sp = -((b.vx - ox) * nx + (b.vy - oy) * ny);
    if (!b.kind && !o.kind && top.st === 'rest' && ny < -.74 && sp > 0 && sp < 820 && b.r < o.r * 1.9 && !(o.deco & FACE && b.r < o.r * .55) && !onTop(o)) { spray(b.x, b.y + b.r * .8, b.r * .5, 0, -30, 90, 40); return attach(b, o, 0, -sum * .86); }
    if (sp > 200 && top.st !== 'held' && strike(b, o, nx, ny, sp)) return; if (!balls.includes(o)) continue;
    if (lone(o) && o.st === 'rest' && sp > 45) { o.st = 'free'; o.idle = 0; fixed = false; }
    const mb = 1 / (b.r * b.r), mo = fixed || !lone(o) ? 0 : 1 / (o.r * o.r), k = mb / (mb + mo), over = sum - d;
    b.x += nx * over * k; b.y += ny * over * k; if (mo) { o.x -= nx * over * (1 - k); o.y -= ny * over * (1 - k); }
    if (sp > 0) {
      const jn = sp * (sp > 200 ? 1.14 : 1), tx = -ny, ty = nx, vt = (b.vx - ox) * tx + (b.vy - oy) * ty + b.w * b.r + (mo ? o.w * o.r : 0), jt = clamp(-vt / 3, -.55 * jn, .55 * jn);
      b.vx += (nx * jn + tx * jt) * k; b.vy += (ny * jn + ty * jt) * k; if (spins) b.w += 2 * jt * k / b.r;
      if (mo) { o.vx -= (nx * jn + tx * jt) * (1 - k); o.vy -= (ny * jn + ty * jt) * (1 - k); o.w += 2 * jt * (1 - k) / o.r; o.idle = 0; }
    }
    if (ny < -.3) rests = true;
  }
  if (rests && len(b.vx, b.vy) < 42) {
    b.idle += h; if (b.idle > .16) { b.y += 1.5; const t = b.on && touch(b, b.on); b.y -= 1.5; b.vx = b.vy = b.w = 0; if (t) { b.st = 'rest'; b.sunk = Math.max(0, b.on.T - b.y - b.r); } }
  } else b.idle = 0;
}
function stepBalls(dt) {
  for (const b of balls) {
    if (b.up) { const k = 1 - Math.exp(-dt * 13); b.ox += (b.tx - b.ox) * k; b.oy += (b.ty - b.oy) * k; b.ang *= 1 - k * .6; }
    b.leanV += (-150 * b.lean - 7.5 * b.leanV) * dt; b.lean = clamp(b.lean + b.leanV * dt, -.42, .42);
    for (let i = 0; i < 5; i++) if (b.grow[i] < 1) b.grow[i] = Math.min(1, b.grow[i] + dt * 2.4); b.wave = Math.max(0, b.wave - dt); b.hurt = Math.max(0, b.hurt - dt);
    if (b.deco & FACE) {
      const dx = m.x - b.x, dy = m.y - b.y, d = len(dx, dy) + 60, k = Math.min(1, dt * 7); b.look += (dx / d - b.look) * k; b.lookY += (dy / d - b.lookY) * k; if ((b.blink -= dt) < 0) b.blink = rnd(1.8, 6);
      if (!b.wave && rnd() < dt * .03) for (const q of balls) if (root(q) === root(b)) q.wave = 2.4;
    }
    if (b.revenge > 0 && (b.revenge -= dt) <= 0) {
      b.revenge = 0; const T = clamp(len(m.x - b.x, m.y - b.y) / 900, .45, 1.1), x = b.x + b.r * (m.x > b.x ? 1.6 : -1.6), y = b.y - b.r * .7; shots.push({ x, y, vx: (m.x - x) / T, vy: (m.y - y) / T - .5 * GRAV * T, t: T }); b.wave = .5;
    }
  }
  if (held) {
    const b = held; let wx = m.x + b.gx, wy = m.y + b.gy; magnet = null;
    if (len(m.dx, m.dy) / Math.max(dt, .001) < 1500) for (const o of balls) if (!inTree(o, b) && root(o).st === 'rest') { const s = spot(b, o, wx, wy); if (s && (!magnet || s.off < magnet.off)) magnet = s; }
    if (magnet) { wx = magnet.o.x + magnet.tx; wy = magnet.o.y + magnet.ty; }
    const k = 1 - Math.exp(-dt * (magnet ? 20 : 46 - b.r * .22)), ox = b.x, oy = b.y, v0 = b.vx; b.x += (wx - b.x) * k; b.y += (wy - b.y) * k; let under = null;
    if (!magnet) for (const s of surfs()) if (!s.win || oy < s.T) { const t = touch(b, s); if (t) { b.y -= t.pen; under = s; } }
    const moved = b.x - ox;
    if (under && lone(b)) { if (!b.kind || b.kind === 'bauble') b.ang += moved / b.r; gather(b, under, Math.abs(moved)); if (Math.abs(moved) > 5 && rnd() < .5) drop(b.x - Math.sign(moved) * b.r * .6, b.y + b.r * .7, -moved * 5, rnd(-120, -30), 8); }
    b.vx = moved / Math.max(dt, .001); b.vy = (b.y - oy) / Math.max(dt, .001); for (const q of balls) if (q !== b && inTree(q, b)) q.leanV -= clamp(b.vx - v0, -500, 500) * .004; place(b);
  }
  for (const b of balls) if (!b.up && b.st === 'rest') {
    if (b.kind && b.kind !== 'bauble') b.ang *= .85; const s = b.on, c = s ? colAt(s, b.x) : -1; if (!s || c < 0 || c >= s.h.length) { b.st = 'free'; b.on = null; b.idle = 0; continue; }
    const slope = (deep(s, b.x + b.r) - deep(s, b.x - b.r)) / (2 * b.r); if (lone(b) && Math.abs(slope) > .95) { b.st = 'free'; b.idle = 0; continue; }
    const d = deep(s, b.x); b.sunk = Math.min(d, Math.max(b.sunk, d - b.r * .3)); b.y += (s.T - b.sunk - b.r - b.y) * Math.min(1, dt * 9); place(b);
  }
  const loose = balls.filter(b => !b.up && b.st === 'free'); let fast = 0, least = RMAX; for (const b of loose) { fast = Math.max(fast, len(b.vx, b.vy)); least = Math.min(least, b.r); }
  if (loose.length) { const n = clamp(Math.ceil(dt * Math.max(240, fast / (least * .5))), 1, 24); for (let i = 0; i < n; i++) for (const b of loose) stepLoose(b, dt / n); for (const b of loose) if (!b.up) place(b); }
  shots = shots.filter(s => { s.vy += GRAV * dt; s.x += s.vx * dt; s.y += s.vy * dt; s.t -= dt; if (s.t > 0) return true; splats.push({ x: s.x, y: s.y, r: rnd(24, 34), age: 0, p: Array.from({ length: 14 }, () => [rnd(TAU), rnd(.35, 1.2), rnd(.14, .42), rnd(1, 2.5)]) }); spray(s.x, s.y, 8, s.vx * .1, -60, 240, 420); return false; });
  splats = splats.filter(s => (s.age += dt) < 2.2);
}

/* ---------- falling snow ---------- */
const newFlake = any => { const z = rnd() ** 4; return { x: rnd(-60, W + 60), y: any ? rnd(H) : rnd(-60, -4), vx: 0, vy: 36 + z * 88, r: 1 + z * 4.2, vol: 24 + z * 44, ph: rnd(TAU) }; };
function stepSnow(dt) {
  const storm = set.fall === 2, want = Math.round([110, 260, 700][set.fall] * clamp(W / 1920, .35, 1.4)), t = now, wind = Math.sin(t * .11) * 16 + Math.max(0, Math.sin(t * .13)) ** 8 * 130 * (Math.sin(t * .05) > 0 ? 1 : -1) + (storm ? 90 : 0);
  while (flakes.length < want) flakes.push(newFlake(now < 1)); if (flakes.length > want) flakes.length = want;
  const mx = clamp(m.dx / Math.max(dt, .004), -2500, 2500), my = clamp(m.dy / Math.max(dt, .004), -2500, 2500), all = surfs();
  for (let i = 0; i < flakes.length; i++) {
    const f = flakes[i], py = f.y, dx = f.x - m.x, dy = f.y - m.y, near = Math.exp(-(dx * dx + dy * dy) / 6000); f.vx = (f.vx + mx * near * dt * 5) * Math.exp(-dt * 1.8);
    f.x += (f.vx + wind * (.4 + f.r * .22) + Math.sin(f.y * .009 + t * .8 + f.ph) * 20 + Math.sin(f.x * .006 - t * .5) * 16) * dt; f.y += (f.vy * (storm ? 1.7 : 1) * (1 + .22 * Math.sin(t * 1.7 + f.ph * 3)) + my * near * .25) * dt;
    if (f.x < -70) f.x += W + 130; if (f.x > W + 70) f.x -= W + 130;
    for (const s of all) if (f.x >= s.L && f.x < s.R) { const top = topAt(s, f.x); if (f.y >= top && (!s.win || py < top + 12) && !(s.win && covered(s.win, f.x, top))) { addSnow(s, f.x, f.vol); flakes[i] = newFlake(false); break; } }
    if (f.y > H + 50) flakes[i] = newFlake(false);
  }
  const out = [];
  for (const b of bits) {
    const py = b.y, air = 2.6 / b.r; b.vy += (GRAV * .75 - b.vy * air * 1.6) * dt; b.vx += (wind * .3 - b.vx) * Math.min(1, air * dt); b.x += b.vx * dt; b.y += b.vy * dt; if (b.x < 0 || b.x > W) { b.x = clamp(b.x, 0, W - 1); b.vx *= -.3; }
    for (const o of balls) { const dx = b.x - o.x, dy = b.y - o.y; let d = dx * dx + dy * dy; if (d < o.r * o.r) { d = Math.sqrt(d) + .01; const nx = dx / d, ny = dy / d, vn = b.vx * nx + b.vy * ny; b.x = o.x + nx * o.r; b.y = o.y + ny * o.r; if (vn < 0) { b.vx -= nx * vn * 1.15; b.vy -= ny * vn * 1.15; } break; } }
    let gone = false;
    for (const s of all) if (b.x >= s.L && b.x < s.R) { const top = topAt(s, b.x); if (b.y >= top && (!s.win || py < top + 12)) { const big = b.r > 3.3; addSnow(s, b.x, b.vol * (big ? .7 : 1), false); if (big) for (let q = 0; q < 3; q++) out.push({ x: b.x, y: py - 3, vx: rnd(-90, 90) + b.vx * .2, vy: rnd(-150, -40), vol: b.vol * .1, r: clamp(Math.sqrt(b.vol * .1 / PI) * .72, 1, 3) }); gone = true; break; } }
    if (!gone && b.y < H + 80) out.push(b);
  }
  bits = out;
}

/* ---------- drawing with the rendered pieces ---------- */
const LIDZ = [.72, .60, .835]; let pic = null; const SP = PACK.pos.spr, MK = n => P2(n);
// one rendered piece, its own origin put at (x, y), u pixels to one of its units
function spr(n, x, y, u, rot = 0, flip = 1, sx = 1, sy = 1) { const s = SP[n]; g.save(); g.translate(x, y); if (rot) g.rotate(rot); g.scale(flip * sx, sy); g.drawImage(pic, s[0], s[1], s[2], s[3], (s[4] - s[6] / 2) * u, (-s[5] - s[7] / 2) * u, s[6] * u, s[7] * u); g.restore(); }
let ballPic = {}; const tone = (n, dark) => { const k = n + dark; if (ballPic[k]) return ballPic[k]; const s = SP[n], c = document.createElement('canvas'); c.width = s[2]; c.height = s[3]; const q = c.getContext('2d'); q.drawImage(pic, s[0], s[1], s[2], s[3], 0, 0, s[2], s[3]); q.globalCompositeOperation = 'source-atop'; q.fillStyle = dark; q.fillRect(0, 0, s[2], s[3]); q.globalCompositeOperation = 'multiply'; return ballPic[k] = c; };
function snowball(x, y, r, a) { const f = ((a / TAU * 12) % 12 + 12) % 12, i = Math.floor(f), k = f - i; for (const [n, al] of [[i, 1], [(i + 1) % 12, k]]) { if (al < .04) continue; const c = tone('ball' + String(n).padStart(2, '0'), 'rgba(96,116,176,.20)'); g.globalAlpha = al; g.drawImage(c, x - r * 1.05, y - r * 1.05, r * 2.1, r * 2.1); } g.globalAlpha = 1; }
const soft = (() => { const c = document.createElement('canvas'); c.width = c.height = 64; const q = c.getContext('2d'), l = q.createRadialGradient(32, 32, 0, 32, 32, 32); l.addColorStop(0, 'rgba(238,243,255,1)'); l.addColorStop(.45, 'rgba(232,239,255,.85)'); l.addColorStop(1, 'rgba(226,234,255,0)'); q.fillStyle = l; q.fillRect(0, 0, 64, 64); return c; })(), dusky = (() => { const c = document.createElement('canvas'); c.width = c.height = 64; const q = c.getContext('2d'), l = q.createRadialGradient(32, 32, 0, 32, 32, 32); l.addColorStop(0, 'rgba(24,30,58,.62)'); l.addColorStop(.5, 'rgba(24,30,58,.30)'); l.addColorStop(1, 'rgba(24,30,58,0)'); q.fillStyle = l; q.fillRect(0, 0, 64, 64); return c; })();
const above = () => { const p = new Path2D(), h = ground.sm; p.moveTo(-200, -400); p.lineTo(-200, G - h[0]); for (let i = 0; i < h.length; i += 2) p.lineTo((i + .5) * COL, G - h[i] - 1); p.lineTo(W + 200, G - h[h.length - 1]); p.lineTo(W + 200, -400); p.closePath(); return p; };
function drawBall(b) {
  if (b.kind) return drawToy(b); const r = b.r, t = now, A = b.ang + b.rot, C = Math.cos(A), S_ = Math.sin(A), at_ = (u, v) => [b.x + (u * C - v * S_) * r, b.y + (u * S_ + v * C) * r], grow = k => { if (!(b.deco >> k & 1)) return 0; const q = clamp(b.grow[k], 0, 1), z = q - 1; return q <= 0 ? 0 : 1 + 2.7 * z ** 3 + 1.7 * z * z; };
  let s = grow(3); if (s) for (const q of [-1, 1]) { const lift = b.hurt ? -.6 : b.wave && q > 0 ? -.45 + .32 * Math.sin(t * 9) : .03 * Math.sin(t * 1.1 + q), [x, y] = at_(q * .80, -.16); spr('arm', x, y, r * .92 * s, A + q * lift, q); }
  if (held === b && magnet) { g.save(); g.globalAlpha = .55; g.drawImage(soft, b.x - r * 1.45, b.y - r * 1.45, r * 2.9, r * 2.9); g.restore(); }
  snowball(b.x, b.y, r, b.ang + b.rot * .3);
  const up = balls.find(k => k.up === b && k.oy < 0); if (up) { g.save(); g.beginPath(); g.arc(b.x, b.y, r * .985, 0, TAU); g.clip(); const w = up.r * 1.5; g.globalAlpha = .8; g.drawImage(dusky, up.x - w, up.y + up.r * .55 - w * .30, w * 2, w * .95); g.restore(); }
  s = grow(4); if (s) for (const [i, v] of [[0, -.34], [1, .06], [2, .46]]) { const [x, y] = at_(.015 * (i - 1), v); spr('coal' + i, x, y, r * .92 * s, A + i); }
  s = grow(0); if (s) {
    const u = b.look * .15, v = b.lookY * .08, k = 1 - Math.abs(b.look) * .12; for (const q of [-1, 1]) { const [x, y] = at_(u + q * .30 * k, -.22 + v); spr('coal' + (q + 1 >> 1), x, y, r * 1.0 * s, b.blink < .13 || b.hurt ? A : A + q, 1, 1, b.blink < .13 || b.hurt ? .22 : 1); }
    for (let i = -3; i <= 3; i++) { const [x, y] = b.hurt ? at_(u + Math.cos(i * .9) * .11, .50 + v + Math.sin(i * .9) * .09) : at_(u + i * .112 * k, .50 + v - i * i * (b.wave ? .030 : .021)); spr('coal' + ((i + 3) % 3), x, y, r * .50 * s, A + i * 2); }
    const [x, y] = at_(u * 1.4, .10 + v); spr('nose' + Math.round(clamp(b.look * 1.15, -1, 1) * 3 + 3), x, y, r * .82 * s, A);
  }
  s = grow(2); if (s) { const [x, y] = at_(0, .74); spr('scarf' + b.style % 3, x, y, r * .98 * s, A - b.lean * .5 + .015 * Math.sin(t * 1.9 + b.id)); }
  s = grow(1); if (s) { const k = (b.style / 3 | 0) % 3, [x, y] = at_(0, (k ? -.52 : -.78) - (b.hurt ? .5 * Math.sin(Math.min(1, b.hurt / .7) * PI) : 0)); spr('hat' + k, x, y, r * (k ? 1.0 : .93) * s, A - b.lean * .3 + (k ? 0 : .06)); }
  for (const k of balls) if (k.up === b) drawBall(k);
}
function drawToy(b) {
  const r = b.r; g.save(); g.translate(b.x, b.y); if (b.chute && b.st === 'free') g.rotate(Math.sin(now * 2.2 + b.id) * .22); g.rotate(b.ang);
  if (b.kind === 'gift') { const u = r * 1.9, n = b.style % 3; spr('box' + n, 0, r, u); spr('lid' + n, 0, r - u * LIDZ[n], u); }
  else { const n = b.style % 3, u = r * [1.75, 2.3, 2.1][n]; spr('toy' + n, 0, r, u); }
  g.restore();
}
function drawSnowOn(s) {   // what has settled on the wooden sign
  const h = s.sm, n = h.length; let any = 0; for (let i = 0; i < n; i++) any = Math.max(any, h[i]); if (any < .5) return; const p = new Path2D(); p.moveTo(s.L, s.T + 3); for (let i = 0; i < n; i++) p.lineTo(s.L + (i + .5) * COL, s.T - h[i]); p.lineTo(s.R, s.T + 3); for (let i = n - 1; i >= 0; i--) p.lineTo(s.L + (i + .5) * COL, s.T + Math.min(6, h[i] * .35) * (.6 + .4 * Math.sin(i * .21) * Math.sin(i * .083 + 2)) + 1); p.closePath();
  const l = g.createLinearGradient(0, s.T - any, 0, s.T + 6); l.addColorStop(0, '#d3dcf2'); l.addColorStop(.35, '#b4c0e0'); l.addColorStop(1, '#7f8dbb'); g.fillStyle = l; g.fill(p); g.save(); g.clip(p); g.globalAlpha = .5; if (grain) { g.fillStyle = grain; g.fillRect(s.L, s.T - any, s.R - s.L, any + 10); } g.restore(); g.strokeStyle = 'rgba(236,241,255,.55)'; g.lineWidth = 1.2; g.beginPath(); for (let i = 0; i < n; i++) if (h[i] > .5) g.lineTo(s.L + (i + .5) * COL, s.T - h[i] + .4); g.stroke();
}
let grain = null, signU = 60, ink = '';
const days = () => { const d = new Date(), y = d.getFullYear(), x = new Date(y, 11, 25), n = Math.round((x - new Date(y, d.getMonth(), d.getDate())) / 864e5); return n; };
function drawSign() {
  const w = wins[0]; if (!w) return; const u = signU, cx = w.x + w.w / 2, base = w.y + 1.6 * u; spr('sign', cx, base, u); const d = new Date(), n = days(), big = d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' }), small = !XMAS ? d.toLocaleDateString([], { weekday: 'long', month: 'long', day: 'numeric' }) : n === 0 ? 'Merry Christmas!' : n > 0 ? `${n} day${n > 1 ? 's' : ''} until Christmas` : 'Merry Christmas!';
  g.textAlign = 'center'; g.textBaseline = 'middle'; const paint = (t, y, f) => { g.font = f; g.fillStyle = 'rgba(12,8,6,.55)'; g.fillText(t, cx + 1, y + 1.5); g.fillStyle = '#d9cfb8'; g.globalAlpha = .88; g.fillText(t, cx, y); g.globalAlpha = 1; }; paint(big, w.y + u * .56, `600 ${u * .60}px Georgia,"Times New Roman",serif`); paint(small, w.y + u * 1.31, `${small.length > 22 ? u * .24 : u * .275}px Georgia,"Times New Roman",serif`);
}
/* ---------- Santa ---------- */
let santa = null, nextSanta = 8, gold = 0;
const skyY = x => santa.y + Math.sin(x * .0045 + santa.ph) * 20 * santa.k + Math.sin(x * .0013 + santa.ph) * 26 * santa.k, GAP = 1.75;
function sendSanta() { if (santa || !XMAS) return; const dir = rnd() < .5 ? 1 : -1, k = clamp(Math.min(W / 1500, H / 850), .5, 1.5), u = 40 * k; santa = { dir, k, u, x: dir > 0 ? -u * 14 : W + u * 14, y: Math.max(u * 2.6, H * rnd(.12, .23)), ph: rnd(TAU), hit: 0, drops: [rnd(.15, .45), rnd(.55, .85)], v: (W + 28 * u) / rnd(13, 17) }; }
function dropGift(x, y, vx) { if (!XMAS) return; const old = balls.filter(b => b.kind && b !== held); if (old.length > 9) balls.splice(balls.indexOf(old[0]), 1); balls.push(makeBall({ x, y, vx, vy: -30, r: rnd(22, 29) * clamp(H / 900, .8, 1.5), kind: 'gift', style: Math.floor(rnd(6)), chute: 1, skip: null })); }
const SX = x => E.view[0] + x / W * E.view[2], SY = y => E.view[1] + y / H * E.view[3], dust = (x, y, n, v, up = 0) => { for (let i = 0; i < n; i++) { const a = rnd(TAU), s = v * Math.sqrt(rnd()); GLSTAR(SX(x), SY(y), Math.cos(a) * s, Math.sin(a) * s - up, rnd(.4, 1.3), [1, .74, .34], { i: rnd(.8, 2.2), w: .0009, drag: 1.4, g: 2.4, sp: 1 }); } };
function stepSanta(dt) {
  if (!santa && now > nextSanta) { sendSanta(); nextSanta = now + rnd(30, 50); } if (!santa) return; const s = santa; s.x += s.v * s.dir * dt; s.hit = Math.max(0, s.hit - dt); const part = s.dir > 0 ? s.x / W : 1 - s.x / W; gold += dt * 60; while (gold > 1) { gold--; dust(s.x - s.dir * rnd(.6, 1.6) * s.u, skyY(s.x) + rnd(-.1, .5) * s.u, 1, .02); }
  if (s.drops.length && part > s.drops[0]) { s.drops.shift(); dropGift(s.x - s.dir * s.u * .8, skyY(s.x), s.dir * s.v * .35); }
  for (const b of balls.slice()) if (!b.kind && !b.up && b.st === 'free' && !s.hit && onSanta(b.x, b.y)) { hitSanta(); crumble(b); break; } if (s.dir > 0 ? s.x > W + 5 * s.u : s.x < -5 * s.u) santa = null;
}
const hitSanta = () => { const s = santa; s.hit = 1.2; for (let i = 0; i < 3; i++) dropGift(s.x + rnd(-30, 30), skyY(s.x) - 10, rnd(-170, 170)); }, onSanta = (x, y) => { const s = santa; if (!s || s.hit) return false; for (let i = 0; i < 7; i++) { const q = s.x + s.dir * i * 1.9 * s.u; if (len(x - q, y - skyY(q) + s.u * .4) < 1.15 * s.u) return true; } return false; };
function drawSanta() {
  const s = santa; if (!s) return; const { u, dir } = s, tilt = x => Math.atan2(skyY(x + 10) - skyY(x - 10), 20), wob = s.hit ? Math.sin(now * 26) * .10 * s.hit : 0, P_ = i => { const x = s.x + dir * (2.35 + i * GAP) * u; return [x, skyY(x)]; };
  const rein = far => { g.strokeStyle = 'rgba(60,34,22,.85)'; g.lineWidth = Math.max(.8, u * .030); g.beginPath(); g.moveTo(s.x + dir * u * .45, skyY(s.x) - u * .28 + far); for (let i = 0; i < 5; i++) { const [x, y] = P_(i); g.lineTo(x + dir * u * .2, y - u * .10 + far); } g.stroke(); };
  g.save(); g.globalAlpha = 1; const D = (i, far) => { const [x, y] = P_(i), f = Math.floor((now * 13 + i * 3 + (far ? 4 : 0)) % 8), hop = Math.sin(now * 10.2 + i * 2.4 + far * 3) * u * .05; spr('deer' + f, x + (far ? dir * u * .30 : 0), y + hop + u * .62 - (far ? u * .16 : 0), u * .80 * (far ? .96 : 1), tilt(x), dir); };
  for (let i = 0; i < 4; i++) D(i, 1); rein(-u * .14); for (let i = 0; i < 4; i++) D(i, 0); D(4, 0); { const [x, y] = P_(4), nx = x + dir * u * .98, ny = y - u * .62; g.globalCompositeOperation = 'lighter'; const l = g.createRadialGradient(nx, ny, 0, nx, ny, u * .34); l.addColorStop(0, 'rgba(255,90,60,.95)'); l.addColorStop(.25, 'rgba(255,40,25,.45)'); l.addColorStop(1, 'rgba(255,30,20,0)'); g.fillStyle = l; g.fillRect(nx - u * .34, ny - u * .34, u * .68, u * .68); g.globalCompositeOperation = 'source-over'; }
  rein(0); spr('sleigh', s.x, skyY(s.x) + u * .62, u * .92, tilt(s.x) + wob, dir); g.restore();
}
/* ---------- one picture ---------- */
function draw() {
  g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, c2.width, c2.height); g.setTransform(dpr, 0, 0, dpr, 0, 0); drawSanta(); const up = above(); g.save(); g.clip(up); drawSign(); g.restore(); drawSnowOn(wins[0] ? wins[0].s : ground);
  const big = [], fl = f => { const z = f.r * (f.r > 3.4 ? 2.3 : 1.7); g.globalAlpha = f.r > 3.4 ? .42 : clamp(.35 + f.r * .18, 0, .92); g.drawImage(soft, f.x - z, f.y - z, z * 2, z * 2); }; for (const f of flakes) f.r > 3.4 ? big.push(f) : fl(f); g.globalAlpha = 1;
  for (const b of balls) if (!b.up && b !== held) { const on = b.on === ground, y0 = topAt(ground, b.x), gap = y0 - (b.y + b.r); if (gap < b.r * 1.4) { const w = b.r * (1.25 + Math.max(0, gap) / b.r * .3); g.save(); g.globalAlpha = clamp(.95 - Math.max(0, gap) / b.r * .7, 0, 1); g.drawImage(dusky, b.x - w * .92, y0 - b.r * .10 - w * .10, w * 2.05, w * .55); g.restore(); } }
  g.save(); g.clip(up); for (const b of balls) if (!b.up && b !== held) drawBall(b); g.restore();
  for (const b of bits) { if (b.r > 2.6) snowball(b.x, b.y, b.r, b.vol + b.x * .02); else { const z = b.r * 1.5; g.globalAlpha = .9; g.drawImage(soft, b.x - z, b.y - z, z * 2, z * 2); } } g.globalAlpha = 1; if (held) drawBall(held); for (const s of shots) snowball(s.x, s.y, 11, s.x * .02);
  for (const f of big) fl(f); g.globalAlpha = 1; for (const s of splats) { const a = clamp((2.2 - s.age) / .9, 0, 1) * .95, slip = s.age * s.age * 9, q = tone('ball03', 'rgba(96,116,176,.20)'); g.globalAlpha = a; for (const [an, d, z, k] of s.p) { const r = z * s.r * 1.25; g.drawImage(q, s.x + Math.cos(an) * d * s.r - r, s.y + Math.sin(an) * d * s.r + slip * k - r, r * 2, r * 2); } g.drawImage(q, s.x - s.r * .8, s.y + slip - s.r * .72, s.r * 1.6, s.r * 1.44); g.globalAlpha = 1; }
}

/* ---------- mouse: click to pick up, click again to let go, so the desktop never sees a drag ---------- */
const winAt = (x, y) => wins.find(w => x > w.x && x < w.x + w.w && y > w.y && y < w.y + w.h), ballAt = (x, y) => { for (let i = balls.length - 1; i >= 0; i--) if (len(balls[i].x - x, balls[i].y - y) < balls[i].r + 3) return balls[i]; }, driftAt = (x, y) => surfs().find(s => x >= s.L && x < s.R && y > topAt(s, x) - 5 && y < (s.win ? s.T : H) + 1 && (s.win ? deep(s, x) > 3 : true));
const outfit = b => { if (!(b.deco || root(b).deco)) return; const t = root(b), s = (b.style + 1) % 30; for (const k of balls) if (root(k) === t) { k.style = (s + 3) % 30; k.grow[1] = k.grow[2] = 0; k.wave = 1.5; } }, point = e => { m.x = e.clientX; m.y = e.clientY; }; let lastTap = { t: 0, x: 0, y: 0 }, mode = 0, glee = 0, lampOn = 1, lampK = 1;
function openGift(b) { if (!balls.includes(b)) return; dust(b.x, b.y, 90, .34, .16); Object.assign(b, { kind: 'toy', chute: 0, vy: -420, vx: rnd(-90, 90), w: 0, ang: 0, st: 'free', on: null, idle: 0, style: Math.floor(rnd(30)) }); }
function take(b) { detach(b); Object.assign(b, { st: 'held', on: null, chute: 0, vx: 0, vy: 0, w: 0, gx: b.x - m.x, gy: b.y - m.y }); held = b; trail = [{ x: m.x, y: m.y, t: performance.now() }]; }
const scene = (x, y) => ({ x: SX(x), y: SY(y) }), TR = MK('tree'), W0 = MK('win0'), W1 = MK('win1'), DR = MK('door'), onTree = p => p.y > TR[0][1] && p.y < TR[1][1] && Math.abs(p.x - TR[0][0]) < (p.y - TR[0][1]) / (TR[2][1] - TR[0][1]) * (TR[3][0] - TR[2][0]) * .5 + .03, onCabin = p => [W0, W1, DR].some(q => p.x > q[0][0] - .01 && p.x < q[1][0] + .01 && p.y > q[1][1] - .02 && p.y < q[0][1] + .02);
const press = e => {
  if (e.button > 0) return; point(e); m.px = m.x; m.py = m.y; try { if (e.pointerId !== undefined && e.isTrusted) c2.setPointerCapture(e.pointerId); } catch {}
  const t = performance.now(), twice = t - lastTap.t < 500 && len(m.x - lastTap.x, m.y - lastTap.y) < 12, was = carry; lastTap = { t, x: m.x, y: m.y }; down = { x: m.x, y: m.y, t }; lastMove = t; pend = null; carry = false;
  if (twice) { const b = ballAt(m.x, m.y); if (b && (b.deco || b.kind === 'gift')) { if (held) letGo(); lastTap.t = 0; if (b.kind) openGift(b); else outfit(b); return; } }
  if (was && held) { letGo(); down.t = 0; return; }
  let b = ballAt(m.x, m.y); if (b) { pend = b; return; } if (onSanta(m.x, m.y)) { hitSanta(); return; }
  const s = driftAt(m.x, m.y); if (!s) { const p = scene(m.x, m.y); if (onTree(p)) { mode = (mode + 1) % 4; glee = 1; } else if (onCabin(p)) lampOn = lampOn ? 0 : 1; return; } const got = takeSnow(s, m.x, 26, 620); if (got < 40) return;
  b = makeBall({ x: m.x, y: m.y, r: clamp(Math.sqrt(got * 1.2 / PI), 7, 15) }); balls.push(b); spray(m.x, m.y - 6, 10, 0, -70, 90, 60); if (balls.length > 120) { const o = balls.find(o => o !== b && lone(o) && !o.kind); if (o) crumble(o); } take(b);
};
c2.addEventListener('pointerdown', press); c2.addEventListener('touchend', e => e.preventDefault(), { passive: false }); c2.addEventListener('mousedown', e => { if (!held && !pend && performance.now() - down.t > 100 && performance.now() - lastTap.t > 100) press(e); });
addEventListener('pointermove', e => {
  point(e); lastMove = performance.now(); if (pend && len(m.x - down.x, m.y - down.y) > 5) { const b = pend; pend = null; if (balls.includes(b)) take(b); }
  if (held) { const t = performance.now(); trail.push({ x: m.x, y: m.y, t }); while (trail.length > 2 && t - trail[0].t > 75) trail.shift(); c2.style.cursor = 'grabbing'; } else if (ground && E.ready) { const p = scene(m.x, m.y); c2.style.cursor = ballAt(m.x, m.y) || driftAt(m.x, m.y) ? 'grab' : onTree(p) || onCabin(p) || onSanta(m.x, m.y) ? 'pointer' : 'default'; }
});
function letGo() {
  pend = null; carry = false; const b = held; held = null; if (!b) return; Object.assign(b, { st: 'free', on: null, idle: 0, vx: 0, vy: 0 }); if (magnet) { const g_ = magnet; magnet = null; return attach(b, g_.o, g_.tx, g_.ty); }
  const a = trail[0], t = Math.max(.02, (performance.now() - a.t) / 1000), k = clamp(1.15 - b.r / 170, .55, 1.1); b.vx = clamp((m.x - a.x) / t * k, -3200, 3200); b.vy = clamp((m.y - a.y) / t * k, -3200, 3200); if (len(b.vx, b.vy) < 60) b.vx = b.vy = 0; b.w = b.vx / b.r * .35; b.skip = winAt(b.x, b.y) || null;
}
const release = e => { if (carry) return; const tap = e.pointerType !== 'touch' && len(m.x - down.x, m.y - down.y) < 6 && performance.now() - down.t < 450; if (tap && (pend || held)) { carry = true; return; } letGo(); };
addEventListener('pointerup', release); addEventListener('mouseup', release); addEventListener('pointercancel', letGo);
/* ---------- keeping your snowmen ---------- */
const KEY = 'snowmen2', packUp = a => Array.from(a, v => Math.round(v)), state = () => ({ W, H, ground: packUp(ground.h), sign: wins[0] ? packUp(wins[0].s.h) : [], balls: balls.filter(b => b !== held).map(b => ({ id: b.id, x: b.x, y: b.y, r: b.r, ang: b.ang, up: b.up ? b.up.id : 0, tx: b.tx, ty: b.ty, deco: b.deco, style: b.style, kind: b.kind, sunk: b.sunk, on: b.on && b.on.win ? 1 : 0 })) }), save = () => { try { localStorage.setItem(KEY, JSON.stringify(state())); } catch {} };
function load() {
  let d; try { d = JSON.parse(localStorage.getItem(KEY)); } catch {} if (!d || !d.balls || !d.ground) return false; const kx = W / d.W, by = {}; for (let i = 0; i < ground.h.length; i++) ground.h[i] = d.ground[Math.min(d.ground.length - 1, Math.floor(i / ground.h.length * d.ground.length))] || 0; ground.sm.set(ground.h); if (wins[0]) { const s = wins[0].s; for (let i = 0; i < s.h.length; i++) s.h[i] = d.sign[Math.floor(i / s.h.length * d.sign.length)] || 0; s.sm.set(s.h); }
  for (const v of d.balls) { if (v.kind && !XMAS) continue; const b = makeBall({ x: clamp(v.x * kx, v.r, W - v.r), y: v.y, r: v.r, ang: v.ang, tx: v.tx, ty: v.ty, ox: v.tx, oy: v.ty, deco: v.deco, style: v.style, kind: v.kind || '', sunk: v.sunk || 0, st: 'rest' }); by[v.id] = b; balls.push(b); }
  for (const v of d.balls) { const b = by[v.id]; if (!b) continue; if (v.up && by[v.up]) b.up = by[v.up]; else { b.up = null; b.on = v.on && wins[0] ? wins[0].s : ground; if (b.on.win) b.x = clamp(b.x, b.on.L + 2, b.on.R - 2); b.y = b.on.T - Math.min(b.sunk, deep(b.on, b.x)) - b.r; } } for (const b of balls) if (!b.up) place(b); return true;
}
/* ---------- fitting the screen ---------- */
let ht = null, HD = null, sized = '';
function fit() {
  const key = innerWidth + 'x' + innerHeight + 'x' + devicePixelRatio; if (key === sized) return; sized = key; const oldG = G, oldW = W, old = ground; W = innerWidth; H = innerHeight; dpr = Math.min(2, devicePixelRatio || 1); while (W * H * dpr * dpr > 4.2e6 && dpr > 1) dpr = Math.max(1, dpr - .25); c2.width = Math.round(W * dpr); c2.height = Math.round(H * dpr);
  const bar = innerHeight >= screen.height - 2 ? clamp(screen.height - screen.availHeight, window.WALL ? 48 : 0, 90) : 0; G = H - bar - 4;   // as a wallpaper the page also lies behind the taskbar
  ground = surface(0, G, W, null); for (let i = 0; i < ground.h.length; i++) ground.h[i] = old ? old.h[Math.min(i, old.h.length - 1)] || 0 : 0; if (old) ground.sm.set(ground.h);
  signU = clamp(H * .078, 34, 110); const w = signU * 3.3, x = Math.max(signU * .3, (.105 * AR - E.view[0]) / E.view[2] * W - w / 2), y = G - H * .335, was = wins[0]; if (W > 620) { const o = { kind: 'sign', x, y, w, h: signU * 1.6 }; o.s = surface(x, y + signU * .02, w, o); if (was) { for (let i = 0; i < o.s.h.length; i++) o.s.h[i] = was.s.h[Math.floor(i / o.s.h.length * was.s.h.length)] || 0; for (const b of balls) if (b.on === was.s) b.on = o.s; } wins = [o]; } else { for (const b of balls) if (was && b.on === was.s) { b.on = null; if (!b.up) b.st = 'free'; } wins = []; }
  if (old) for (const b of balls) { if (b.on === old) b.on = ground; if (!b.up) { b.x = clamp(b.x * W / oldW, b.r, Math.max(b.r, W - b.r)); if (b.on === ground) b.y += G - oldG; else if (b.on) b.y = b.on.T - b.r; place(b); } }
  HD = new Float32Array(256); 
}
function begin() {
  if (load()) return; for (let i = 0; i < ground.h.length; i++) ground.h[i] = H * (.066 + .016 * Math.sin(i * .021) + .009 * Math.sin(i * .053 + 1)); ground.sm.set(ground.h); if (wins[0]) { const s = wins[0].s; for (let i = 0; i < s.h.length; i++) s.h[i] = H * .013 * (1 + .25 * Math.sin(i * .11)); s.sm.set(s.h); }
  const px_ = (MK('post')[0][0] - E.view[0]) / E.view[2] * W, x = W * (Math.abs(px_ / W - .5) < .07 ? .555 : .46), k = H / 900 * 1.02, b = makeBall({ x, r: 58 * k, st: 'rest', on: ground, style: 3 }); b.y = G - deep(ground, x) + b.r * .2 - b.r; balls.push(b); let up = b; for (const r of [43, 31]) { const n = makeBall({ r: r * k, up, st: 'rest', ty: -(r * k + up.r) * .86, oy: -(r * k + up.r) * .86, style: 3 }); balls.push(n); up = n; } place(b); dress(b);
}
const HN = 512; let htex = null, hb = new Float32Array(HN);
SCENE({ pack: PACK, focus: [.5, .8], hint: 'Click the snow to pick up a snowball. Click again to throw or stack it. Two or three make a snowman', mips: ['bg', 'lp'], wind: .006, G: .02,
  glsl: `uniform sampler2D bg,lp,l0,l1,mk,hts;uniform float S0,S1,S2,S3,lk,gy;uniform vec4 TT;uniform vec3 TC[4];
vec3 tree(vec2 j){vec3 a=L(l0,j)*S2;float b=L(l1,j).r*S3;return a.r*TC[0]*TT.x+a.g*TC[1]*TT.y+a.b*TC[2]*TT.z+b*TC[3]*TT.w;}
float hg(float x){return texture(hts,vec2(x,.5)).r;}
vec3 back(vec2 i,float l){return Ll(bg,i,l)*S0*1.2+Ll(lp,i,l)*S1*lk;}
vec3 scene(vec2 u,vec2 i){vec2 j=i;vec3 c=back(j,0.);float sky=texture(mk,i).b;float tw=.90+.10*sin(t*2.1+vn(u*60.)*20.);
c+=tree(j)*tw*1.25;
c+=stars(u,.05)*sky*.40*smoothstep(.45,.0,u.y);
float y=1.-s.y,px1=1./px.y;float h=hg(s.x),top=gy-h;float fz=(vn(vec2(gl_FragCoord.x*.55,3.))-.5)*1.6*px1;float d=y-top+fz;
if(d>-2.*px1){float e=6./px.x;float sl=(hg(s.x+e)-hg(s.x-e))/(2.*e)*px.y/px.x;float sl2=(hg(s.x+e*5.)-hg(s.x-e*5.))/(10.*e)*px.y/px.x;vec2 p=u*vec2(1.,1.);
float b0=fb(p*vec2(7.,15.)),bx=fb((p+vec2(.006,0.))*vec2(7.,15.))-b0,by=fb((p+vec2(0.,.006))*vec2(7.,15.))-b0;float f0=vn(p*230.)*.6+vn(p*480.)*.4;
vec3 base=mix(back(vec2(i.x,.93),5.),back(vec2(i.x,.90),6.5),.5)+tree(vec2(i.x,.90))*1.6;
float crest=exp(-max(d,0.)*38.),li=.80+.55*crest-.42*sl2*.8-.20*sl;li*=1.+bx*1.7-by*1.5;li*=.93+.14*f0;li*=1.-.30*smoothstep(.02,.16,d);li=max(li,.25);
base=mix(base,vec3(dot(base,vec3(.333)))*vec3(.86,.96,1.28),.45);vec3 w=base*li*1.55;float gz=hh(floor(gl_FragCoord.xy/1.6));w+=step(.9975,gz)*smoothstep(-.2,1.,sin(t*1.3+gz*9000.))*base*2.2;c=mix(c,w,smoothstep(-px1,px1,d));}
vec4 S=spr(u,0.);c=c*(1.-S.a)+S.rgb;return c+fire(u,0.)+glowf(u)*.8;}`,
  uniforms() {
    for (let i = 0; i < HN; i++) hb[i] = ground.sm[Math.min(ground.sm.length - 1, Math.floor((i + .5) / HN * ground.sm.length))] / H; gl.activeTexture(gl.TEXTURE15); gl.bindTexture(gl.TEXTURE_2D, htex); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 4); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, HN, 1, gl.RED, gl.FLOAT, hb); gl.activeTexture(gl.TEXTURE0);
    const t = now, q = n => mode === 0 ? .92 + .08 * Math.sin(t * 1.1 + n * 1.7) : mode === 1 ? .22 + 1.1 * Math.max(0, Math.cos(t * 1.5 - n * TAU / 4)) ** 2 : mode === 2 ? .35 + .8 * (Math.floor(t * 1.6) % 2 === n % 2 ? 1 : 0) : (n === 1 ? 1 : .0) + (n === 1 ? 0 : .0), T = [0, 1, 2, 3].map(n => q(n) * (XMAS ? 1 : n === 1 ? .0 : 0)); if (!XMAS) T.fill(0); this.tk = (this.tk || T).map((v, i) => v + (T[i] - v) * .12);
    return { S0: E.sc.bg, S1: E.sc.lp, lk: lampK * (1 + .02 * Math.sin(t * 7)), S2: E.sc.l0, S3: E.sc.l1, TC: PACK.pos.tc, TT: this.tk, gy: G / H };
  },
  targets: () => ({ hts: htex }),
  async init() { htex = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, htex); gl.texImage2D(gl.TEXTURE_2D, 0, gl.R16F, HN, 1, 0, gl.RED, gl.FLOAT, null); for (const [q, w] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, q, w); pic = new Image(); pic.src = PACK.img._spr; await pic.decode(); const k = document.createElement('canvas'); k.width = k.height = 128; const q = k.getContext('2d'), d = q.createImageData(128, 128); for (let i = 0; i < 128 * 128; i++) { const v = rnd() < .5 ? 255 : 40; d.data[i * 4] = d.data[i * 4 + 1] = d.data[i * 4 + 2] = v; d.data[i * 4 + 3] = rnd() * 46; } q.putImageData(d, 0, 0); grain = g.createPattern(k, 'repeat'); },
  resize() { const first = !ground; fit(); if (first) { begin(); setInterval(save, 5000); addEventListener('pagehide', save); document.addEventListener('visibilitychange', () => { if (document.hidden) save(); }); } },
  step(dt) {
    now += dt; lampK += (lampOn - lampK) * Math.min(1, dt * 5); if (m.px > -900) { m.dx = m.x - m.px; m.dy = m.y - m.py; } m.px = m.x; m.py = m.y; if (held && trail.length > 1 && performance.now() - trail[trail.length - 1].t > 75) trail = [{ x: m.x, y: m.y, t: performance.now() - 20 }]; if (carry && held && performance.now() - lastMove > 15000) letGo();
    stepBalls(dt); for (const b of balls) if (b.chute && b.st === 'free') { if (b.vy > 190) b.vy = 190; if (rnd() < dt * 9) dust(b.x, b.y, 1, .015); } else if (b.chute) b.chute = 0; stepSnow(dt); for (const s of surfs()) slump(s, dt); stepSanta(dt);
    const ch = MK('chim')[0]; if (rnd() < dt * 2.4) engineGlow(ch[0] + rnd(-.004, .004), ch[1] - .012, rnd(.010, .016), .17, rnd(-.002, .006), -.020, { c: [.055, .065, .095], up: .012, life: rnd(6, 10) });
  },
  draw
});
window.snow = { get balls() { return balls; }, get wins() { return wins; }, get ground() { return ground; }, get held() { return held; }, get santa() { return santa; }, get magnet() { return magnet; }, get carry() { return carry; }, get mode() { return mode; }, get lamp() { return lampOn; }, get now() { return now; }, send: sendSanta, topAt, save, drop: dropGift };
})();
