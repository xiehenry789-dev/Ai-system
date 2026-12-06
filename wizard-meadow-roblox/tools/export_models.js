// Runs inside the browser game (spliced into a copy of index.html, so it can see the game's own
// variables) and turns its models into .glb files for Roblox Studio's 3D importer.
// Colours live in materials, vertex colours and per-instance colours, so every vertex is given
// a UV pointing at a swatch of its colour in a small palette texture that travels with the file.
window.__exportModels = function () {
  const STUDS = 3.0; // the browser game's metres to Roblox studs
  const MAX_TRIS = 19000; // Roblox's limit per mesh is 20,000
  const lin2srgb = c => (c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055);

  function newFile() {
    return { nodes: [], palette: new Map(), colors: [] };
  }
  function swatch(file, r, g, b) {
    const q = v => Math.max(0, Math.min(31, Math.round(lin2srgb(Math.max(0, Math.min(1, v))) * 31)));
    const key = (q(r) << 10) | (q(g) << 5) | q(b);
    let i = file.palette.get(key);
    if (i == null) { i = file.colors.length; file.palette.set(key, i); file.colors.push(key); }
    return i;
  }

  // things that are never part of a model
  const skip = new Set();
  const mark = o => { if (o && o.traverse) o.traverse(c => skip.add(c)); };
  mark(window.__grassMesh); if (typeof water !== 'undefined') mark(water.mesh || water); if (typeof sky !== 'undefined') mark(sky);
  if (typeof clouds !== 'undefined') clouds.forEach(mark);
  if (typeof TERR !== 'undefined') TERR.tiles.forEach(t => { mark(t.full); mark(t.low); });
  for (const e of enemies) mark(e.m.g);
  for (const v of VILLAGERS) mark(v.m.g);
  if (typeof FAIRY !== 'undefined') mark(FAIRY.g);
  if (typeof FL !== 'undefined') mark(FL.mesh);
  // houses are exported with an open doorway and nobody home; Roblox adds its own door and people
  if (typeof HOUSE !== 'undefined') for (const h of HOUSE.list) { mark(h.piv); if (h.res) mark(h.res.m.g); mark(h.fire); }
  const isSkipped = o => { for (let p = o; p; p = p.parent) if (skip.has(p)) return true; return false; };

  const _m = new THREE.Matrix4(), _mi = new THREE.Matrix4(), _n = new THREE.Matrix3(), _v = new THREE.Vector3(), _w = new THREE.Vector3(), _c = new THREE.Color(), _ic = new THREE.Color();

  // add one mesh's triangles; `frame` maps world space into the model's own space
  function addMesh(acc, mesh, frame, keep, file) {
    const geo = mesh.geometry;
    if (!geo || !geo.attributes || !geo.attributes.position) return;
    const mat = Array.isArray(mesh.material) ? mesh.material[0] : mesh.material;
    if (!mat || mat === OUTLINE_MAT || mesh.isPoints || mesh.isLine || mesh.isSprite) return;
    if (mat.transparent && mat.opacity < 0.3) return;
    if (mat.blending === THREE.AdditiveBlending) return;
    const g = geo.index ? geo.toNonIndexed() : geo;
    const pos = g.attributes.position, nor = g.attributes.normal, col = g.attributes.color;
    const base = mat.color ? mat.color.clone() : new THREE.Color(0.7, 0.7, 0.7);
    const em = mat.emissive ? mat.emissive.clone().multiplyScalar(mat.emissiveIntensity == null ? 1 : mat.emissiveIntensity) : new THREE.Color(0, 0, 0);
    const count = mesh.isInstancedMesh ? mesh.count : 1;
    for (let k = 0; k < count; k++) {
      _m.copy(mesh.matrixWorld);
      if (mesh.isInstancedMesh) { mesh.getMatrixAt(k, _mi); _m.multiply(_mi); }
      _w.setFromMatrixPosition(_m);
      if (keep && !keep(_w)) continue;
      if (_m.determinant() === 0 || Math.abs(_m.getMaxScaleOnAxis()) < 0.02) continue;
      _ic.setRGB(1, 1, 1);
      if (mesh.isInstancedMesh && mesh.instanceColor) mesh.getColorAt(k, _ic);
      const full = new THREE.Matrix4().multiplyMatrices(frame, _m);
      _n.getNormalMatrix(full);
      for (let t = 0; t + 2 < pos.count; t += 3) {
        if (acc.tris >= MAX_TRIS) { acc.parts.push(acc.cur); acc.cur = { p: [], n: [], s: [] }; acc.tris = 0; }
        _c.copy(base).multiply(_ic);
        if (col && mat.vertexColors) _c.multiply(new THREE.Color((col.getX(t) + col.getX(t + 1) + col.getX(t + 2)) / 3, (col.getY(t) + col.getY(t + 1) + col.getY(t + 2)) / 3, (col.getZ(t) + col.getZ(t + 1) + col.getZ(t + 2)) / 3));
        _c.add(em);
        const sw = swatch(file, _c.r, _c.g, _c.b);
        for (let j = 0; j < 3; j++) {
          const i = t + j;
          _v.fromBufferAttribute(pos, i).applyMatrix4(full).multiplyScalar(STUDS);
          acc.cur.p.push(_v.x, _v.y, _v.z);
          if (nor) { _v.fromBufferAttribute(nor, i).applyMatrix3(_n).normalize(); acc.cur.n.push(_v.x, _v.y, _v.z); } else acc.cur.n.push(0, 1, 0);
          acc.cur.s.push(sw);
        }
        acc.tris++;
      }
    }
  }

  function model(file, name, roots, frame, keep) {
    const acc = { parts: [], cur: { p: [], n: [], s: [] }, tris: 0 };
    for (const root of roots) {
      root.updateMatrixWorld(true);
      root.traverse(o => { if ((o.isMesh || o.isInstancedMesh) && (!keep || !isSkipped(o))) addMesh(acc, o, frame, keep, file); });
    }
    if (acc.cur.p.length) acc.parts.push(acc.cur);
    acc.parts.forEach((part, k) => file.nodes.push({ name: acc.parts.length > 1 ? name + '_' + (k + 1) : name, ...part }));
    return acc.parts.length;
  }

  // a region of the world: everything within a box around (x, z), turned so the model faces +Z
  function region(file, name, x, z, half, height, yaw, yLift) {
    const y = groundH(x, z) + (yLift || 0);
    const frame = new THREE.Matrix4().makeRotationY(-(yaw || 0)).multiply(new THREE.Matrix4().makeTranslation(-x, -y, -z));
    const inv = new THREE.Matrix4().copy(frame);
    const keep = w => { const l = w.clone().applyMatrix4(inv); return Math.abs(l.x) <= half[0] && Math.abs(l.z) <= half[1] && l.y > -1.5 && l.y < height; };
    const roots = [];
    const allowed = new Set([pieceMesh, TR.mesh, CHESTS.base, CHESTS.lid]);
    scene.traverse(o => { if ((o.isMesh || o.isInstancedMesh) && !isSkipped(o) && (!o.isInstancedMesh || allowed.has(o))) roots.push(o); });
    const acc = { parts: [], cur: { p: [], n: [], s: [] }, tris: 0 };
    for (const o of roots) { o.updateMatrixWorld(false); addMesh(acc, o, frame, keep, file); }
    if (acc.cur.p.length) acc.parts.push(acc.cur);
    acc.parts.forEach((part, k) => file.nodes.push({ name: acc.parts.length > 1 ? name + '_' + (k + 1) : name, ...part }));
  }

  // a free-standing group, moved to the origin and unturned
  function group(file, name, g) {
    const saved = [g.position.clone(), g.rotation.clone(), g.parent];
    g.position.set(0, 0, 0); g.rotation.set(0, 0, 0); g.updateMatrixWorld(true);
    model(file, name, [g], new THREE.Matrix4(), null);
    g.position.copy(saved[0]); g.rotation.copy(saved[1]); g.updateMatrixWorld(true);
  }

  // ── the files ──
  const files = {};
  const report = {};

  // the world's buildings and props
  const W = newFile();
  if (mill.sails) mark(mill.sails);
  region(W, 'OldTower', TOWER.x, TOWER.z, [8, 8], 40);
  region(W, 'Windmill', MILL.x, MILL.z, [6, 6], 30);
  region(W, 'Well', WELL.x, WELL.z, [2.4, 2.4], 6);
  region(W, 'Ruins', RUIN.x, RUIN.z, [9, 9], 10);
  region(W, 'Cottage', COT.x, COT.z, [4.5, 3.5], 9, COT.yaw);
  if (typeof STONES !== 'undefined') region(W, 'StandingStones', STONES.x, STONES.z, [11, 11], 10);
  const H = HOUSES.filter(h => h.y0 > -5 && h.y0 < 40);
  const houseMeta = {};
  H.slice(0, 4).forEach((h, k) => {
    region(W, 'House' + (k + 1), h.cx, h.cz, [h.W / 2 + 0.45, h.D / 2 + 0.45], 9, h.yaw);
    const hl = HOUSE.list.find(x => x.H === h);
    houseMeta['House' + (k + 1)] = { W: h.W * STUDS, D: h.D * STUDS, Tk: h.Tk * STUDS, bed: hl && hl.bed.map(v => v * STUDS), hearth: hl && hl.hearth.map(v => v * STUDS), drawers: hl && hl.drawers.map(v => v * STUDS), ix: hl && hl.ix * STUDS, iz: hl && hl.iz * STUDS };
  });
  report.houses = houseMeta;
  if (LIFE.lamps[0]) region(W, 'Lantern', LIFE.lamps[0].p.x, LIFE.lamps[0].p.z, [1.2, 1.2], 4);
  if (LIFE.signs[0]) region(W, 'Signpost', LIFE.signs[0].x, LIFE.signs[0].z, [2, 2], 4);
  if (CHESTS && CHESTS[0]) region(W, 'Chest', CHESTS[0].x, CHESTS[0].z, [1.2, 1.2], 2);
  // trees: a few of the meadow's own, each on its own
  const treeIdx = [];
  for (let i = 0; i < TR.n && treeIdx.length < 4; i++) if (TR.grow[i] >= 1 && TR.fx[i * 2] < 0.1 && TR.fx[i * 2 + 1] < 0.1 && (treeIdx.length === 0 || Math.abs(TR.s[i] - TR.s[treeIdx[treeIdx.length - 1]]) > 0.1)) treeIdx.push(i);
  treeIdx.forEach((i, k) => region(W, 'Tree' + (k + 1), TR.x[i], TR.z[i], [0.6, 0.6], 20));
  if (mill.sails) {
    mill.sails.traverse(c => skip.delete(c));
    // where the sails turn, relative to the foot of the mill, and which way the mill faces
    mill.sails.updateMatrixWorld(true);
    const hp = new THREE.Vector3().setFromMatrixPosition(mill.sails.matrixWorld);
    const q = new THREE.Quaternion(); mill.sails.parent.getWorldQuaternion(q);
    const yaw = new THREE.Euler().setFromQuaternion(q, 'YXZ').y;
    report.millHub = { offset: [(hp.x - MILL.x) * STUDS, (hp.y - groundH(MILL.x, MILL.z)) * STUDS, (hp.z - MILL.z) * STUDS], yaw };
    group(W, 'WindmillSails', mill.sails);
  }
  files.World = W;

  // a mesh as simple shapes Roblox can make from ordinary parts (no EditableMesh needed): its kind,
  // size in studs, where it sits relative to `frame`, its colour and whether it glows
  function shapesOf(mesh, frame) {
    const out = [];
    const geo = mesh.geometry;
    if (!geo || !geo.attributes || !geo.attributes.position) return out;
    const mat = Array.isArray(mesh.material) ? mesh.material[0] : mesh.material;
    if (!mat || mat === OUTLINE_MAT || mat.isShaderMaterial || mesh.isPoints || mesh.isLine || mesh.isSprite) return out;
    if (mat.transparent && mat.opacity < 0.3) return out;
    if (mat.blending === THREE.AdditiveBlending) return out;
    const P = geo.parameters || {};
    const t = geo.type;
    let kind, size, extra = new THREE.Matrix4();
    if (t === 'BoxGeometry') { kind = 'box'; size = [P.width, P.height, P.depth]; }
    else if (t === 'SphereGeometry') { kind = 'ball'; size = [P.radius * 2, P.radius * 2, P.radius * 2]; }
    else if (t === 'CylinderGeometry') { kind = Math.abs(P.radiusTop - P.radiusBottom) > 0.3 * Math.max(P.radiusTop, P.radiusBottom) ? 'cone' : 'cyl'; size = [Math.max(P.radiusTop, P.radiusBottom) * 2, P.height, Math.max(P.radiusTop, P.radiusBottom) * 2]; if (kind === 'cone') { size.push(P.radiusTop < P.radiusBottom ? 1 : -1); } }
    else if (t === 'ConeGeometry') { kind = 'cone'; size = [P.radius * 2, P.height, P.radius * 2, 1]; }
    else if (t === 'IcosahedronGeometry' || t === 'DodecahedronGeometry' || t === 'OctahedronGeometry' || t === 'TetrahedronGeometry') { kind = t === 'OctahedronGeometry' ? 'gem' : 'ball'; size = [P.radius * 2, P.radius * 2, P.radius * 2]; }
    else if (t === 'TorusGeometry') { kind = 'ring'; size = [(P.radius + P.tube) * 2, P.tube * 2, (P.radius + P.tube) * 2]; extra.makeRotationX(Math.PI / 2); }
    else if (t === 'PlaneGeometry') { kind = 'box'; size = [P.width, P.height, 0.02]; }
    else if (t === 'CircleGeometry') { kind = 'cyl'; size = [P.radius * 2, 0.02, P.radius * 2]; extra.makeRotationX(Math.PI / 2); }
    else {
      // anything else: the box round it, rounded if it is a smooth shape
      geo.computeBoundingBox();
      const b = geo.boundingBox, c = new THREE.Vector3(); b.getCenter(c);
      kind = geo.attributes.position.count > 60 ? 'ball' : 'box';
      size = [b.max.x - b.min.x, b.max.y - b.min.y, b.max.z - b.min.z].map(v => Math.max(v, 0.02));
      extra.makeTranslation(c.x, c.y, c.z);
    }
    const base = mat.color ? mat.color.clone() : new THREE.Color(0.7, 0.7, 0.7);
    let col = base, glow = false;
    if (col && mat.vertexColors && geo.attributes.color) { const cc = geo.attributes.color; col = new THREE.Color(cc.getX(0), cc.getY(0), cc.getZ(0)).multiply(base); }
    const ei = mat.emissiveIntensity == null ? 1 : mat.emissiveIntensity;
    if (mat.emissive && (mat.emissive.r + mat.emissive.g + mat.emissive.b) * ei > 0.6) { glow = true; col = col.clone().add(mat.emissive.clone().multiplyScalar(ei)); }
    if (mat.isMeshBasicMaterial) glow = true;
    const lin2s = c => (c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055);
    const rgb = [col.r, col.g, col.b].map(v => Math.round(Math.max(0, Math.min(1, lin2s(v))) * 255));
    const count = mesh.isInstancedMesh ? mesh.count : 1;
    const mi = new THREE.Matrix4(), m = new THREE.Matrix4(), Pp = new THREE.Vector3(), Qq = new THREE.Quaternion(), Ss = new THREE.Vector3();
    for (let k = 0; k < count; k++) {
      m.copy(mesh.matrixWorld);
      if (mesh.isInstancedMesh) { mesh.getMatrixAt(k, mi); m.multiply(mi); }
      m.premultiply(frame).multiply(extra);
      m.decompose(Pp, Qq, Ss);
      if (Math.abs(Ss.x * Ss.y * Ss.z) < 1e-6) continue;
      const sz = [Math.abs(size[0] * Ss.x), Math.abs(size[1] * Ss.y), Math.abs(size[2] * Ss.z)].map(v => +(v * STUDS).toFixed(3));
      out.push({ k: kind, s: sz, d: size[3] || 0, p: [Pp.x * STUDS, Pp.y * STUDS, Pp.z * STUDS].map(v => +v.toFixed(3)), q: [Qq.x, Qq.y, Qq.z, Qq.w].map(v => +v.toFixed(4)), c: rgb, g: glow ? 1 : 0 });
    }
    return out;
  }

  // a monster as a rig: each part the game moves (head, body, limbs, legs, wings, tail segments...)
  // becomes its own mesh around its own joint, with where that joint sits on its parent part
  report.rigs = {};
  function rig(file, type, m, base, group) {
    const named = new Map();
    const add = (name, o) => { if (o && o.isObject3D && o !== m.g && !named.has(o)) named.set(o, name); };
    for (const k in m) {
      const v = m[k];
      if (k === 'g' || k === 'mats' || k === 'base') continue;
      if (v && v.isObject3D) add(k, v);
      else if (Array.isArray(v)) v.forEach((o, i) => add(k + i, o));
      else if (v && typeof v === 'object' && !v.isMaterial) for (const kk in v) { const x = v[kk]; if (x && x.isObject3D) add(kk, x); else if (Array.isArray(x)) x.forEach((o, i) => add(kk + i, o)); }
    }
    m.g.updateMatrixWorld(true);
    const P = new THREE.Vector3(), Q = new THREE.Quaternion(), Sc = new THREE.Vector3();
    const noScale = o => { o.matrixWorld.decompose(P, Q, Sc); return new THREE.Matrix4().compose(P.clone(), Q.clone(), new THREE.Vector3(1, 1, 1)); };
    const owner = o => { for (let p = o; p; p = p.parent) { if (p === m.g) return null; if (named.has(p)) return p; } return null; };
    const nodes = [{ o: null, name: 'root', frame: noScale(m.g) }];
    for (const [o, name] of named) nodes.push({ o, name, frame: noScale(o) });
    const rigInfo = [];
    const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
    for (const n of nodes) {
      const acc = { parts: [], cur: { p: [], n: [], s: [] }, tris: 0 };
      const inv = new THREE.Matrix4().copy(n.frame).invert();
      m.g.traverse(o => { if ((o.isMesh || o.isInstancedMesh) && owner(o) === n.o && !(n.o === null && owner(o) !== null)) addMesh(acc, o, inv, null, file); });
      if (acc.cur.p.length) acc.parts.push(acc.cur);
      const nodeName = type + '~' + n.name;
      acc.parts.forEach((part, k) => {
        file.nodes.push({ name: acc.parts.length > 1 ? nodeName + '_' + (k + 1) : nodeName, ...part });
        // the whole monster's size, in the root's frame
        const toRoot = new THREE.Matrix4().copy(new THREE.Matrix4().copy(nodes[0].frame).invert()).multiply(n.frame);
        const v = new THREE.Vector3();
        for (let i = 0; i < part.p.length; i += 3) { v.set(part.p[i] / STUDS, part.p[i + 1] / STUDS, part.p[i + 2] / STUDS).applyMatrix4(toRoot); for (let a = 0; a < 3; a++) { mn[a] = Math.min(mn[a], v.getComponent(a) * STUDS); mx[a] = Math.max(mx[a], v.getComponent(a) * STUDS); } }
      });
      // where this part's joint is on its parent part (or on the monster)
      let parentNode = nodes[0], parentName = 'root';
      if (n.o) { const pa = owner(n.o.parent) || null; if (pa) { parentName = named.get(pa); parentNode = nodes.find(x => x.o === pa); } }
      const rel = n.o ? new THREE.Matrix4().copy(parentNode.frame).invert().multiply(n.frame) : new THREE.Matrix4();
      rel.decompose(P, Q, Sc);
      const shapes = [];
      const invN = new THREE.Matrix4().copy(n.frame).invert();
      m.g.traverse(o => { if ((o.isMesh || o.isInstancedMesh) && owner(o) === n.o && !(n.o === null && owner(o) !== null)) shapes.push(...shapesOf(o, invN)); });
      rigInfo.push({ shapes, name: n.name, mesh: acc.parts.length ? nodeName : null, parts: acc.parts.length, parent: n.o ? parentName : null,
        pos: [P.x * STUDS, P.y * STUDS, P.z * STUDS].map(x => +x.toFixed(3)), q: [Q.x, Q.y, Q.z, Q.w].map(x => +x.toFixed(4)),
        side: n.o ? Math.sign(new THREE.Vector3().setFromMatrixPosition(n.frame).x) : 0 });
    }
    // parents before children
    const order = [], seen = new Set(['root']);
    while (order.length < rigInfo.length) { let moved = false; for (const r of rigInfo) if (!order.includes(r) && (r.parent === null || seen.has(r.parent))) { order.push(r); seen.add(r.name); moved = true; } if (!moved) { rigInfo.forEach(r => { if (!order.includes(r)) order.push(r); }); } }
    report.rigs[type] = { base: base || ETYPES[type].base || type, group: group || 'Monsters', parts: order };
    report[(group || 'Monsters') + '/' + type] = { tris: 0, size: [mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]].map(v => +v.toFixed(1)), min: mn.map(v => +v.toFixed(2)) };
  }

  // every kind of monster, built the same way the game builds them
  const MO = newFile();
  const made = [];
  for (const type of Object.keys(ETYPES)) {
    try {
      const e = spawnEnemy(type, 0, 0, {});
      e.m.g.position.set(0, 0, 0); e.m.g.rotation.set(0, 0, 0); e.m.g.scale.setScalar(e.m.g.scale.x);
      e.m.g.updateMatrixWorld(true);
      const was = new Set(skip); skip.clear();
      rig(MO, type, e.m);
      was.forEach(o => skip.add(o));
      made.push(e);
    } catch (err) { report['monster ' + type] = String(err); }
  }
  for (const e of made) { const k = enemies.indexOf(e); if (k >= 0) { scene.remove(e.m.g, e.bar.bg, e.bar.fill); if (e.blob) scene.remove(e.blob); if (e.badge) scene.remove(e.badge); enemies.splice(k, 1); } }
  files.AllMonsters = MO;
  // the ones the Roblox game uses right now, in a small file that imports quickly
  // every monster the world uses (the imps are left out: Roblox uses other monsters in their place)
  const USED = ['archer', 'basilisk', 'bog', 'boss', 'brute', 'cavespider', 'crab', 'crystalbeetle', 'crystalgolem', 'duskbat', 'emberbat', 'emberelem', 'frostslime', 'frostwolf', 'ghost', 'golem', 'gravebat', 'greenslime',
    'griffin', 'icegolem', 'junglespider', 'lavahound', 'magmagolem', 'magmaslime', 'mirebeetle', 'mummy', 'naga', 'oakheart', 'obsidiangolem', 'raider', 'sandwyrm', 'scorpion', 'seabrute', 'shardwisp', 'shellback',
    'shroomling', 'skeleton', 'skyguard', 'spider', 'sporebeast', 'stalker', 'stormwisp', 'swampwisp', 'vinehorror', 'wisp'];
  files.Monsters = { nodes: MO.nodes.filter(n => USED.includes(n.name.split('~')[0])), palette: MO.palette, colors: MO.colors };

  // people, Pip and the staff
  const CH = newFile();
  // people as rigs too, so they walk and wave
  const person = (name, m) => { m.g.position.set(0, 0, 0); m.g.rotation.set(0, 0, 0); m.g.updateMatrixWorld(true); rig(CH, name, { head: m.head, limbs: m.limbs, g: m.g }, 'person', 'Characters'); };
  for (let k = 1; k <= 4; k++) person('Villager' + k, buildVillager());
  try { person('Elder', buildElder()); } catch (err) { report.elder = String(err); }
  try { person('Merchant', buildMerchant()); } catch (err) { report.merchant = String(err); }
  if (FAIRY.g) group(CH, 'Pip', FAIRY.g.clone());
  try {
    // where the glowing orb sits on the staff, in the staff's own space (for the Roblox first-person view)
    staff.updateMatrixWorld(true);
    const ow = new THREE.Vector3(); orb.getWorldPosition(ow); const ol = staff.worldToLocal(ow.clone());
    report.staffOrb = [ol.x * STUDS, ol.y * STUDS, ol.z * STUDS];
    group(CH, 'Staff', staff.clone());
  } catch (err) { report.staff = String(err); }
  files.Characters = CH;

  // ── write each file as .glb ──
  const out = {};
  for (const fname in files) {
    const f = files[fname];
    // the palette texture: 8x8 pixel swatches, 32 to a row
    const grid = 32, cell = 16, size = grid * cell;
    const cv = document.createElement('canvas'); cv.width = cv.height = size;
    const cx = cv.getContext('2d');
    f.colors.forEach((key, i) => {
      const r = ((key >> 10) & 31) / 31, g = ((key >> 5) & 31) / 31, b = (key & 31) / 31;
      cx.fillStyle = `rgb(${Math.round(r * 255)},${Math.round(g * 255)},${Math.round(b * 255)})`;
      cx.fillRect((i % grid) * cell, Math.floor(i / grid) * cell, cell, cell);
    });
    const png = Uint8Array.from(atob(cv.toDataURL('image/png').split(',')[1]), c => c.charCodeAt(0));
    const uvOf = i => [((i % grid) + 0.5) / grid, (Math.floor(i / grid) + 0.5) / grid];
    // binary buffer: per node positions, normals, uvs; then the png
    const views = [], accessors = [], meshes = [], nodes = [], chunks = [];
    let off = 0;
    const push = (arr, target) => { const b = new Uint8Array(arr.buffer); chunks.push(b); const pad = (4 - (b.length % 4)) % 4; if (pad) chunks.push(new Uint8Array(pad)); views.push({ buffer: 0, byteOffset: off, byteLength: b.length, ...(target ? { target } : {}) }); off += b.length + pad; return views.length - 1; };
    f.nodes.forEach(nd => {
      const n = nd.p.length / 3;
      const P = new Float32Array(nd.p), N = new Float32Array(nd.n), U = new Float32Array(n * 2);
      for (let i = 0; i < n; i++) { const uv = uvOf(nd.s[i]); U[i * 2] = uv[0]; U[i * 2 + 1] = uv[1]; }
      const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
      for (let i = 0; i < n; i++) for (let a = 0; a < 3; a++) { mn[a] = Math.min(mn[a], P[i * 3 + a]); mx[a] = Math.max(mx[a], P[i * 3 + a]); }
      const a0 = accessors.push({ bufferView: push(P, 34962), componentType: 5126, count: n, type: 'VEC3', min: mn, max: mx }) - 1;
      const a1 = accessors.push({ bufferView: push(N, 34962), componentType: 5126, count: n, type: 'VEC3' }) - 1;
      const a2 = accessors.push({ bufferView: push(U, 34962), componentType: 5126, count: n, type: 'VEC2' }) - 1;
      meshes.push({ name: nd.name, primitives: [{ attributes: { POSITION: a0, NORMAL: a1, TEXCOORD_0: a2 }, material: 0 }] });
      nodes.push({ name: nd.name, mesh: meshes.length - 1 });
      report[fname + '/' + nd.name] = { tris: n / 3, size: [mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]].map(v => +v.toFixed(1)) };
    });
    const imgView = push(png);
    const json = {
      asset: { version: '2.0', generator: 'Wizard Meadow export' }, scene: 0, scenes: [{ nodes: nodes.map((_, i) => i) }], nodes, meshes,
      materials: [{ name: fname + 'Palette', pbrMetallicRoughness: { baseColorTexture: { index: 0 }, metallicFactor: 0, roughnessFactor: 1 } }],
      textures: [{ source: 0, sampler: 0 }], samplers: [{ magFilter: 9728, minFilter: 9728 }], images: [{ bufferView: imgView, mimeType: 'image/png' }],
      accessors, bufferViews: views, buffers: [{ byteLength: off }],
    };
    let js = new TextEncoder().encode(JSON.stringify(json));
    const jpad = (4 - (js.length % 4)) % 4; if (jpad) { const t = new Uint8Array(js.length + jpad); t.set(js); t.fill(32, js.length); js = t; }
    const total = 12 + 8 + js.length + 8 + off;
    const buf = new Uint8Array(total), dv = new DataView(buf.buffer);
    dv.setUint32(0, 0x46546c67, true); dv.setUint32(4, 2, true); dv.setUint32(8, total, true);
    dv.setUint32(12, js.length, true); dv.setUint32(16, 0x4e4f534a, true); buf.set(js, 20);
    let o = 20 + js.length; dv.setUint32(o, off, true); dv.setUint32(o + 4, 0x004e4942, true); o += 8;
    for (const c of chunks) { buf.set(c, o); o += c.length; }
    let s = ''; for (let i = 0; i < buf.length; i += 0x8000) s += String.fromCharCode.apply(null, buf.subarray(i, i + 0x8000));
    out[fname] = btoa(s);
    report[fname + ' colours'] = f.colors.length;
  }
  // the same models as raw triangles and colours, for packing straight into the place file
  const raw = {};
  for (const fname of ['World', 'Monsters', 'Characters']) {
    const f = files[fname];
    raw[fname] = { colors: f.colors, nodes: f.nodes.map(n => ({ name: n.name, p: n.p.map(v => Math.round(v * 100) / 100), s: n.s.filter((_, i) => i % 3 === 0) })) };
  }
  return { files: out, report, raw };
};
