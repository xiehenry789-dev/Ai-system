'use strict';
// Roblox data types: Vector3, Vector2, CFrame, Color3, UDim, UDim2, BrickColor, NumberSequence ...
const { UserData, LuaTable, LuaError, typeofR } = require('./lua');
const { tbl, fn, fnA } = require('./std');

function bad(I, what) { return I.err(what); }
function num(I, v, what) { if (typeof v !== 'number') throw I.err('invalid argument (' + (what || 'number') + ' expected, got ' + typeofR(v) + ')'); return v; }

class V3 extends UserData {
  constructor(x, y, z) { super(); this.x = x || 0; this.y = y || 0; this.z = z || 0; this.typeName = 'Vector3'; }
  get mag() { return Math.hypot(this.x, this.y, this.z); }
  index(k, I) {
    switch (k) {
      case 'X': case 'x': return this.x; case 'Y': case 'y': return this.y; case 'Z': case 'z': return this.z;
      case 'Magnitude': case 'magnitude': return this.mag;
      case 'Unit': case 'unit': { const m = this.mag; return m === 0 ? new V3(NaN, NaN, NaN) : new V3(this.x / m, this.y / m, this.z / m); }
    }
    const m = V3.methods[k]; if (m) return m;
    throw I.err(k + ' is not a valid member of Vector3');
  }
  newindex(k, v, I) { throw I.err(k + ' cannot be assigned to'); }
  eq(o) { return o instanceof V3 && o.x === this.x && o.y === this.y && o.z === this.z; }
  tostring() { return [this.x, this.y, this.z].map(n => require('./lua').fmtNum(n)).join(', '); }
  op(op, a, b, I) {
    if (op === 'unm') return new V3(-a.x, -a.y, -a.z);
    const A = a instanceof V3 ? a : null, B = b instanceof V3 ? b : null;
    if (op === '+' || op === '-') { if (!A || !B) throw I.err('attempt to perform arithmetic (' + (op === '+' ? 'add' : 'sub') + ') on ' + typeofR(a) + ' and ' + typeofR(b)); return op === '+' ? new V3(A.x + B.x, A.y + B.y, A.z + B.z) : new V3(A.x - B.x, A.y - B.y, A.z - B.z); }
    if (op === '*' || op === '/' || op === '//') {
      const f = op === '*' ? (p, q) => p * q : op === '/' ? (p, q) => p / q : (p, q) => Math.floor(p / q);
      if (A && B) return new V3(f(A.x, B.x), f(A.y, B.y), f(A.z, B.z));
      if (A && typeof b === 'number') return new V3(f(A.x, b), f(A.y, b), f(A.z, b));
      if (B && typeof a === 'number' && op === '*') return new V3(a * B.x, a * B.y, a * B.z);
      if (B && typeof a === 'number' && op === '/') return new V3(a / B.x, a / B.y, a / B.z);
      if (b instanceof CF || a instanceof CF) return undefined;
      throw I.err('attempt to perform arithmetic (' + (op === '*' ? 'mul' : 'div') + ') on ' + typeofR(a) + ' and ' + typeofR(b));
    }
    throw I.err('attempt to perform arithmetic on Vector3');
  }
}
const v3 = (x, y, z) => new V3(x, y, z);
const isV3 = v => v instanceof V3;
function needV3(I, v, n) { if (!(v instanceof V3)) throw I.err('invalid argument #' + (n || 1) + ' (Vector3 expected, got ' + typeofR(v) + ')'); return v; }
V3.methods = {
  Dot: fn((I, a, b) => { needV3(I, b, 1); return a.x * b.x + a.y * b.y + a.z * b.z; }),
  Cross: fn((I, a, b) => { needV3(I, b, 1); return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }),
  Lerp: fn((I, a, b, t) => { needV3(I, b, 1); num(I, t); return v3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t); }),
  Max: fn((I, a, b) => v3(Math.max(a.x, b.x), Math.max(a.y, b.y), Math.max(a.z, b.z))), Min: fn((I, a, b) => v3(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.min(a.z, b.z))),
  Abs: fn((I, a) => v3(Math.abs(a.x), Math.abs(a.y), Math.abs(a.z))), Floor: fn((I, a) => v3(Math.floor(a.x), Math.floor(a.y), Math.floor(a.z))), Ceil: fn((I, a) => v3(Math.ceil(a.x), Math.ceil(a.y), Math.ceil(a.z))),
  Sign: fn((I, a) => v3(Math.sign(a.x), Math.sign(a.y), Math.sign(a.z))),
  FuzzyEq: fn((I, a, b, e) => { e = e || 1e-5; return Math.abs(a.x - b.x) <= e && Math.abs(a.y - b.y) <= e && Math.abs(a.z - b.z) <= e; }),
  Angle: fn((I, a, b) => { const d = (a.x * b.x + a.y * b.y + a.z * b.z) / (a.mag * b.mag || 1); return Math.acos(Math.max(-1, Math.min(1, d))); }),
};
V3.methods.lerp = V3.methods.Lerp; V3.methods.Dot = V3.methods.Dot;

class V2 extends UserData {
  constructor(x, y) { super(); this.x = x || 0; this.y = y || 0; this.typeName = 'Vector2'; }
  index(k, I) {
    switch (k) { case 'X': case 'x': return this.x; case 'Y': case 'y': return this.y; case 'Magnitude': return Math.hypot(this.x, this.y); case 'Unit': { const m = Math.hypot(this.x, this.y); return new V2(this.x / m, this.y / m); } }
    if (k === 'Lerp') return fn((I, a, b, t) => new V2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t));
    if (k === 'Dot') return fn((I, a, b) => a.x * b.x + a.y * b.y);
    if (k === 'Cross') return fn((I, a, b) => a.x * b.y - a.y * b.x);
    if (k === 'Max') return fn((I, a, b) => new V2(Math.max(a.x, b.x), Math.max(a.y, b.y)));
    if (k === 'Min') return fn((I, a, b) => new V2(Math.min(a.x, b.x), Math.min(a.y, b.y)));
    if (k === 'Abs') return fn((I, a) => new V2(Math.abs(a.x), Math.abs(a.y)));
    throw I.err(k + ' is not a valid member of Vector2');
  }
  newindex(k, v, I) { throw I.err(k + ' cannot be assigned to'); }
  eq(o) { return o instanceof V2 && o.x === this.x && o.y === this.y; }
  tostring() { return this.x + ', ' + this.y; }
  op(op, a, b, I) {
    if (op === 'unm') return new V2(-a.x, -a.y);
    const A = a instanceof V2 ? a : null, B = b instanceof V2 ? b : null;
    if (op === '+' && A && B) return new V2(A.x + B.x, A.y + B.y);
    if (op === '-' && A && B) return new V2(A.x - B.x, A.y - B.y);
    if (op === '*') { if (A && B) return new V2(A.x * B.x, A.y * B.y); if (A && typeof b === 'number') return new V2(A.x * b, A.y * b); if (B && typeof a === 'number') return new V2(a * B.x, a * B.y); }
    if (op === '/') { if (A && B) return new V2(A.x / B.x, A.y / B.y); if (A && typeof b === 'number') return new V2(A.x / b, A.y / b); }
    throw I.err('attempt to perform arithmetic (' + op + ') on ' + typeofR(a) + ' and ' + typeofR(b));
  }
}

// CFrame: position p and rotation matrix m (row-major 3x3)
class CF extends UserData {
  constructor(p, m) { super(); this.p = p || [0, 0, 0]; this.m = m || [1, 0, 0, 0, 1, 0, 0, 0, 1]; this.typeName = 'CFrame'; }
  mulV(v) { const m = this.m; return [m[0] * v[0] + m[1] * v[1] + m[2] * v[2] + this.p[0], m[3] * v[0] + m[4] * v[1] + m[5] * v[2] + this.p[1], m[6] * v[0] + m[7] * v[1] + m[8] * v[2] + this.p[2]]; }
  rotV(v) { const m = this.m; return [m[0] * v[0] + m[1] * v[1] + m[2] * v[2], m[3] * v[0] + m[4] * v[1] + m[5] * v[2], m[6] * v[0] + m[7] * v[1] + m[8] * v[2]]; }
  mul(o) { const a = this.m, b = o.m; const m = [0, 0, 0, 0, 0, 0, 0, 0, 0]; for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) m[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j]; return new CF(this.mulV(o.p), m); }
  inv() { const m = this.m; const t = [m[0], m[3], m[6], m[1], m[4], m[7], m[2], m[5], m[8]]; const p = this.p; return new CF([-(t[0] * p[0] + t[1] * p[1] + t[2] * p[2]), -(t[3] * p[0] + t[4] * p[1] + t[5] * p[2]), -(t[6] * p[0] + t[7] * p[1] + t[8] * p[2])], t); }
  index(k, I) {
    const m = this.m;
    switch (k) {
      case 'Position': case 'p': return v3(...this.p); case 'X': return this.p[0]; case 'Y': return this.p[1]; case 'Z': return this.p[2];
      case 'LookVector': case 'lookVector': return v3(-m[2], -m[5], -m[8]);
      case 'RightVector': case 'rightVector': return v3(m[0], m[3], m[6]);
      case 'UpVector': case 'upVector': return v3(m[1], m[4], m[7]);
      case 'XVector': return v3(m[0], m[3], m[6]); case 'YVector': return v3(m[1], m[4], m[7]); case 'ZVector': return v3(m[2], m[5], m[8]);
      case 'Rotation': return new CF([0, 0, 0], m.slice());
    }
    const f = CF.methods[k]; if (f) return f;
    throw I.err(k + ' is not a valid member of CFrame');
  }
  newindex(k, v, I) { throw I.err(k + ' cannot be assigned to'); }
  eq(o) { return o instanceof CF && o.p.every((v, i) => v === this.p[i]) && o.m.every((v, i) => v === this.m[i]); }
  tostring() { return [...this.p, ...this.m].join(', '); }
  op(op, a, b, I) {
    if (op === '*' && a instanceof CF && b instanceof CF) return a.mul(b);
    if (op === '*' && a instanceof CF && b instanceof V3) return v3(...a.mulV([b.x, b.y, b.z]));
    if (op === '+' && a instanceof CF && b instanceof V3) return new CF([a.p[0] + b.x, a.p[1] + b.y, a.p[2] + b.z], a.m.slice());
    if (op === '-' && a instanceof CF && b instanceof V3) return new CF([a.p[0] - b.x, a.p[1] - b.y, a.p[2] - b.z], a.m.slice());
    throw I.err('attempt to perform arithmetic (' + op + ') on ' + typeofR(a) + ' and ' + typeofR(b));
  }
}
function rotX(a) { const c = Math.cos(a), s = Math.sin(a); return [1, 0, 0, 0, c, -s, 0, s, c]; }
function rotY(a) { const c = Math.cos(a), s = Math.sin(a); return [c, 0, s, 0, 1, 0, -s, 0, c]; }
function rotZ(a) { const c = Math.cos(a), s = Math.sin(a); return [c, -s, 0, s, c, 0, 0, 0, 1]; }
const R = m => new CF([0, 0, 0], m);
function lookAt(I, at, target, up) {
  let fx = target.x - at.x, fy = target.y - at.y, fz = target.z - at.z; const l = Math.hypot(fx, fy, fz);
  if (l < 1e-9) return new CF([at.x, at.y, at.z]);
  fx /= l; fy /= l; fz /= l;
  let u = up ? [up.x, up.y, up.z] : [0, 1, 0];
  let rx = fy * u[2] - fz * u[1], ry = fz * u[0] - fx * u[2], rz = fx * u[1] - fy * u[0]; let rl = Math.hypot(rx, ry, rz);
  if (rl < 1e-6) { u = [0, 0, 1]; rx = fy * u[2] - fz * u[1]; ry = fz * u[0] - fx * u[2]; rz = fx * u[1] - fy * u[0]; rl = Math.hypot(rx, ry, rz); }
  rx /= rl; ry /= rl; rz /= rl;
  const ux = ry * fz - rz * fy, uy = rz * fx - rx * fz, uz = rx * fy - ry * fx;
  // columns: right, up, back(-look)
  return new CF([at.x, at.y, at.z], [rx, ux, -fx, ry, uy, -fy, rz, uz, -fz]);
}
function toQuat(m) { const tr = m[0] + m[4] + m[8]; let x, y, z, w; if (tr > 0) { const s = Math.sqrt(tr + 1) * 2; w = s / 4; x = (m[7] - m[5]) / s; y = (m[2] - m[6]) / s; z = (m[3] - m[1]) / s; } else if (m[0] > m[4] && m[0] > m[8]) { const s = Math.sqrt(1 + m[0] - m[4] - m[8]) * 2; w = (m[7] - m[5]) / s; x = s / 4; y = (m[1] + m[3]) / s; z = (m[2] + m[6]) / s; } else if (m[4] > m[8]) { const s = Math.sqrt(1 + m[4] - m[0] - m[8]) * 2; w = (m[2] - m[6]) / s; x = (m[1] + m[3]) / s; y = s / 4; z = (m[5] + m[7]) / s; } else { const s = Math.sqrt(1 + m[8] - m[0] - m[4]) * 2; w = (m[3] - m[1]) / s; x = (m[2] + m[6]) / s; y = (m[5] + m[7]) / s; z = s / 4; } return [x, y, z, w]; }
function fromQuat(x, y, z, w) { const l = Math.hypot(x, y, z, w) || 1; x /= l; y /= l; z /= l; w /= l; return [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]; }
function eulerXYZ(m) { const y = Math.asin(Math.max(-1, Math.min(1, m[2]))); let x, z; if (Math.abs(m[2]) < 0.9999) { x = Math.atan2(-m[5], m[8]); z = Math.atan2(-m[1], m[0]); } else { x = Math.atan2(m[7], m[4]); z = 0; } return [x, y, z]; }
function eulerYXZ(m) { const x = Math.asin(-Math.max(-1, Math.min(1, m[5]))); let y, z; if (Math.abs(m[5]) < 0.9999) { y = Math.atan2(m[2], m[8]); z = Math.atan2(m[3], m[4]); } else { y = Math.atan2(-m[6], m[0]); z = 0; } return [x, y, z]; }
const asCF = (I, v, n) => { if (!(v instanceof CF)) throw I.err('invalid argument #' + (n || 1) + ' (CFrame expected, got ' + typeofR(v) + ')'); return v; };
CF.methods = {
  Inverse: fn((I, a) => a.inv()), inverse: fn((I, a) => a.inv()),
  Lerp: fn((I, a, b, t) => { asCF(I, b); const q1 = toQuat(a.m), q2 = toQuat(b.m); let d = q1[0] * q2[0] + q1[1] * q2[1] + q1[2] * q2[2] + q1[3] * q2[3]; const s = d < 0 ? -1 : 1; const q = q1.map((v, i) => v + (q2[i] * s - v) * t); return new CF(a.p.map((v, i) => v + (b.p[i] - v) * t), fromQuat(...q)); }),
  ToWorldSpace: fn((I, a, b) => a.mul(asCF(I, b))), ToObjectSpace: fn((I, a, b) => a.inv().mul(asCF(I, b))),
  PointToWorldSpace: fn((I, a, v) => v3(...a.mulV([v.x, v.y, v.z]))), PointToObjectSpace: fn((I, a, v) => v3(...a.inv().mulV([v.x, v.y, v.z]))),
  VectorToWorldSpace: fn((I, a, v) => v3(...a.rotV([v.x, v.y, v.z]))), VectorToObjectSpace: fn((I, a, v) => v3(...a.inv().rotV([v.x, v.y, v.z]))),
  ToEulerAnglesXYZ: fn((I, a) => eulerXYZ(a.m)), toEulerAnglesXYZ: fn((I, a) => eulerXYZ(a.m)), ToEulerAnglesYXZ: fn((I, a) => eulerYXZ(a.m)), ToOrientation: fn((I, a) => eulerYXZ(a.m)), ToEulerAngles: fn((I, a) => eulerXYZ(a.m)),
  GetComponents: fn((I, a) => [...a.p, ...a.m]), components: fn((I, a) => [...a.p, ...a.m]),
  ToAxisAngle: fn((I, a) => { const q = toQuat(a.m); const ang = 2 * Math.acos(Math.max(-1, Math.min(1, q[3]))); const s = Math.sqrt(1 - q[3] * q[3]) || 1; return [v3(q[0] / s, q[1] / s, q[2] / s), ang]; }),
  Orthonormalize: fn((I, a) => new CF(a.p.slice(), fromQuat(...toQuat(a.m)))),
  FuzzyEq: fn((I, a, b, e) => { e = e || 1e-5; return a.p.every((v, i) => Math.abs(v - b.p[i]) <= e) && a.m.every((v, i) => Math.abs(v - b.m[i]) <= e); }),
};

class Color3 extends UserData {
  constructor(r, g, b) { super(); this.r = r; this.g = g; this.b = b; this.typeName = 'Color3'; }
  index(k, I) {
    if (k === 'R' || k === 'r') return this.r; if (k === 'G' || k === 'g') return this.g; if (k === 'B' || k === 'b') return this.b;
    if (k === 'Lerp') return fn((I, a, b, t) => { if (!(b instanceof Color3)) throw I.err('invalid argument #1 to Lerp (Color3 expected, got ' + typeofR(b) + ')'); return new Color3(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t); });
    if (k === 'ToHSV') return fn((I, c) => toHSV(c)); if (k === 'ToHex') return fn((I, c) => [c.r, c.g, c.b].map(v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, '0')).join(''));
    throw I.err(k + ' is not a valid member of Color3');
  }
  newindex(k, v, I) { throw I.err(k + ' cannot be assigned to'); }
  eq(o) { return o instanceof Color3 && o.r === this.r && o.g === this.g && o.b === this.b; }
  tostring() { return this.r + ', ' + this.g + ', ' + this.b; }
}
function toHSV(c) { const mx = Math.max(c.r, c.g, c.b), mn = Math.min(c.r, c.g, c.b), d = mx - mn; let h = 0; if (d) { if (mx === c.r) h = ((c.g - c.b) / d) % 6; else if (mx === c.g) h = (c.b - c.r) / d + 2; else h = (c.r - c.g) / d + 4; h /= 6; if (h < 0) h += 1; } return [h, mx ? d / mx : 0, mx]; }
function fromHSV(h, s, v) { const i = Math.floor(h * 6), f = h * 6 - i, p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s); const r = [[v, t, p], [q, v, p], [p, v, t], [p, q, v], [t, p, v], [v, p, q]][((i % 6) + 6) % 6]; return new Color3(...r); }

class Struct extends UserData {
  constructor(typeName, fields, extra) { super(); this.typeName = typeName; this.f = fields; this.extra = extra || {}; }
  index(k, I) { if (k in this.f) return this.f[k]; if (this.extra[k]) return this.extra[k]; throw I.err(k + ' is not a valid member of ' + this.typeName); }
  newindex(k, v, I) { if (this.typeName === 'RaycastParams' || this.typeName === 'OverlapParams') { if (!(k in this.f)) throw I.err(k + ' is not a valid member of ' + this.typeName); this.f[k] = v; return; } throw I.err(k + ' cannot be assigned to'); }
  eq(o) { return o instanceof Struct && o.typeName === this.typeName && JSON.stringify(Object.keys(this.f).map(k => typeof this.f[k] === 'number' ? this.f[k] : String(this.f[k]))) === JSON.stringify(Object.keys(o.f).map(k => typeof o.f[k] === 'number' ? o.f[k] : String(o.f[k]))); }
  tostring() { return this.typeName; }
  op(op, a, b, I) {
    if (this.typeName === 'UDim2' && a instanceof Struct && b instanceof Struct && (op === '+' || op === '-')) { const s = op === '+' ? 1 : -1; return udim2(a.f.X.f.Scale + s * b.f.X.f.Scale, a.f.X.f.Offset + s * b.f.X.f.Offset, a.f.Y.f.Scale + s * b.f.Y.f.Scale, a.f.Y.f.Offset + s * b.f.Y.f.Offset); }
    if (this.typeName === 'UDim' && a instanceof Struct && b instanceof Struct && (op === '+' || op === '-')) { const s = op === '+' ? 1 : -1; return udim(a.f.Scale + s * b.f.Scale, a.f.Offset + s * b.f.Offset); }
    throw I.err('attempt to perform arithmetic (' + op + ') on ' + typeofR(a) + ' and ' + typeofR(b));
  }
}
const udim = (s, o) => new Struct('UDim', { Scale: s || 0, Offset: o || 0 });
function udim2(xs, xo, ys, yo) {
  const u = new Struct('UDim2', { X: udim(xs, xo), Y: udim(ys, yo), Width: udim(xs, xo), Height: udim(ys, yo) });
  u.extra.Lerp = fn((I, a, b, t) => udim2(a.f.X.f.Scale + (b.f.X.f.Scale - a.f.X.f.Scale) * t, a.f.X.f.Offset + (b.f.X.f.Offset - a.f.X.f.Offset) * t, a.f.Y.f.Scale + (b.f.Y.f.Scale - a.f.Y.f.Scale) * t, a.f.Y.f.Offset + (b.f.Y.f.Offset - a.f.Y.f.Offset) * t));
  return u;
}

function install(I, G) {
  const numArgs = (I, a, n, name) => { for (let i = 0; i < n; i++) if (a[i] !== undefined && typeof a[i] !== 'number') throw I.err('invalid argument #' + (i + 1) + ' to \'' + name + '\' (number expected, got ' + typeofR(a[i]) + ')'); };
  G.set('Vector3', tbl({
    new: fnA((I, a) => { numArgs(I, a, 3, 'new'); return [v3(a[0] || 0, a[1] || 0, a[2] || 0)]; }),
    zero: v3(0, 0, 0), one: v3(1, 1, 1), xAxis: v3(1, 0, 0), yAxis: v3(0, 1, 0), zAxis: v3(0, 0, 1),
    FromNormalId: fn((I, n) => ({ Right: v3(1, 0, 0), Left: v3(-1, 0, 0), Top: v3(0, 1, 0), Bottom: v3(0, -1, 0), Back: v3(0, 0, 1), Front: v3(0, 0, -1) })[n.name] || v3(0, 1, 0)),
    FromAxis: fn((I, n) => ({ X: v3(1, 0, 0), Y: v3(0, 1, 0), Z: v3(0, 0, 1) })[n.name]),
  }));
  G.set('Vector2', tbl({ new: fnA((I, a) => { numArgs(I, a, 2, 'new'); return [new V2(a[0] || 0, a[1] || 0)]; }), zero: new V2(0, 0), one: new V2(1, 1), xAxis: new V2(1, 0), yAxis: new V2(0, 1) }));
  G.set('Vector3int16', tbl({ new: fn((I, x, y, z) => v3(x | 0, y | 0, z | 0)) }));
  G.set('Vector2int16', tbl({ new: fn((I, x, y) => new V2(x | 0, y | 0)) }));
  G.set('CFrame', tbl({
    new: fnA((I, a) => {
      if (a.length === 0) return [new CF()];
      if (a[0] instanceof V3) { if (a[1] instanceof V3) return [lookAt(I, a[0], a[1])]; if (a[1] !== undefined) throw I.err('invalid argument #2 to \'new\' (Vector3 expected, got ' + typeofR(a[1]) + ')'); return [new CF([a[0].x, a[0].y, a[0].z])]; }
      numArgs(I, a, a.length, 'new');
      if (a.length === 3) return [new CF([a[0], a[1], a[2]])];
      if (a.length === 7) return [new CF([a[0], a[1], a[2]], fromQuat(a[3], a[4], a[5], a[6]))];
      if (a.length === 12) return [new CF([a[0], a[1], a[2]], a.slice(3))];
      throw I.err('invalid number of arguments to CFrame.new: ' + a.length);
    }),
    lookAt: fn((I, a, b, u) => { if (!(a instanceof V3) || !(b instanceof V3)) throw I.err('invalid argument to CFrame.lookAt (Vector3 expected)'); return lookAt(I, a, b, u); }),
    Angles: fnA((I, a) => { numArgs(I, a, 3, 'Angles'); return [R(rotX(a[0] || 0)).mul(R(rotY(a[1] || 0))).mul(R(rotZ(a[2] || 0)))]; }),
    fromEulerAnglesXYZ: fnA((I, a) => { numArgs(I, a, 3, 'fromEulerAnglesXYZ'); return [R(rotX(a[0] || 0)).mul(R(rotY(a[1] || 0))).mul(R(rotZ(a[2] || 0)))]; }),
    fromEulerAnglesYXZ: fnA((I, a) => { numArgs(I, a, 3, 'fromEulerAnglesYXZ'); return [R(rotY(a[1] || 0)).mul(R(rotX(a[0] || 0))).mul(R(rotZ(a[2] || 0)))]; }),
    fromOrientation: fnA((I, a) => [R(rotY(a[1] || 0)).mul(R(rotX(a[0] || 0))).mul(R(rotZ(a[2] || 0)))]),
    fromAxisAngle: fn((I, ax, ang) => { const l = ax.mag || 1, s = Math.sin(ang / 2); return R(fromQuat(ax.x / l * s, ax.y / l * s, ax.z / l * s, Math.cos(ang / 2))); }),
    fromMatrix: fn((I, p, x, y, z) => { if (!z) { z = v3(x.y * y.z - x.z * y.y, x.z * y.x - x.x * y.z, x.x * y.y - x.y * y.x); } return new CF([p.x, p.y, p.z], [x.x, y.x, z.x, x.y, y.y, z.y, x.z, y.z, z.z]); }),
    identity: new CF(),
  }));
  G.set('Color3', tbl({
    new: fnA((I, a) => { numArgs(I, a, 3, 'new'); return [new Color3(a[0] || 0, a[1] || 0, a[2] || 0)]; }),
    fromRGB: fnA((I, a) => { numArgs(I, a, 3, 'fromRGB'); return [new Color3((a[0] || 0) / 255, (a[1] || 0) / 255, (a[2] || 0) / 255)]; }),
    fromHSV: fn((I, h, s, v) => fromHSV(h, s, v)), toHSV: fn((I, c) => toHSV(c)),
    fromHex: fn((I, h) => { h = h.replace('#', ''); return new Color3(parseInt(h.slice(0, 2), 16) / 255, parseInt(h.slice(2, 4), 16) / 255, parseInt(h.slice(4, 6), 16) / 255); }),
  }));
  G.set('UDim', tbl({ new: fn((I, s, o) => udim(s, o)) }));
  G.set('UDim2', tbl({
    new: fnA((I, a) => { if (a[0] instanceof Struct) return [udim2(a[0].f.Scale, a[0].f.Offset, a[1].f.Scale, a[1].f.Offset)]; numArgs(I, a, 4, 'new'); return [udim2(a[0], a[1], a[2], a[3])]; }),
    fromScale: fn((I, x, y) => { numArgs(I, [x, y], 2, 'fromScale'); return udim2(x, 0, y, 0); }), fromOffset: fn((I, x, y) => { numArgs(I, [x, y], 2, 'fromOffset'); return udim2(0, x, 0, y); }),
  }));
  G.set('Rect', tbl({ new: fnA((I, a) => [new Struct('Rect', { Min: a[0] instanceof V2 ? a[0] : new V2(a[0], a[1]), Max: a[0] instanceof V2 ? a[1] : new V2(a[2], a[3]), Width: 0, Height: 0 })]) }));
  G.set('NumberRange', tbl({ new: fn((I, a, b) => new Struct('NumberRange', { Min: a, Max: b === undefined ? a : b })) }));
  const seq = (name, isNum) => tbl({ new: fnA((I, a) => {
    if (a[0] instanceof LuaTable) { const kp = []; for (let i = 1; i <= a[0].length(); i++) kp.push(a[0].get(i)); if (kp.length < 2) throw I.err(name + '.new: requires at least 2 keypoints'); if (kp[0].f.Time !== 0 || kp[kp.length - 1].f.Time !== 1) throw I.err(name + ': first and last keypoint times must be 0 and 1'); for (let i = 1; i < kp.length; i++) if (kp[i].f.Time < kp[i - 1].f.Time) throw I.err(name + ': keypoints must be ordered by time'); return [new Struct(name, { Keypoints: a[0] })]; }
    if (isNum && typeof a[0] !== 'number') throw I.err('invalid argument #1 to ' + name + '.new');
    if (!isNum && !(a[0] instanceof Color3)) throw I.err('invalid argument #1 to ' + name + '.new (Color3 expected, got ' + typeofR(a[0]) + ')');
    return [new Struct(name, { Keypoints: new LuaTable() })];
  }) });
  G.set('NumberSequence', seq('NumberSequence', true)); G.set('ColorSequence', seq('ColorSequence', false));
  G.set('NumberSequenceKeypoint', tbl({ new: fn((I, t, v, e) => { if (typeof t !== 'number' || typeof v !== 'number') throw I.err('NumberSequenceKeypoint.new expects numbers'); return new Struct('NumberSequenceKeypoint', { Time: t, Value: v, Envelope: e || 0 }); }) }));
  G.set('ColorSequenceKeypoint', tbl({ new: fn((I, t, c) => { if (typeof t !== 'number' || !(c instanceof Color3)) throw I.err('ColorSequenceKeypoint.new(time, Color3) expected'); return new Struct('ColorSequenceKeypoint', { Time: t, Value: c }); }) }));
  G.set('TweenInfo', tbl({ new: fnA((I, a) => [new Struct('TweenInfo', { Time: a[0] === undefined ? 1 : a[0], EasingStyle: a[1], EasingDirection: a[2], RepeatCount: a[3] || 0, Reverses: !!a[4], DelayTime: a[5] || 0 })]) }));
  G.set('Ray', tbl({ new: fn((I, o, d) => new Struct('Ray', { Origin: o, Direction: d, Unit: null })) }));
  G.set('RaycastParams', tbl({ new: fn(() => new Struct('RaycastParams', { FilterType: I.enumItem('RaycastFilterType', 'Exclude'), FilterDescendantsInstances: new LuaTable(), IgnoreWater: false, CollisionGroup: 'Default', RespectCanCollide: false, BruteForceAllSlow: false }, { AddToFilter: fn(() => { }) })) }));
  G.set('OverlapParams', tbl({ new: fn(() => new Struct('OverlapParams', { FilterType: I.enumItem('RaycastFilterType', 'Exclude'), FilterDescendantsInstances: new LuaTable(), CollisionGroup: 'Default', MaxParts: 0, RespectCanCollide: false, BruteForceAllSlow: false }, { AddToFilter: fn(() => { }) })) }));
  G.set('Region3', tbl({ new: fn((I, a, b) => { const r = new Struct('Region3', { CFrame: new CF([(a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2]), Size: v3(b.x - a.x, b.y - a.y, b.z - a.z) }); r.min = a; r.max = b; r.extra.ExpandToGrid = fn((I, r2, res) => r2); return r; }) }));
  G.set('Region3int16', tbl({ new: fn((I, a, b) => new Struct('Region3int16', { Min: a, Max: b })) }));
  G.set('PhysicalProperties', tbl({ new: fnA((I, a) => [new Struct('PhysicalProperties', { Density: a[0], Friction: a[1], Elasticity: a[2] })]) }));
  G.set('Font', tbl({ new: fnA((I, a) => [new Struct('Font', { Family: a[0], Weight: a[1], Style: a[2], Bold: false })]), fromEnum: fn((I, e) => new Struct('Font', { Family: 'x', Weight: null, Style: null, Bold: false })), fromName: fnA((I, a) => [new Struct('Font', { Family: a[0], Weight: a[1], Style: a[2], Bold: false })]) }));
  G.set('Content', tbl({ fromObject: fn((I, o) => { if (!o || !o.isEditable) throw I.err('Content.fromObject expects an EditableImage or EditableMesh, got ' + typeofR(o)); return new Struct('Content', { SourceType: null, Object: o, Uri: null }); }), fromUri: fn((I, u) => new Struct('Content', { Uri: u, Object: null })), none: new Struct('Content', {}) }));
  G.set('BrickColor', tbl({ new: fn((I, n) => new Struct('BrickColor', { Name: String(n), Color: new Color3(0.5, 0.5, 0.5), Number: 1 })), random: fn(() => new Struct('BrickColor', { Name: 'x', Color: new Color3(0.5, 0.5, 0.5), Number: 1 })), White: fn(() => new Struct('BrickColor', { Name: 'White', Color: new Color3(1, 1, 1), Number: 1 })), Black: fn(() => new Struct('BrickColor', { Name: 'Black', Color: new Color3(0, 0, 0), Number: 26 })) }));
  G.set('DateTime', tbl({ now: fn(() => new Struct('DateTime', { UnixTimestamp: 1.7e9, UnixTimestampMillis: 1.7e12 })) }));
  G.set('Random', tbl({ new: fn((I, seed) => { let s = (seed || 1) >>> 0 || 1; const r = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; }; return new Struct('Random', {}, { NextNumber: fn((I, self, a, b) => a === undefined ? r() : a + r() * (b - a)), NextInteger: fn((I, self, a, b) => a + Math.floor(r() * (b - a + 1))), NextUnitVector: fn(() => v3(0, 1, 0)), Shuffle: fn(() => { }) }); }) }));
}

module.exports = { V3, V2, CF, Color3, Struct, v3, isV3, udim, udim2, install, lookAt, fromQuat, rotY };
