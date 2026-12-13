// Shared by export_models.js and export_world.js (spliced into the browser game before them).
// Splits a merged mesh back into the connected pieces it was made of, and fits each piece with the
// simple shape (box, ball, cylinder or cone) that matches it best, turned the way the piece lies:
// a leg, a branch or a tail becomes a cylinder along its own length, not a lump.
window.__fitPieces = function (geo, T) {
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
  // eigenvectors of a symmetric 3x3 matrix (Jacobi), largest first
  function eigen(A) {
    const a = [A[0].slice(), A[1].slice(), A[2].slice()], v = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
    for (let sweep = 0; sweep < 30; sweep++) {
      let p = 0, q = 1, m = Math.abs(a[0][1]);
      if (Math.abs(a[0][2]) > m) { p = 0; q = 2; m = Math.abs(a[0][2]); }
      if (Math.abs(a[1][2]) > m) { p = 1; q = 2; m = Math.abs(a[1][2]); }
      if (m < 1e-12) break;
      const th = 0.5 * Math.atan2(2 * a[p][q], a[q][q] - a[p][p]), c = Math.cos(th), s = Math.sin(th);
      for (let k = 0; k < 3; k++) { const akp = a[k][p], akq = a[k][q]; a[k][p] = c * akp - s * akq; a[k][q] = s * akp + c * akq; }
      for (let k = 0; k < 3; k++) { const apk = a[p][k], aqk = a[q][k]; a[p][k] = c * apk - s * aqk; a[q][k] = s * apk + c * aqk; }
      for (let k = 0; k < 3; k++) { const vkp = v[k][p], vkq = v[k][q]; v[k][p] = c * vkp - s * vkq; v[k][q] = s * vkp + c * vkq; }
    }
    const vals = [a[0][0], a[1][1], a[2][2]];
    return [0, 1, 2].sort((i, j) => vals[j] - vals[i]).map(i => new T.Vector3(v[0][i], v[1][i], v[2][i]).normalize());
  }
  const out = [];
  for (const g of groups.values()) {
    if (g.length < 3) continue;
    // the piece's own corners, once each
    const seen = new Set(), pts = [];
    let cr = 0, cg = 0, cb = 0;
    for (const a of g) {
      const k = Math.round(pos.getX(a) * 1000) + ',' + Math.round(pos.getY(a) * 1000) + ',' + Math.round(pos.getZ(a) * 1000);
      if (col) { cr += col.getX(a); cg += col.getY(a); cb += col.getZ(a); }
      if (seen.has(k)) continue;
      seen.add(k);
      pts.push(new T.Vector3(pos.getX(a), pos.getY(a), pos.getZ(a)));
    }
    const vc = col ? [cr / g.length, cg / g.length, cb / g.length] : null;
    const mean = new T.Vector3();
    pts.forEach(p => mean.add(p));
    mean.divideScalar(pts.length);
    const C = [[0, 0, 0], [0, 0, 0], [0, 0, 0]];
    for (const p of pts) { const d = [p.x - mean.x, p.y - mean.y, p.z - mean.z]; for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) C[i][j] += d[i] * d[j]; }
    let [ax1, ax2, ax3] = eigen(C);
    // nearly round in every direction: keep the piece's own axes (looks tidier for spheres)
    // extents along each axis
    const ext = [ax1, ax2, ax3].map(ax => { let lo = Infinity, hi = -Infinity; for (const p of pts) { const t = p.dot(ax); lo = Math.min(lo, t); hi = Math.max(hi, t); } return [lo, hi]; });
    const len = ext.map(e => Math.max(e[1] - e[0], 0.02));
    const center = ax1.clone().multiplyScalar((ext[0][0] + ext[0][1]) / 2).add(ax2.clone().multiplyScalar((ext[1][0] + ext[1][1]) / 2)).add(ax3.clone().multiplyScalar((ext[2][0] + ext[2][1]) / 2));
    let k = 'ball', d = 0;
    if (pts.length <= 8) k = 'box';
    else if (len[0] > 1.6 * len[1]) {
      // long: a cylinder along its length, or a cone if one end is much narrower
      const lo = ext[0][0] + len[0] * 0.2, hi = ext[0][1] - len[0] * 0.2;
      let rLo = 0, rHi = 0;
      for (const p of pts) {
        const t = p.dot(ax1), rel = p.clone().sub(center), along = rel.dot(ax1), r = rel.sub(ax1.clone().multiplyScalar(along)).length();
        if (t <= lo) rLo = Math.max(rLo, r);
        if (t >= hi) rHi = Math.max(rHi, r);
      }
      if (rHi < rLo * 0.5) { k = 'cone'; d = 1; } else if (rLo < rHi * 0.5) { k = 'cone'; d = -1; } else k = 'cyl';
    }
    // the piece's frame: its length along Y, the other two across
    const y = ax1.clone(), x = ax2.clone(), z = new T.Vector3().crossVectors(x, y);
    const basis = new T.Matrix4().makeBasis(x, y, z).setPosition(center);
    out.push({ k, s: [len[1], len[0], len[2]], d, m: basis, vc });
  }
  return out;
};
