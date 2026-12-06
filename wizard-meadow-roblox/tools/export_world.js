// Runs inside the browser game (spliced into a copy of index.html, like export_models.js) and
// dumps its whole world for the Roblox version: where everything is (places, biomes, villages,
// houses, camps, guardians, waystones, lanterns, chests, reagents, lore), the destructible
// blocks the buildings are made of, and every other static mesh baked into world-space cells.
// Units stay in the browser game's metres here; tools/gen_world.py turns them into studs.
window.__exportWorld = function () {
  try { lifeBuild(); } catch (e) {}
  try { houseBuild(); } catch (e) {}
  try { guardInit(); } catch (e) {}
  try { loreBuild(); } catch (e) {}
  scene.updateMatrixWorld(true);
  const r3 = v => Math.round(v * 1000) / 1000;
  const prim = o => { const r = {}; for (const k in o) { const v = o[k]; if (typeof v === 'number') r[k] = r3(v); else if (typeof v === 'string' || typeof v === 'boolean') r[k] = v; else if (Array.isArray(v) && v.every(x => typeof x !== 'object')) r[k] = v.map(x => typeof x === 'number' ? r3(x) : x); } return r; };
  const D = {};
  D.places = {};
  for (const [k, v] of Object.entries({ TOWER, COT, RUIN, WELL, MILL, LAKE, STONES, FARM, DARK, HUB, START, CROWN, VOLC, LIGHT })) D.places[k] = { ...prim(v), y: r3(groundH(v.x, v.z)) };
  D.places.RIFT = { x: RIFT.x, z: RIFT.z, r: RIFT.r, y: r3(groundH(RIFT.x, RIFT.z)) };
  D.consts = { PLAY_R, FLAT0, FLAT1, RING0, RING1, OUT0, OUT1, OUT2, OUT3, WATER_Y: r3(WATER_Y), SWAMP_Y, SEA_Y, LAKE_WR: r3(LAKE_WR) };
  D.biomes = BIOMES.map(b => ({ key: b.key, name: b.name, a: r3(b.a), cx: b.cx, cz: b.cz, el: b.el, sub: b.sub, fog: b.fog }));
  D.villages = VILLAGES.filter(v => !v.sky).map(v => ({ ...prim(v), y: r3(groundH(v.x, v.z)) }));
  D.camps = CAMPS.filter(c => !c.sky).map(c => ({ name: c.name, kind: c.kind, x: c.x, z: c.z, r: c.r, crew: c.crew, landmark: !!c.landmark, lv: campLv(c), rune: CAMP_RUNE[c.name], y: r3(groundH(c.x, c.z)) }));
  D.roamers = ROAMERS.map(c => ({ x: r3(c.x), z: r3(c.z), r: c.r, crew: c.crew, y: r3(groundH(c.x, c.z)) }));
  D.lava = LAVA_POOLS.map(p => ({ x: r3(p.x), z: r3(p.z), r: r3(p.r), crater: !!p.crater, y: r3(groundH(p.x, p.z)) }));
  D.pads = PADS.map(p => p.map(r3));
  D.ways = WAYSTONES.map(w => ({ name: w.name, x: r3(w.x), z: r3(w.z), found: !!w.found, y: r3(groundH(w.x, w.z)) }));
  D.guards = GUARDS.filter(g => !g.sky).map(g => { const d = GUARD_DEF.find(x => x[0] === g.id); return { id: g.id, land: g.land, base: d[2], name: g.name, title: g.title, scale: d[5], lv: g.lv, weak: g.weak, orb: g.orb, moves: g.moves, minions: g.minions, x: r3(g.x), z: r3(g.z), r: g.r, y: r3(groundH(g.x, g.z)) }; });
  D.solids = SOLIDS.map(s => [r3(s.x), r3(s.z), r3(s.r), r3(s.h || 0), r3(groundH(s.x, s.z))]);
  const _p = new T.Vector3();
  D.houses = HOUSE.list.map(h => { const H = h.H; let door = null; if (h.piv) { h.piv.getWorldPosition(_p); door = [r3(_p.x), r3(_p.y), r3(_p.z)]; } return { cx: r3(H.cx), cz: r3(H.cz), yaw: r3(H.yaw), W: r3(H.W), D: r3(H.D), y0: r3(H.y0), Tk: H.Tk, ix: r3(h.ix), iz: r3(h.iz), bed: h.bed.map(r3), hearth: h.hearth.map(r3), drawers: h.drawers.map(r3), door }; });
  const lp = l => (l.p.isVector3 ? [l.p.x, l.p.y, l.p.z] : Array.from(l.p));
  D.lamps = LIFE.lamps.map(l => lp(l).map(r3));
  D.signs = LIFE.signs.map(s => [r3(s.x), r3(s.z), r3(groundH(s.x, s.z))]);
  D.chests = CHESTS.map(c => ({ id: c.id, x: r3(c.x), z: r3(c.z), y: r3(c.y), yaw: r3(c.yaw), el: c.el }));
  D.nodes = NODES.map(n => ({ id: n.id, x: r3(n.x), z: r3(n.z), y: r3(n.y) }));
  D.lore = LR.items.filter(i => !i.sky).map(i => ({ id: i.L.id, kind: i.L.kind, x: r3(i.x), z: r3(i.z), y: r3(i.y) }));
  D.paths = PATHS.map(p => p.map(r3));
  D.etypes = {}; for (const k in ETYPES) D.etypes[k] = prim(ETYPES[k]);
  D.elv = ELV;

  // ── what Roblox builds itself, so it is left out of the bake ──
  const regions = [[TOWER.x, TOWER.z, 9], [MILL.x, MILL.z, 7], [WELL.x, WELL.z, 2.6], [RUIN.x, RUIN.z, 9.5], [COT.x, COT.z, 5.5], [STONES.x, STONES.z, 11.5]];
  for (const l of LIFE.lamps) { const q = l.p.isVector3 ? [l.p.x, l.p.y, l.p.z] : l.p; regions.push([q[0], q[2], 0.9]); }
  const inRegion = (x, z) => regions.some(r => (x - r[0]) ** 2 + (z - r[1]) ** 2 < r[2] * r[2]);
  const housePieces = new Uint8Array(pn);
  for (const H of HOUSES) for (let i = H.p0; i < H.p1; i++) housePieces[i] = 1;
  const inHouse = (x, z) => HOUSES.some(H => { const dx = x - H.cx, dz = z - H.cz, c = Math.cos(H.yaw), s = Math.sin(H.yaw), lx = dx * c - dz * s, lz = dx * s + dz * c; return Math.abs(lx) < H.W / 2 + 0.6 && Math.abs(lz) < H.D / 2 + 0.6; });

  // ── the blocks: position, half size, rotation, colour ──
  const pieces = [];
  for (let i = 0; i < pn; i++) {
    if (pstate[i] !== S_INTACT && pstate[i] !== S_RUBBLE) continue;
    if (housePieces[i]) continue;
    const x = pp[i * 3], y = pp[i * 3 + 1], z = pp[i * 3 + 2];
    if (inRegion(x, z)) continue;
    const c = [pcol[i * 3], pcol[i * 3 + 1], pcol[i * 3 + 2]].map(v => Math.round(Math.min(1, Math.max(0, v)) * 255));
    pieces.push([r3(x), r3(y), r3(z), r3(ph[i * 3]), r3(ph[i * 3 + 1]), r3(ph[i * 3 + 2]), r3(pq[i * 4]), r3(pq[i * 4 + 1]), r3(pq[i * 4 + 2]), r3(pq[i * 4 + 3]), ...c, pstate[i] === S_RUBBLE ? 1 : 0]);
  }
  D.pieceCount = pieces.length;

  // ── every other static mesh, baked into cells ──
  const skip = new Set();
  const mark = o => { if (o && o.traverse) o.traverse(c => skip.add(c)); };
  mark(window.__grassMesh); if (typeof water !== 'undefined') mark(water.mesh || water); if (typeof sky !== 'undefined') mark(sky);
  if (typeof clouds !== 'undefined') clouds.forEach(mark);
  TERR.tiles.forEach(t => { mark(t.full); mark(t.low); });
  if (SEA.nt) mark(SEA.nt); for (const k in SEA) if (SEA[k] && SEA[k].isObject3D) mark(SEA[k]);
  for (const e of enemies) mark(e.m.g);
  for (const v of VILLAGERS) mark(v.m.g);
  if (FAIRY.g) mark(FAIRY.g);
  mark(FL.mesh); mark(pieceMesh);
  for (const k in NODE_MESH) mark(NODE_MESH[k]);
  if (CHESTS.base) mark(CHESTS.base); if (CHESTS.lid) mark(CHESTS.lid);
  for (const h of HOUSE.list) { mark(h.g); mark(h.piv); mark(h.fire); mark(h.glow); if (h.res) mark(h.res.m.g); }
  for (const it of LR.items) mark(it.g);
  if (RIFT.g) mark(RIFT.g);
  if (mill && mill.sails) mark(mill.sails);
  if (typeof camera !== 'undefined') mark(camera);
  const isSkipped = o => { for (let p = o; p; p = p.parent) if (skip.has(p)) return true; return false; };
  const CELL = 300, colors = [], palette = new Map();
  const lin2srgb = c => (c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055);
  const swatch = (r, g, b) => { const q = v => Math.max(0, Math.min(31, Math.round(lin2srgb(Math.max(0, Math.min(1, v))) * 31))); const key = (q(r) << 10) | (q(g) << 5) | q(b); let i = palette.get(key); if (i == null) { i = colors.length; palette.set(key, i); colors.push(key); } return i; };
  // ── every other static thing, as simple shapes Roblox can build from ordinary parts ──
  // A mesh made of one primitive (a box, ball, cylinder, cone...) is that shape. A merged mesh (a
  // tree, a pine, a cactus, a mushroom: several primitives baked together) is split back into the
  // pieces it was made of, and each piece becomes the shape that fits it best.
  const STUDS = 3;
  const lin2s = c => (c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055);
  const primCache = new Map();
  function primsOf(geo) {
    if (primCache.has(geo.uuid)) return primCache.get(geo.uuid);
    const P = geo.parameters || {}, t = geo.type, out = [];
    const I = new T.Matrix4();
    if (t === 'BoxGeometry') out.push({ k: 'box', s: [P.width, P.height, P.depth], m: I });
    else if (t === 'SphereGeometry') out.push({ k: 'ball', s: [P.radius * 2, P.radius * 2, P.radius * 2], m: I });
    else if (t === 'CylinderGeometry') { const r = Math.max(P.radiusTop, P.radiusBottom); const cone = Math.abs(P.radiusTop - P.radiusBottom) > 0.3 * r; out.push({ k: cone ? 'cone' : 'cyl', s: [r * 2, P.height, r * 2], d: P.radiusTop < P.radiusBottom ? 1 : -1, m: I }); }
    else if (t === 'ConeGeometry') out.push({ k: 'cone', s: [P.radius * 2, P.height, P.radius * 2], d: 1, m: I });
    else if (t === 'IcosahedronGeometry' || t === 'DodecahedronGeometry' || t === 'TetrahedronGeometry') out.push({ k: 'ball', s: [P.radius * 2, P.radius * 2, P.radius * 2], m: I });
    else if (t === 'OctahedronGeometry') out.push({ k: 'gem', s: [P.radius * 2, P.radius * 2, P.radius * 2], m: I });
    else if (t === 'TorusGeometry') out.push({ k: 'ring', s: [(P.radius + P.tube) * 2, P.tube * 2, (P.radius + P.tube) * 2], m: new T.Matrix4().makeRotationX(Math.PI / 2) });
    else {
      // split a merged mesh into the connected pieces it was built from
      const pos = geo.attributes.position, idx = geo.index, col = geo.attributes.color;
      const n = pos.count, parent = new Int32Array(n);
      for (let a = 0; a < n; a++) parent[a] = a;
      const find = a => { while (parent[a] !== a) { parent[a] = parent[parent[a]]; a = parent[a]; } return a; };
      const join = (a, b) => { a = find(a); b = find(b); if (a !== b) parent[a] = b; };
      const key = new Map();
      for (let a = 0; a < n; a++) { const k = Math.round(pos.getX(a) * 1000) + ',' + Math.round(pos.getY(a) * 1000) + ',' + Math.round(pos.getZ(a) * 1000); const o = key.get(k); if (o !== undefined) join(a, o); else key.set(k, a); }
      const tri = idx ? idx.count / 3 : n / 3;
      for (let f = 0; f < tri; f++) { const a = idx ? idx.getX(f * 3) : f * 3, b = idx ? idx.getX(f * 3 + 1) : f * 3 + 1, c = idx ? idx.getX(f * 3 + 2) : f * 3 + 2; join(a, b); join(b, c); }
      const groups = new Map();
      for (let a = 0; a < n; a++) { const r = find(a); let g = groups.get(r); if (!g) { g = []; groups.set(r, g); } g.push(a); }
      for (const g of groups.values()) {
        if (g.length < 3) continue;
        const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9]; let cr = 0, cg = 0, cb = 0;
        for (const a of g) { const v = [pos.getX(a), pos.getY(a), pos.getZ(a)]; for (let q = 0; q < 3; q++) { mn[q] = Math.min(mn[q], v[q]); mx[q] = Math.max(mx[q], v[q]); } if (col) { cr += col.getX(a); cg += col.getY(a); cb += col.getZ(a); } }
        const sz = [mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]].map(v => Math.max(v, 0.02));
        const cen = [(mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, (mn[2] + mx[2]) / 2];
        const vc = col ? [cr / g.length, cg / g.length, cb / g.length] : null;
        let k = 'ball', d = 0;
        const uniq = new Set(g.map(a => Math.round(pos.getX(a) * 100) + ',' + Math.round(pos.getY(a) * 100) + ',' + Math.round(pos.getZ(a) * 100))).size;
        if (uniq <= 8) k = 'box';
        else if (sz[1] > 1.25 * Math.max(sz[0], sz[2])) {
          // tall: a cylinder, or a cone if one end is much narrower
          const lowY = mn[1] + sz[1] * 0.2, highY = mx[1] - sz[1] * 0.2; let lo = 0, hi = 0;
          for (const a of g) { const rr = Math.hypot(pos.getX(a) - cen[0], pos.getZ(a) - cen[2]); if (pos.getY(a) <= lowY) lo = Math.max(lo, rr); if (pos.getY(a) >= highY) hi = Math.max(hi, rr); }
          if (hi < lo * 0.5) { k = 'cone'; d = 1; } else if (lo < hi * 0.5) { k = 'cone'; d = -1; } else k = 'cyl';
        }
        out.push({ k, s: sz, d, m: new T.Matrix4().makeTranslation(cen[0], cen[1], cen[2]), vc });
      }
    }
    primCache.set(geo.uuid, out);
    return out;
  }
  const shapes = [];
  const _m = new T.Matrix4(), _mi = new T.Matrix4(), _f = new T.Matrix4(), _pp = new T.Vector3(), _q = new T.Quaternion(), _sc = new T.Vector3(), _w = new T.Vector3(), _ic = new T.Color();
  scene.traverse(o => {
    if (!(o.isMesh || o.isInstancedMesh) || o.isSprite || o.isPoints || o.isLine || isSkipped(o)) return;
    for (let p = o; p; p = p.parent) if (!p.visible) return;
    const geo = o.geometry; if (!geo || !geo.attributes || !geo.attributes.position) return;
    const mat = Array.isArray(o.material) ? o.material[0] : o.material;
    if (!mat || mat === OUTLINE_MAT || mat.isShaderMaterial) return;
    if (o.name === 'kcloud' || (o.isInstancedMesh && o.count >= 20000)) return; // the cloud under Aeloria; grass tufts (Roblox terrain grows its own)
    if (mat.transparent && mat.opacity < 0.5) return;
    if (mat.blending === T.AdditiveBlending) return;
    const prims = primsOf(geo);
    if (!prims.length) return;
    const base = mat.color ? mat.color.clone() : new T.Color(0.7, 0.7, 0.7);
    const ei = mat.emissiveIntensity == null ? 1 : mat.emissiveIntensity;
    const glow = mat.isMeshBasicMaterial || (mat.emissive && (mat.emissive.r + mat.emissive.g + mat.emissive.b) * ei > 0.6);
    const count = o.isInstancedMesh ? o.count : 1;
    for (let k = 0; k < count; k++) {
      _m.copy(o.matrixWorld);
      if (o.isInstancedMesh) { o.getMatrixAt(k, _mi); _m.multiply(_mi); }
      if (Math.abs(_m.determinant()) < 1e-8) continue;
      _w.setFromMatrixPosition(_m);
      if (inRegion(_w.x, _w.z) || (!o.isInstancedMesh && inHouse(_w.x, _w.z))) continue;
      if (_w.y > 60 && _w.z > 1400) continue; // Aeloria, the sky kingdom: out of reach in Roblox
      _ic.setRGB(1, 1, 1);
      if (o.isInstancedMesh && o.instanceColor) o.getColorAt(k, _ic);
      for (const pr of prims) {
        _f.multiplyMatrices(_m, pr.m);
        _f.decompose(_pp, _q, _sc);
        const sz = [Math.abs(pr.s[0] * _sc.x), Math.abs(pr.s[1] * _sc.y), Math.abs(pr.s[2] * _sc.z)];
        if (Math.max(sz[0], sz[1], sz[2]) < 0.08) continue; // too small to see
        const c = base.clone().multiply(_ic);
        if (pr.vc && mat.vertexColors) c.multiply(new T.Color(pr.vc[0], pr.vc[1], pr.vc[2]));
        if (glow && mat.emissive) c.add(mat.emissive.clone().multiplyScalar(ei));
        shapes.push([pr.k, +_pp.x.toFixed(3), +_pp.y.toFixed(3), +_pp.z.toFixed(3), ...sz.map(v => +v.toFixed(3)), +_q.x.toFixed(4), +_q.y.toFixed(4), +_q.z.toFixed(4), +_q.w.toFixed(4),
          ...[c.r, c.g, c.b].map(v => Math.round(Math.max(0, Math.min(1, lin2s(v))) * 255)), glow ? 1 : 0, pr.d || 0]);
      }
    }
  });
  D.shapeCount = shapes.length;
  return JSON.stringify({ data: D, pieces, shapes });
};
