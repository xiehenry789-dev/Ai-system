// Writes assets/creatures.json: the new monster designs of tools/creatures.js, each one scaled to
// the size of the monster it replaces (so hitboxes, health bars and camera framing stay right) and
// keeping that monster's animation base. gen_models.py puts them into Models.Rigs and Shapes.
// Run: node tools/gen_creatures.js <three node_modules dir>
const fs = require('fs');
const path = require('path');
const T = require(path.join(process.argv[2], 'three'));
const ROOT = path.join(__dirname, '..');
const design = require('./creatures.js')(T);
const rigs = JSON.parse(fs.readFileSync(path.join(ROOT, 'assets/models.json'), 'utf8')).rigs;

function world(parts) {
  const w = {};
  for (let guard = 0; guard < 8; guard++) for (const p of parts) {
    if (w[p.name]) continue;
    const parent = p.parent ? w[p.parent] : new T.Matrix4();
    if (!parent) continue;
    w[p.name] = parent.clone().multiply(new T.Matrix4().compose(new T.Vector3(...p.pos), new T.Quaternion(...p.q), new T.Vector3(1, 1, 1)));
  }
  return w;
}
function bounds(parts) {
  const w = world(parts), mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
  for (const p of parts) for (const s of p.shapes || []) {
    const c = new T.Vector3(...s.p).applyMatrix4(w[p.name] || new T.Matrix4()), r = Math.max(...s.s) / 2;
    const half = [s.s[0] / 2, s.s[1] / 2, s.s[2] / 2].map(v => Math.min(v, r));
    [c.x, c.y, c.z].forEach((v, a) => { mn[a] = Math.min(mn[a], v - half[a]); mx[a] = Math.max(mx[a], v + half[a]); });
  }
  return { mn, mx, h: mx[1] - Math.max(0, mn[1]), l: Math.max(mx[0] - mn[0], mx[2] - mn[2]) };
}

const out = {};
for (const name in rigs) {
  const old = rigs[name];
  if ((old.group || 'Monsters') !== 'Monsters') continue;
  const d = design(name);
  if (!d) { console.log('no design for', name); continue; }
  const a = bounds(old.parts), b = bounds(d.parts);
  const k = Math.sqrt((a.h / b.h) * (a.l / b.l));
  const sc = v => +(v * k).toFixed(3);
  out[name] = {
    base: old.base, group: 'Monsters',
    parts: d.parts.map(p => ({
      name: p.name, parent: p.parent, side: p.side, pos: p.pos.map(sc), q: p.q.map(v => +v.toFixed(4)),
      shapes: p.shapes.map(s => ({ k: s.k, s: s.s.map(sc), p: s.p.map(sc), q: s.q.map(v => +v.toFixed(4)), c: s.c.map(v => Math.max(0, Math.min(255, Math.round(v)))), g: s.g, d: s.d, h: s.h })),
    })),
  };
  console.log(name.padEnd(14), 'scale', k.toFixed(2), 'parts', d.parts.length, 'shapes', d.parts.reduce((n, p) => n + p.shapes.length, 0));
}
fs.writeFileSync(path.join(ROOT, 'assets/creatures.json'), JSON.stringify(out));
console.log('wrote assets/creatures.json', Object.keys(out).length);
