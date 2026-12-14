// Builds WizardMonsters.glb: every monster of the game as chunky, faceted low-poly meshes (one mesh
// per moving part, so the game's animations still work), coloured from one small palette texture.
// Import the .glb once into Roblox Studio (Avatar > Import 3D) and put the result in
// ReplicatedStorage as "MonsterMeshes"; the game then wears these instead of the part-built shapes.
// Run (after tools/gen_creatures.js): node tools/make_monster_meshes.js <three node_modules dir> [preview.png] [names]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const T3 = process.argv[2];
const preview = process.argv[3];
const ROOT = path.join(__dirname, '..');
// the monsters exactly as the game rigs them (assets/creatures.json, from tools/gen_creatures.js)
const mon = JSON.parse(fs.readFileSync(path.join(ROOT, 'assets/creatures.json'), 'utf8'));

const SCULPT = fs.readFileSync(path.join(__dirname, 'sculpt.js'), 'utf8');
const page = `<html><body style="margin:0;background:#9fb8c8">
<script type="importmap">{"imports":{"three":"http://lib/build/three.module.js"}}</script>
<script type="module">
import * as T from 'three';
import { GLTFExporter } from 'http://lib/examples/jsm/exporters/GLTFExporter.js';
const R = ${JSON.stringify(mon)};
${SCULPT}
const sculpt = globalThis.sculpt;
// the palette: every colour used, one 8px square each, in a 256px texture
const cols = [], index = new Map();
function toon(c) {
  // a little brighter and more saturated, like painted toys
  const col = new T.Color(c[0] / 255, c[1] / 255, c[2] / 255), hsl = {};
  col.getHSL(hsl);
  col.setHSL(hsl.h, Math.min(1, hsl.s * 1.18 + (hsl.s > 0.08 ? 0.04 : 0)), Math.min(0.92, hsl.l * 1.04 + 0.02));
  return [Math.round(col.r * 255), Math.round(col.g * 255), Math.round(col.b * 255)];
}
function cell(c) {
  const t = toon(c), key = t.join(',');
  if (!index.has(key)) { index.set(key, cols.length); cols.push(t); }
  const i = index.get(key), N = 32;
  return [((i % N) + 0.5) / N, 1 - (Math.floor(i / N) + 0.5) / N];
}
function prim(s) {
  const S = s.s; let g;
  if (s.k === 'box') g = new T.BoxGeometry(S[0], S[1], S[2]);
  else if (s.k === 'ball') { const big = Math.max(S[0], S[1], S[2]); g = new T.IcosahedronGeometry(0.5, big > 0.9 ? 1 : 0); g.scale(S[0], S[1], S[2]); }
  else if (s.k === 'cyl') { const d = (S[0] + S[2]) / 2; g = new T.CylinderGeometry(d / 2, d / 2, S[1], 6); }
  else if (s.k === 'cone') { const d = (S[0] + S[2]) / 2; g = new T.CylinderGeometry(0.02, d / 2, S[1], 5); if ((s.d || 0) < 0) g.rotateX(Math.PI); }
  else if (s.k === 'wedge') {
    // a Roblox WedgePart: full height at the back (+z), sloping down to the front (-z)
    const [X, Y, Z] = [S[0] / 2, S[1] / 2, S[2] / 2];
    const v = [[-X, -Y, -Z], [-X, -Y, Z], [-X, Y, Z], [X, -Y, -Z], [X, -Y, Z], [X, Y, Z]];
    const f = [[0, 1, 2], [3, 5, 4], [0, 4, 1], [0, 3, 4], [1, 5, 2], [1, 4, 5], [0, 5, 3], [0, 2, 5]];
    const pos = []; for (const t of f) for (const i of t) pos.push(...v[i]);
    g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.computeVertexNormals();
    return g;
  }
  else if (s.k === 'gem') { g = new T.OctahedronGeometry(0.5, 0); g.scale(S[0], S[1], S[2]); }
  else if (s.k === 'ring') { const r = S[0] / 2, tube = Math.max(0.03, S[1] / 2); g = new T.TorusGeometry(Math.max(0.05, r - tube), tube, 4, 10); g.rotateX(Math.PI / 2); }
  else return null;
  g = g.toNonIndexed();
  return g;
}
function cfOf(p, q) { return new T.Matrix4().compose(new T.Vector3(p[0], p[1], p[2]), new T.Quaternion(q[0], q[1], q[2], q[3]), new T.Vector3(1, 1, 1)); }
// one rig: a group at the origin with a tiny "_o" marker cube there and one mesh per part
const meshes = {};
function build(name, r) {
  const grp = new T.Group(); grp.name = name;
  const world = {};
  const parts = r.parts;
  for (let guard = 0; guard < 4; guard++) for (const p of parts) {
    if (world[p.name]) continue;
    const parent = p.parent ? world[p.parent] : new T.Matrix4();
    if (!parent) continue;
    world[p.name] = parent.clone().multiply(cfOf(p.pos, p.q));
  }
  const o = new T.Mesh(new T.BoxGeometry(0.1, 0.1, 0.1), null); o.name = '_o'; o.userData.cells = [];
  const out = [{ name: '_o', geo: o.geometry.toNonIndexed(), cells: null, base: [80, 80, 80] }];
  for (const p of parts) {
    const geos = [], glows = [];
    const sc = sculpt(p.shapes);
    if (sc.soft && sc.soft.pos.length) {
      const g = new T.BufferGeometry(), N = sc.soft.pos.length / 3, uvs = new Float32Array(N * 2);
      g.setAttribute('position', new T.BufferAttribute(new Float32Array(sc.soft.pos), 3));
      sc.soft.col.forEach((c, t) => { const uv = cell(c); for (let v = 0; v < 3; v++) { uvs[(t * 3 + v) * 2] = uv[0]; uvs[(t * 3 + v) * 2 + 1] = uv[1]; } });
      g.setAttribute('uv', new T.BufferAttribute(uvs, 2));
      g.applyMatrix4(world[p.name] || new T.Matrix4());
      geos.push(g);
    }
    for (const s of p.shapes) {
      if (!s.g && !sc.hard.includes(s)) continue;
      const g = prim(s); if (!g) continue;
      g.applyMatrix4(cfOf(s.p, s.q));
      g.applyMatrix4(world[p.name] || new T.Matrix4());
      const uv = cell(s.c), n = g.attributes.position.count, a = new Float32Array(n * 2);
      for (let i = 0; i < n; i++) { a[i * 2] = uv[0]; a[i * 2 + 1] = uv[1]; }
      g.setAttribute('uv', new T.BufferAttribute(a, 2));
      for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'uv') g.deleteAttribute(k);
      (s.g ? glows : geos).push(g);
    }
    // glowing bits stay neon parts in the game; here they are only for the preview
    if (glows.length) out.push({ name: '~glow', geo: merge(glows), glow: true });
    if (!geos.length) continue;
    out.push({ name: p.name, geo: merge(geos) });
  }
  return { grp, out };
}
function merge(geos) {
    let n = 0; for (const g of geos) n += g.attributes.position.count;
    const pos = new Float32Array(n * 3), uv = new Float32Array(n * 2); let o2 = 0;
    for (const g of geos) { pos.set(g.attributes.position.array, o2 * 3); uv.set(g.attributes.uv.array, o2 * 2); o2 += g.attributes.position.count; }
    const m = new T.BufferGeometry(); m.setAttribute('position', new T.BufferAttribute(pos, 3)); m.setAttribute('uv', new T.BufferAttribute(uv, 2)); m.computeVertexNormals();
    return m;
}
const built = {};
for (const k in R) built[k] = build(k, R[k]);
// the palette texture
const cv = document.createElement('canvas'); cv.width = cv.height = 256; const cx = cv.getContext('2d');
cx.fillStyle = '#808080'; cx.fillRect(0, 0, 256, 256);
cols.forEach((c, i) => { cx.fillStyle = 'rgb(' + c.join(',') + ')'; cx.fillRect((i % 32) * 8, Math.floor(i / 32) * 8, 8, 8); });
const tex = new T.CanvasTexture(cv); tex.magFilter = T.NearestFilter; tex.minFilter = T.NearestFilter; tex.flipY = true;
const mat = new T.MeshStandardMaterial({ map: tex, roughness: 0.85, metalness: 0, flatShading: true }); mat.name = 'MonsterPalette';
const glowMat = new T.MeshBasicMaterial({ map: tex });
const scene = new T.Scene();
for (const k in built) {
  const { grp, out } = built[k];
  for (const it of out) { const me = new T.Mesh(it.geo, it.glow ? glowMat : mat); me.name = it.name; grp.add(me); }
  scene.add(grp);
}
window.paletteCount = cols.length;
window.counts = Object.fromEntries(Object.entries(built).map(([k, v]) => [k, v.out.filter(o => !o.glow).length]));
// a preview of some of them
window.preview = (names) => {
  // each one in its own tile, framed to fit
  const W = 1500, H = 1000, C = 4, Rw = Math.ceil(names.length / C), tw = W / C, th = H / Rw;
  const rd = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true }); rd.setSize(W, H); rd.setScissorTest(true); document.body.appendChild(rd.domElement);
  names.forEach((n, i) => {
    const sc = new T.Scene(); sc.background = new T.Color(i % 2 ? 0xa9c3d3 : 0x9fbbcc);
    sc.add(new T.HemisphereLight(0xffffff, 0x667788, 0.7)); const dl = new T.DirectionalLight(0xfff4e8, 0.85); dl.position.set(4, 9, 6); sc.add(dl);
    const src = scene.getObjectByName(n); if (!src) return; const c = src.clone(); c.rotation.y = 0.6; sc.add(c);
    c.children.filter(m => m.name === '_o').forEach(m => c.remove(m));
    const box = new T.Box3().setFromObject(c); const sz = box.getSize(new T.Vector3()), ce = box.getCenter(new T.Vector3());
    const g = new T.Mesh(new T.CircleGeometry(Math.max(sz.x, sz.z) * 1.2, 32), new T.MeshLambertMaterial({ color: 0x8a96a2 })); g.rotation.x = -Math.PI / 2; g.position.y = box.min.y; sc.add(g);
    const r = Math.max(sz.x, sz.y, sz.z);
    const cam = new T.PerspectiveCamera(35, tw / th, 0.05, 500); cam.position.set(ce.x, ce.y + r * 0.55, ce.z + r * 1.75); cam.lookAt(ce);
    const x = (i % C) * tw, y = H - (Math.floor(i / C) + 1) * th;
    rd.setViewport(x, y, tw, th); rd.setScissor(x, y, tw, th); rd.render(sc, cam);
  });
  return rd.domElement.toDataURL('image/png');
};
window.exportGlb = () => new Promise(res => { scene.traverse(o => { if (o.name === '~glow') o.visible = false; }); for (const g of scene.children) for (const c of g.children.slice()) if (c.name === '~glow') g.remove(c); res(); }).then(() => new Promise(res => new GLTFExporter().parse(scene, b => {
  let s = ''; const u = new Uint8Array(b); for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768)); res(btoa(s)); }, { binary: true })));
window.ready = true;
</script></body></html>`;
(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-webgl'] });
  const pg = await b.newPage({ viewport: { width: 1500, height: 1000 } });
  pg.on('pageerror', e => console.log('ERR', e.message));
  pg.on('console', m => { if (m.type() === 'error') console.log('console', m.text()); });
  await pg.route('**/*', r => {
    const u = r.request().url();
    if (u.startsWith('http://lib/')) return r.fulfill({ body: fs.readFileSync(path.join(T3, 'three', u.slice('http://lib/'.length))), contentType: 'application/javascript' });
    if (u.startsWith('http://page/')) return r.fulfill({ body: page, contentType: 'text/html' });
    return r.abort();
  });
  await pg.goto('http://page/');
  await pg.waitForFunction('window.ready', null, { timeout: 120000 });
  console.log('palette colours', await pg.evaluate('window.paletteCount'));
  const counts = await pg.evaluate('window.counts');
  console.log('monsters', Object.keys(counts).length, 'meshes', Object.values(counts).reduce((a, b) => a + b, 0));
  if (preview) {
    const names = process.argv[4] ? process.argv[4].split(',') : Object.keys(counts).slice(0, 12);
    const url = await pg.evaluate(n => window.preview(n), names);
    fs.writeFileSync(preview, Buffer.from(url.split(',')[1], 'base64'));
    console.log('preview', preview);
  } else {
    const glb = await pg.evaluate('window.exportGlb()');
    fs.writeFileSync(path.join(ROOT, 'assets/WizardMonsters.glb'), Buffer.from(glb, 'base64'));
    console.log('wrote assets/WizardMonsters.glb', Buffer.from(glb, 'base64').length);
  }
  await b.close();
})();
