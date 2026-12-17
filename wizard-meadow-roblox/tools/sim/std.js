'use strict';
// Ken Perlin's improved noise (what Roblox's math.noise is based on); 0 at integer points
const PERM = (() => { const p = [151,160,137,91,90,15,131,13,201,95,96,53,194,233,7,225,140,36,103,30,69,142,8,99,37,240,21,10,23,190,6,148,247,120,234,75,0,26,197,62,94,252,219,203,117,35,11,32,57,177,33,88,237,149,56,87,174,20,125,136,171,168,68,175,74,165,71,134,139,48,27,166,77,146,158,231,83,111,229,122,60,211,133,230,220,105,92,41,55,46,245,40,244,102,143,54,65,25,63,161,1,216,80,73,209,76,132,187,208,89,18,169,200,196,135,130,116,188,159,86,164,100,109,198,173,186,3,64,52,217,226,250,124,123,5,202,38,147,118,126,255,82,85,212,207,206,59,227,47,16,58,17,182,189,28,42,223,183,170,213,119,248,152,2,44,154,163,70,221,153,101,155,167,43,172,9,129,22,39,253,19,98,108,110,79,113,224,232,178,185,112,104,218,246,97,228,251,34,242,193,238,210,144,12,191,179,162,241,81,51,145,235,249,14,239,107,49,192,214,31,181,199,106,157,184,84,204,176,115,121,50,45,127,4,150,254,138,236,205,93,222,114,67,29,24,72,243,141,128,195,78,66,215,61,156,180]; return p.concat(p); })();
function perlin(x, y, z) {
  const fade = t => t * t * t * (t * (t * 6 - 15) + 10), lerp = (t, a, b) => a + t * (b - a);
  const grad = (h, x, y, z) => { h &= 15; const u = h < 8 ? x : y, v = h < 4 ? y : (h === 12 || h === 14 ? x : z); return ((h & 1) ? -u : u) + ((h & 2) ? -v : v); };
  const X = Math.floor(x) & 255, Y = Math.floor(y) & 255, Z = Math.floor(z) & 255;
  x -= Math.floor(x); y -= Math.floor(y); z -= Math.floor(z);
  const u = fade(x), v = fade(y), w = fade(z), P = PERM;
  const A = P[X] + Y, AA = P[A] + Z, AB = P[A + 1] + Z, B = P[X + 1] + Y, BA = P[B] + Z, BB = P[B + 1] + Z;
  return lerp(w, lerp(v, lerp(u, grad(P[AA], x, y, z), grad(P[BA], x - 1, y, z)), lerp(u, grad(P[AB], x, y - 1, z), grad(P[BB], x - 1, y - 1, z))),
    lerp(v, lerp(u, grad(P[AA + 1], x, y, z - 1), grad(P[BA + 1], x - 1, y, z - 1)), lerp(u, grad(P[AB + 1], x, y - 1, z - 1), grad(P[BB + 1], x - 1, y - 1, z - 1))));
}
const { LuaTable, LuaError, UserData, isUD, type, typeofR, truthy, fmtNum } = require('./lua');

function tbl(obj) { const t = new LuaTable(); for (const k in obj) t.set(k, obj[k]); return t; }
function arr(list) { const t = new LuaTable(); list.forEach((v, i) => t.set(i + 1, v)); return t; }
const fn = f => (args, I) => { const r = f(I, ...args); return Array.isArray(r) ? r : (r === undefined ? [] : [r]); };
const fnA = f => (args, I) => f(I, args); // raw

// ── Lua patterns → JS RegExp ──
const CLASSES = { a: 'A-Za-z', d: '0-9', l: 'a-z', s: ' \\t\\n\\r\\f\\v', u: 'A-Z', w: 'A-Za-z0-9', x: '0-9A-Fa-f', p: '!-\\/:-@\\[-`{-~', c: '\\x00-\\x1f\\x7f', g: '!-~' };
function patToRe(p, I) {
  let out = '', i = 0, groups = 0;
  const esc = c => /[\\^$.*+?()[\]{}|\/-]/.test(c) ? '\\' + c : c;
  const cls = (c, inSet) => {
    const lo = c.toLowerCase();
    if (CLASSES[lo]) { const body = CLASSES[lo]; if (c === lo) return inSet ? body : '[' + body + ']'; return inSet ? null : '[^' + body + ']'; }
    return inSet ? esc(c) : esc(c);
  };
  if (p[0] === '^') { out += '^'; i = 1; }
  while (i < p.length) {
    let c = p[i], atom;
    if (c === '%') {
      const n = p[i + 1];
      if (n === 'b' || n === 'f') throw I.err('pattern %' + n + ' not supported by the simulator');
      if (/[1-9]/.test(n)) { atom = '\\' + n; i += 2; }
      else { atom = cls(n, false); i += 2; }
    } else if (c === '[') {
      let j = i + 1, set = '[';
      if (p[j] === '^') { set += '^'; j++; }
      let first = true;
      while (j < p.length && (p[j] !== ']' || first)) {
        first = false;
        if (p[j] === '%') { const n = p[j + 1]; const b = cls(n, true); if (b === null) throw I.err('negated class inside set not supported'); set += b; j += 2; }
        else if (p[j + 1] === '-' && p[j + 2] && p[j + 2] !== ']') { set += esc(p[j]) + '-' + esc(p[j + 2]); j += 3; }
        else { set += esc(p[j]); j++; }
      }
      set += ']'; atom = set; i = j + 1;
    } else if (c === '(') { if (p[i + 1] === ')') { atom = '()'; groups++; i += 2; out += atom; continue; } groups++; out += '('; i++; continue; }
    else if (c === ')') { out += ')'; i++; continue; }
    else if (c === '.') { atom = '[\\s\\S]'; i++; }
    else if (c === '$' && i === p.length - 1) { out += '$'; i++; continue; }
    else { atom = esc(c); i++; }
    const q = p[i];
    if (q === '*' || q === '+' || q === '?') { atom += q; i++; }
    else if (q === '-') { atom += '*?'; i++; }
    out += atom;
  }
  return out;
}
function match1(I, s, p, init, wantPos) {
  init = init === undefined ? 1 : init; if (init < 0) init = Math.max(1, s.length + init + 1); if (init > s.length + 1) return null;
  const re = new RegExp(patToRe(p, I), 'g');
  if (p[0] === '^') { const r2 = new RegExp(patToRe(p, I).slice(1), 'y'); r2.lastIndex = init - 1; const m = r2.exec(s); return m; }
  re.lastIndex = init - 1; return re.exec(s);
}
function caps(m) { if (m.length === 1) return [m[0]]; return m.slice(1).map((c, i) => c === '' && false ? m.index + 1 : c); }

function makeStd(I, log) {
  const G = I.G;
  const S = {
    byte: fn((I, s, i, j) => { s = I.tostring(s); i = i === undefined ? 1 : i; j = j === undefined ? i : j; if (i < 0) i = s.length + i + 1; if (j < 0) j = s.length + j + 1; const r = []; for (let k = Math.max(1, i); k <= Math.min(j, s.length); k++) r.push(s.charCodeAt(k - 1)); return r; }),
    char: fnA((I, a) => [String.fromCharCode(...a.map(x => x & 255))]),
    sub: fn((I, s, i, j) => { s = typeof s === 'number' ? fmtNum(s) : s; if (typeof s !== 'string') throw I.err('invalid argument #1 to sub (string expected, got ' + typeofR(s) + ')'); const n = s.length; i = i === undefined ? 1 : Math.floor(i); j = j === undefined ? n : Math.floor(j); if (i < 0) i = Math.max(1, n + i + 1); if (i === 0) i = 1; if (j < 0) j = n + j + 1; if (j > n) j = n; return i > j ? '' : s.slice(i - 1, j); }),
    len: fn((I, s) => s.length),
    lower: fn((I, s) => s.toLowerCase()), upper: fn((I, s) => s.toUpperCase()),
    rep: fn((I, s, n, sep) => { n = Math.floor(n); if (n <= 0) return ''; return sep ? Array(n).fill(s).join(sep) : s.repeat(n); }),
    reverse: fn((I, s) => s.split('').reverse().join('')),
    format: fnA((I, a) => [sformat(I, a)]),
    find: fn((I, s, p, init, plain) => {
      s = I.tostring(s); init = init === undefined ? 1 : init; if (init < 0) init = Math.max(1, s.length + init + 1);
      if (plain || !/[\^$*+?.()[\]%-]/.test(p)) { const k = s.indexOf(p, init - 1); return k < 0 ? undefined : [k + 1, k + p.length]; }
      const m = match1(I, s, p, init); if (!m) return undefined; return [m.index + 1, m.index + m[0].length, ...(m.length > 1 ? m.slice(1) : [])];
    }),
    match: fn((I, s, p, init) => { s = I.tostring(s); const m = match1(I, s, p, init); if (!m) return undefined; return m.length > 1 ? m.slice(1) : [m[0]]; }),
    gmatch: fn((I, s, p) => { const re = new RegExp(patToRe(p, I), 'g'); return (args) => { const m = re.exec(s); if (!m) return [undefined]; if (m[0] === '') re.lastIndex++; return m.length > 1 ? m.slice(1) : [m[0]]; }; }),
    gsub: fn((I, s, p, repl, max) => {
      s = I.tostring(s); const re = new RegExp(patToRe(p, I), 'g'); let count = 0;
      const out = s.replace(re, (...m) => {
        const groups = m.slice(1, -2); const whole = m[0];
        if (max !== undefined && count >= max) return whole; count++;
        const first = groups.length ? groups[0] : whole;
        if (typeof repl === 'string' || typeof repl === 'number') return String(repl).replace(/%([0-9%])/g, (_, d) => d === '%' ? '%' : d === '0' ? whole : (groups[+d - 1] !== undefined ? groups[+d - 1] : whole));
        let v; if (repl instanceof LuaTable) v = I.index(repl, first); else v = I.call(repl, groups.length ? groups : [whole])[0];
        if (v === undefined || v === false) return whole; return I.tostring(v);
      });
      return [out, count];
    }),
    split: fn((I, s, sep) => { sep = sep === undefined ? ',' : sep; return arr(sep === '' ? s.split('') : s.split(sep)); }),
  };
  const strlib = tbl(S);
  G.set('string', strlib);
  I.stringMeta = tbl({ __index: strlib });

  const M = {
    abs: Math.abs, ceil: Math.ceil, floor: Math.floor, sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, asin: Math.asin, acos: Math.acos, exp: Math.exp,
    atan: (y, x) => x === undefined ? Math.atan(y) : Math.atan2(y, x), atan2: Math.atan2, log: (x, b) => b === undefined ? Math.log(x) : Math.log(x) / Math.log(b), log10: Math.log10,
    pow: Math.pow, fmod: (a, b) => a % b, modf: x => [Math.trunc(x), x - Math.trunc(x)], deg: x => x * 180 / Math.PI, rad: x => x * Math.PI / 180,
    sign: x => (x > 0 ? 1 : x < 0 ? -1 : 0), round: x => (x >= 0 ? Math.floor(x + 0.5) : -Math.floor(-x + 0.5)),
    clamp: null, noise: (x, y, z) => perlin(x || 0, y || 0, z || 0),
    lerp: (a, b, t) => a + (b - a) * t, map: (x, a, b, c, d) => c + (x - a) * (d - c) / (b - a),
  };
  const ML = new LuaTable();
  for (const k in M) if (M[k]) ML.set(k, fnA((I, a) => { for (let i = 0; i < M[k].length; i++) if (typeof a[i] !== 'number') { const n = I.tonumber(a[i]); if (n === undefined && !(k === 'atan' && i === 1) && !(k === 'log' && i === 1) && !(k === 'noise' && i > 0)) throw I.err('invalid argument #' + (i + 1) + ' to \'' + k + '\' (number expected, got ' + typeofR(a[i]) + ')'); a[i] = n; } const r = M[k](...a); return Array.isArray(r) ? r : [r]; }));
  ML.set('clamp', fn((I, x, a, b) => { if (typeof x !== 'number' || typeof a !== 'number' || typeof b !== 'number') throw I.err('invalid argument to clamp (number expected)'); if (a > b) throw I.err('invalid argument #3 to \'clamp\' (max must be greater than or equal to min)'); return Math.min(b, Math.max(a, x)); }));
  ML.set('max', fnA((I, a) => { if (!a.length) throw I.err('bad argument #1 to max'); a.forEach((v, i) => { if (typeof v !== 'number') throw I.err('invalid argument #' + (i + 1) + ' to \'max\' (number expected, got ' + typeofR(v) + ')'); }); return [Math.max(...a)]; }));
  ML.set('min', fnA((I, a) => { a.forEach((v, i) => { if (typeof v !== 'number') throw I.err('invalid argument #' + (i + 1) + ' to \'min\' (number expected, got ' + typeofR(v) + ')'); }); return [Math.min(...a)]; }));
  let seed = 12345; const rnd = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
  ML.set('random', fn((I, a, b) => { const r = rnd(); if (a === undefined) return r; if (b === undefined) { b = a; a = 1; } a = Math.floor(a); b = Math.floor(b); if (a > b) throw I.err("invalid argument #2 to 'random' (interval is empty)"); return a + Math.floor(r * (b - a + 1)); }));
  ML.set('randomseed', fn(() => { }));
  ML.set('pi', Math.PI); ML.set('huge', Infinity);
  G.set('math', ML);

  const T = {
    insert: fnA((I, a) => { const t = a[0]; if (!(t instanceof LuaTable)) throw I.err("invalid argument #1 to 'insert' (table expected, got " + typeofR(t) + ')'); if (a.length === 2) { t.set(t.length() + 1, a[1]); return []; } const pos = a[1], v = a[2], n = t.length(); if (pos < 1 || pos > n + 1) throw I.err("invalid argument #2 to 'insert' (position out of bounds)"); for (let i = n; i >= pos; i--) t.set(i + 1, t.get(i)); t.set(pos, v); return []; }),
    remove: fn((I, t, pos) => { if (!(t instanceof LuaTable)) throw I.err("invalid argument #1 to 'remove' (table expected, got " + typeofR(t) + ')'); const n = t.length(); if (n === 0) return undefined; pos = pos === undefined ? n : pos; const v = t.get(pos); for (let i = pos; i < n; i++) t.set(i, t.get(i + 1)); t.set(n, undefined); return [v]; }),
    concat: fn((I, t, sep, i, j) => { sep = sep || ''; i = i || 1; j = j === undefined ? t.length() : j; const r = []; for (let k = i; k <= j; k++) { const v = t.get(k); if (typeof v !== 'string' && typeof v !== 'number') throw I.err("invalid value (at index " + k + ") in table for 'concat'"); r.push(typeof v === 'number' ? fmtNum(v) : v); } return r.join(sep); }),
    sort: fn((I, t, cmp) => { const n = t.length(); const a = []; for (let k = 1; k <= n; k++) a.push(t.get(k)); a.sort((x, y) => { if (cmp) { if (truthy(I.call(cmp, [x, y])[0])) return -1; if (truthy(I.call(cmp, [y, x])[0])) return 1; return 0; } return I.lt(x, y) ? -1 : I.lt(y, x) ? 1 : 0; }); a.forEach((v, k) => t.set(k + 1, v)); }),
    unpack: fnA((I, a) => { const t = a[0], i = a[1] === undefined ? 1 : a[1], j = a[2] === undefined ? t.length() : a[2]; const r = []; for (let k = i; k <= j; k++) r.push(t.get(k)); return r; }),
    pack: fnA((I, a) => { const t = arr(a); t.set('n', a.length); return [t]; }),
    find: fn((I, t, v, init) => { for (let k = init || 1; k <= t.length(); k++) if (I.eq(t.get(k), v)) return k; return undefined; }),
    create: fn((I, n, v) => { const t = new LuaTable(); if (v !== undefined) for (let k = 1; k <= n; k++) t.set(k, v); return t; }),
    clear: fn((I, t) => { t.hash.clear(); t.border = 0; }),
    clone: fn((I, t) => { const c = new LuaTable(); for (const [k, v] of t.hash) c.set(k, v); c.mt = t.mt; return c; }),
    freeze: fn((I, t) => { t.frozen = true; return t; }), isfrozen: fn((I, t) => !!t.frozen),
    getn: fn((I, t) => t.length()), maxn: fn((I, t) => { let m = 0; for (const k of t.hash.keys()) if (typeof k === 'number' && k > m) m = k; return m; }),
    move: fn((I, a1, f, e, t, a2) => { a2 = a2 || a1; for (let k = f; k <= e; k++) a2.set(t + k - f, a1.get(k)); return a2; }),
  };
  G.set('table', tbl(T));
  G.set('unpack', T.unpack);

  G.set('print', fnA((I, a) => { log('print', a.map(v => I.tostring(v)).join(' ')); return []; }));
  G.set('warn', fnA((I, a) => { log('warn', a.map(v => I.tostring(v)).join(' ')); return []; }));
  G.set('error', fn((I, m, level) => { if (typeof m === 'string' && level !== 0) m = I.file + ':' + I.line + ': ' + m; throw new LuaError(m, I.traceback()); }));
  G.set('assert', fnA((I, a) => { if (!truthy(a[0])) throw I.err(a.length > 1 ? I.tostring(a[1]) : 'assertion failed!'); return a; }));
  const protect = (I, f, args, handler) => {
    const depth = I.stack.length, cd = I.callDepth;
    try { return [true, ...I.call(f, args)]; }
    catch (e) {
      I.stack.length = depth; I.callDepth = cd;
      if (e && e.name === 'ThreadStop') throw e;
      let v = e instanceof LuaError ? e.value : (I.file + ':' + I.line + ': ' + (e && e.message));
      if (!(e instanceof LuaError)) log('jserror', String(e && e.stack).split('\n').slice(0, 4).join(' | '));
      if (handler) return [false, ...I.call(handler, [v])];
      return [false, v];
    }
  };
  G.set('pcall', fnA((I, a) => protect(I, a[0], a.slice(1))));
  G.set('xpcall', fnA((I, a) => protect(I, a[0], a.slice(2), a[1])));
  G.set('type', fn((I, v) => type(v)));
  G.set('typeof', fn((I, v) => typeofR(v)));
  G.set('tostring', fn((I, v) => I.tostring(v)));
  G.set('tonumber', fn((I, v, base) => { if (base) { const n = parseInt(v, base); return isNaN(n) ? undefined : n; } return I.tonumber(v); }));
  G.set('rawget', fn((I, t, k) => t.get(k)));
  G.set('rawset', fn((I, t, k, v) => { t.set(k, v); return t; }));
  G.set('rawequal', fn((I, a, b) => a === b));
  G.set('rawlen', fn((I, t) => typeof t === 'string' ? t.length : t.length()));
  G.set('setmetatable', fn((I, t, m) => { if (!(t instanceof LuaTable)) throw I.err("invalid argument #1 to 'setmetatable' (table expected, got " + typeofR(t) + ')'); t.mt = m || null; return t; }));
  G.set('getmetatable', fn((I, t) => { const m = I.getmeta(t); if (m && m.get('__metatable') !== undefined) return m.get('__metatable'); return m || undefined; }));
  G.set('select', fnA((I, a) => { const n = a[0]; if (n === '#') return [a.length - 1]; if (n < 0) return a.slice(n); return a.slice(n); }));
  G.set('next', fn((I, t, k) => { const keys = Array.from(t.hash.keys()); let i = k === undefined ? 0 : keys.indexOf(k) + 1; if (i === 0 && k !== undefined) throw I.err('invalid key to next'); while (i < keys.length) { const v = t.hash.get(keys[i]); if (v !== undefined) return [keys[i], v]; i++; } return undefined; }));
  G.set('pairs', fn((I, t) => { if (!(t instanceof LuaTable)) throw I.err("invalid argument #1 to 'pairs' (table expected, got " + typeofR(t) + ')'); return [I.pairsIter(t), t, undefined]; }));
  G.set('ipairs', fn((I, t) => { if (!(t instanceof LuaTable)) throw I.err("invalid argument #1 to 'ipairs' (table expected, got " + typeofR(t) + ')'); let i = 0; return [() => { i++; const v = t.get(i); return v === undefined ? [undefined] : [i, v]; }, t, 0]; }));
  G.set('_G', G);
  G.set('_VERSION', 'Luau');
  G.set('gcinfo', fn(() => 1000));
  G.set('collectgarbage', fn(() => 1000));
  G.set('newproxy', fn(() => new LuaTable()));
  G.set('os', tbl({ clock: fn(I => I.clock()), time: fn((I, t) => t ? 0 : Math.floor(I.clock() + 1.7e9)), date: fn((I, f) => tbl({ year: 2026, month: 12, day: 2, hour: 12, min: 0, sec: 0, wday: 4, yday: 336 })), difftime: fn((I, a, b) => a - b) }));
  G.set('debug', tbl({ traceback: fn((I, m) => (m ? I.tostring(m) + '\n' : '') + I.traceback()), info: fn(() => undefined), profilebegin: fn(() => { }), profileend: fn(() => { }) }));
  G.set('utf8', tbl({ char: fnA((I, a) => [Buffer.from(String.fromCodePoint(...a), 'utf8').toString('latin1')]), charpattern: '[\x00-\x7F\xC2-\xF4][\x80-\xBF]*', len: fn((I, s) => Buffer.from(s, 'latin1').toString('utf8').length), codes: fn((I, s) => { const cps = Array.from(Buffer.from(s, 'latin1').toString('utf8')); let i = 0, pos = 1; return [() => { if (i >= cps.length) return [undefined]; const c = cps[i++]; const p = pos; pos += Buffer.from(c, 'utf8').length; return [p, c.codePointAt(0)]; }, s, 0]; }), codepoint: fn((I, s, i) => Buffer.from(s.slice((i || 1) - 1), 'latin1').toString('utf8').codePointAt(0)) }));
  G.set('bit32', tbl({ band: fnA((I, a) => [a.reduce((x, y) => (x & y) >>> 0, 0xffffffff)]), bor: fnA((I, a) => [a.reduce((x, y) => (x | y) >>> 0, 0)]), bxor: fnA((I, a) => [a.reduce((x, y) => (x ^ y) >>> 0, 0)]), lshift: fn((I, x, n) => (x << n) >>> 0), rshift: fn((I, x, n) => x >>> n), bnot: fn((I, x) => (~x) >>> 0), extract: fn((I, x, f, w) => (x >>> f) & ((1 << (w || 1)) - 1)) }));
  G.set('coroutine', tbl({
    wrap: fn((I, f) => { let done = false; return (args) => { if (done) throw I.err('cannot resume dead coroutine'); done = true; return I.call(f, args); }; }),
    create: fn((I, f) => ({ isThread: true, f })), running: fn(I => ({ isThread: true })), isyieldable: fn(() => true),
    resume: fnA((I, a) => { try { return [true, ...I.call(a[0].f, a.slice(1))]; } catch (e) { return [false, e.value || e.message]; } }),
    yield: fn(() => { throw new LuaError('coroutine.yield not supported in simulator'); }), status: fn(() => 'dead'), close: fn(() => true),
  }));
  // buffer
  class Buf extends UserData { constructor(n) { super(); this.b = Buffer.alloc(n); this.typeName = 'buffer'; } index() { throw I.err('attempt to index buffer'); } tostring() { return 'buffer'; } }
  const chk = (I, b, off, n) => { if (!(b instanceof Buf)) throw I.err('invalid argument #1 (buffer expected, got ' + typeofR(b) + ')'); if (off < 0 || off + n > b.b.length || !Number.isInteger(off)) throw I.err('buffer access out of bounds'); };
  const B = { create: fn((I, n) => new Buf(n)), len: fn((I, b) => b.b.length), fromstring: fn((I, s) => { const b = new Buf(s.length); b.b.write(s, 'latin1'); return b; }), tostring: fn((I, b) => b.b.toString('latin1')),
    copy: fn((I, t, to, s, so, n) => { so = so || 0; n = n === undefined ? s.b.length - so : n; s.b.copy(t.b, to || 0, so, so + n); }), fill: fn((I, b, off, v, n) => { b.b.fill(v, off, n === undefined ? undefined : off + n); }),
    readstring: fn((I, b, off, n) => { chk(I, b, off, n); return b.b.toString('latin1', off, off + n); }), writestring: fn((I, b, off, s) => { chk(I, b, off, s.length); b.b.write(s, off, 'latin1'); }) };
  for (const [k, n, r, w] of [['u8', 1, 'readUInt8', 'writeUInt8'], ['i8', 1, 'readInt8', 'writeInt8'], ['u16', 2, 'readUInt16LE', 'writeUInt16LE'], ['i16', 2, 'readInt16LE', 'writeInt16LE'], ['u32', 4, 'readUInt32LE', 'writeUInt32LE'], ['i32', 4, 'readInt32LE', 'writeInt32LE'], ['f32', 4, 'readFloatLE', 'writeFloatLE'], ['f64', 8, 'readDoubleLE', 'writeDoubleLE']]) {
    B['read' + k] = fn((I, b, off) => { chk(I, b, off, n); return b.b[r](off); });
    B['write' + k] = fn((I, b, off, v) => { chk(I, b, off, n); if (k[0] === 'u') v = ((v % (2 ** (8 * n))) + 2 ** (8 * n)) % (2 ** (8 * n)); else if (k[0] === 'i') { v = Math.trunc(v); const m = 2 ** (8 * n); v = ((v % m) + m) % m; if (v >= m / 2) v -= m; } b.b[w](v, off); });
  }
  G.set('buffer', tbl(B));
  return { tbl, arr, fn, fnA };
}

function sformat(I, a) {
  const f = a[0]; let ai = 1;
  return f.replace(/%([-+ #0]*)(\d*)(?:\.(\d+))?([diouxXeEfgGqscaA%])/g, (m, flags, width, prec, conv) => {
    if (conv === '%') return '%';
    let v = a[ai++], s;
    switch (conv) {
      case 'd': case 'i': { const n = I.tonumber(v); if (n === undefined) throw I.err("invalid argument #" + ai + " to 'format' (number expected, got " + typeofR(v) + ')'); s = String(Math.trunc(n)); if (flags.includes('+') && n >= 0) s = '+' + s; break; }
      case 'x': s = Math.trunc(v).toString(16); break; case 'X': s = Math.trunc(v).toString(16).toUpperCase(); break;
      case 'o': s = Math.trunc(v).toString(8); break; case 'u': s = String(Math.trunc(v)); break;
      case 'c': s = String.fromCharCode(v); break;
      case 'f': { const n = I.tonumber(v); if (n === undefined) throw I.err("invalid argument #" + ai + " to 'format' (number expected, got " + typeofR(v) + ')'); s = n.toFixed(prec === undefined ? 6 : +prec); if (flags.includes('+') && n >= 0) s = '+' + s; break; }
      case 'e': case 'E': s = Number(v).toExponential(prec === undefined ? 6 : +prec); if (conv === 'E') s = s.toUpperCase(); break;
      case 'g': case 'G': s = fmtNum(Number(Number(v).toPrecision(prec === undefined ? 6 : +prec || 1))); break;
      case 'q': s = JSON.stringify(I.tostring(v)); break;
      case 's': s = I.tostring(v); if (prec !== undefined) s = s.slice(0, +prec); break;
      default: s = String(v);
    }
    if (width && s.length < +width) s = flags.includes('-') ? s.padEnd(+width) : (flags.includes('0') && conv !== 's' ? (s[0] === '-' ? '-' + s.slice(1).padStart(+width - 1, '0') : s.padStart(+width, '0')) : s.padStart(+width));
    return s;
  });
}

module.exports = { makeStd, tbl, arr, fn, fnA };
