// Sculpts one moving part of a monster into a single low-poly mesh, the way a modeller would:
// its soft shapes (balls, limbs, blocks) are blended into one surface with smooth joins (a
// signed distance field, meshed with surface nets on a coarse grid so it comes out faceted),
// and its hard bits (claws, teeth, horns, spikes, eyes) stay crisp separate pieces.
// sculpt(shapes) -> { soft: { pos: [x,y,z,...], col: [[r,g,b] per triangle] }, hard: [shape...] }
// Shapes are { k, s:[x,y,z], p:[x,y,z], q:[x,y,z,w], c:[r,g,b], g, d, h } in the part's frame.
(function (root) {
  function qinv(q) { return [-q[0], -q[1], -q[2], q[3]]; }
  function qrot(q, v) {
    const [x, y, z, w] = q, [vx, vy, vz] = v;
    const ix = w * vx + y * vz - z * vy, iy = w * vy + z * vx - x * vz, iz = w * vz + x * vy - y * vx, iw = -x * vx - y * vy - z * vz;
    return [ix * w + iw * -x + iy * -z - iz * -y, iy * w + iw * -y + iz * -x - ix * -z, iz * w + iw * -z + ix * -y - iy * -x];
  }
  const len3 = (x, y, z) => Math.sqrt(x * x + y * y + z * z);
  // distance from a point (in the shape's own frame) to the shape
  function sd(s, x, y, z) {
    const S = s.s;
    if (s.k === 'ball') {
      const rx = S[0] / 2, ry = S[1] / 2, rz = S[2] / 2;
      const k0 = len3(x / rx, y / ry, z / rz), k1 = len3(x / (rx * rx), y / (ry * ry), z / (rz * rz));
      return k1 === 0 ? -Math.min(rx, ry, rz) : k0 * (k0 - 1) / k1;
    }
    if (s.k === 'cyl') {
      const r = (S[0] + S[2]) / 4, h = S[1] / 2, rr = Math.min(r, h) * 0.45;
      const dx = Math.sqrt(x * x + z * z) - r + rr, dy = Math.abs(y) - h + rr;
      return Math.min(Math.max(dx, dy), 0) + len3(Math.max(dx, 0), Math.max(dy, 0), 0) - rr;
    }
    if (s.k === 'box') {
      const rr = Math.min(S[0], S[1], S[2]) * 0.14;
      const qx = Math.abs(x) - S[0] / 2 + rr, qy = Math.abs(y) - S[1] / 2 + rr, qz = Math.abs(z) - S[2] / 2 + rr;
      return len3(Math.max(qx, 0), Math.max(qy, 0), Math.max(qz, 0)) + Math.min(Math.max(qx, qy, qz), 0) - rr;
    }
    if (s.k === 'gem') {
      const m = Math.abs(x) / S[0] + Math.abs(y) / S[1] + Math.abs(z) / S[2] - 0.5;
      return m * Math.min(S[0], S[1], S[2]) * 0.577;
    }
    if (s.k === 'ring') {
      const R = S[0] / 2, t = Math.max(0.03, S[1] / 2);
      const qx = Math.sqrt(x * x + z * z) - (R - t);
      return Math.sqrt(qx * qx + y * y) - t;
    }
    if (s.k === 'cone') {
      // a rounded cone along y, its tip at +y (or -y when d < 0)
      const r = (S[0] + S[2]) / 4, h = S[1];
      const yy = (s.d < 0 ? -y : y) + h / 2; // 0 at the base, h at the tip
      const q = Math.sqrt(x * x + z * z), t = Math.max(0, Math.min(1, yy / h));
      const rad = r * (1 - t) + 0.02;
      const dSide = (q - rad) * Math.cos(Math.atan2(r, h));
      return Math.max(dSide, -yy, yy - h);
    }
    return 1e9;
  }
  function smin(a, b, k) {
    const h = Math.max(k - Math.abs(a - b), 0) / k;
    return Math.min(a, b) - h * h * k * 0.25;
  }
  function isHard(s) {
    if (s.h !== undefined) return !!s.h;
    if (s.k === 'cone' || s.k === 'wedge') return true;
    const big = Math.max(s.s[0], s.s[1], s.s[2]);
    return s.k === 'ring' || big < 0.12;
  }

  function sculpt(shapes, opts) {
    opts = opts || {};
    let soft = [], hard = [];
    for (const s of shapes) {
      if (s.g) continue;
      (isHard(s) ? hard : soft).push(s);
    }
    if (!soft.length) return { soft: null, hard };
    {
      const m0 = [1e9, 1e9, 1e9], m1 = [-1e9, -1e9, -1e9];
      for (const s of soft) { const r = Math.max(...s.s) / 2; for (let a = 0; a < 3; a++) { m0[a] = Math.min(m0[a], s.p[a] - r); m1[a] = Math.max(m1[a], s.p[a] + r); } }
      const c0 = Math.max(m1[0] - m0[0], m1[1] - m0[1], m1[2] - m0[2]) / (opts.res || 13);
      const thin = soft.filter(s => Math.min(...s.s) < c0 * (opts.res || 13) / 40 * 1.3);
      soft = soft.filter(s => !thin.includes(s)); hard = hard.concat(thin);
      if (!soft.length) return { soft: null, hard };
    }
    // each soft shape with its inverse frame
    const L = soft.map(s => ({ s, qi: qinv(s.q), p: s.p, minor: Math.min(...s.s) }));
    const minors = L.map(l => l.minor).sort((a, b) => a - b);
    const k = Math.max(0.04, minors[Math.floor(minors.length / 2)] * (opts.blend || 0.22));
    // the box around everything
    const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
    for (const l of L) {
      const r = Math.max(...l.s.s) / 2 + k;
      for (let a = 0; a < 3; a++) { mn[a] = Math.min(mn[a], l.p[a] - r); mx[a] = Math.max(mx[a], l.p[a] + r); }
    }
    const big = Math.max(mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]);
    const main = L.reduce((a, l) => (l.s.s[0] * l.s.s[1] * l.s.s[2] > a.s.s[0] * a.s.s[1] * a.s.s[2] ? l : a), L[0]);
    const cell = Math.max(Math.min(big / (opts.res || 13), main.minor / 2.2), big / 40, 0.02);
    const n = [0, 1, 2].map(a => Math.max(2, Math.ceil((mx[a] - mn[a]) / cell)));
    const NX = n[0] + 1, NY = n[1] + 1, NZ = n[2] + 1;
    const field = new Float32Array(NX * NY * NZ), owner = new Int16Array(NX * NY * NZ);
    const at = (i, j, kk) => i + NX * (j + NY * kk);
    let tie = 0;
    function sample(x, y, z) {
      let d = 1e9, best = 1e9, who = 0;
      for (let i = 0; i < L.length; i++) {
        const l = L[i];
        const v = qrot(l.qi, [x - l.p[0], y - l.p[1], z - l.p[2]]);
        const e = sd(l.s, v[0], v[1], v[2]);
        if (e < best + tie) { best = Math.min(e, best); who = i; }
        d = i === 0 ? e : smin(d, e, k);
      }
      return [d, who];
    }
    for (let kk = 0; kk < NZ; kk++) for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
      const [d, who] = sample(mn[0] + i * cell, mn[1] + j * cell, mn[2] + kk * cell);
      field[at(i, j, kk)] = d; owner[at(i, j, kk)] = who;
    }
    // surface nets: one vertex per cell the surface passes through
    const vid = new Int32Array(n[0] * n[1] * n[2]).fill(-1), verts = [];
    const cat = (i, j, kk) => i + n[0] * (j + n[1] * kk);
    const corners = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0], [0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]];
    const edges = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]];
    for (let kk = 0; kk < n[2]; kk++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++) {
      const v = corners.map(c => field[at(i + c[0], j + c[1], kk + c[2])]);
      let neg = 0; for (const x of v) if (x < 0) neg++;
      if (neg === 0 || neg === 8) continue;
      let sx = 0, sy = 0, sz = 0, cnt = 0;
      for (const [a, b] of edges) {
        if ((v[a] < 0) === (v[b] < 0)) continue;
        const t = v[a] / (v[a] - v[b]), ca = corners[a], cb = corners[b];
        sx += ca[0] + (cb[0] - ca[0]) * t; sy += ca[1] + (cb[1] - ca[1]) * t; sz += ca[2] + (cb[2] - ca[2]) * t; cnt++;
      }
      vid[cat(i, j, kk)] = verts.length;
      verts.push([mn[0] + (i + sx / cnt) * cell, mn[1] + (j + sy / cnt) * cell, mn[2] + (kk + sz / cnt) * cell]);
    }
    for (const P of verts) {
      for (let it = 0; it < 3; it++) {
        const e = cell * 0.2, d0 = sample(P[0], P[1], P[2])[0];
        const gx = (sample(P[0] + e, P[1], P[2])[0] - sample(P[0] - e, P[1], P[2])[0]) / (2 * e);
        const gy = (sample(P[0], P[1] + e, P[2])[0] - sample(P[0], P[1] - e, P[2])[0]) / (2 * e);
        const gz = (sample(P[0], P[1], P[2] + e)[0] - sample(P[0], P[1], P[2] - e)[0]) / (2 * e);
        const g2 = gx * gx + gy * gy + gz * gz;
        if (g2 < 1e-6) break;
        const st = Math.max(-cell * 0.5, Math.min(cell * 0.5, d0 / g2));
        P[0] -= gx * st; P[1] -= gy * st; P[2] -= gz * st;
      }
    }
    tie = cell * 0.08;
    const pos = [], col = [];
    function colourAt(x, y, z) { return L[sample(x, y, z)[1]].s.c; }
    function tri(a, b, c, colour) {
      let A = verts[a], B = verts[b], C = verts[c];
      const ux = B[0] - A[0], uy = B[1] - A[1], uz = B[2] - A[2], vx = C[0] - A[0], vy = C[1] - A[1], vz = C[2] - A[2];
      const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      if (nx * nx + ny * ny + nz * nz < 1e-12) return;
      const m = [(A[0] + B[0] + C[0]) / 3, (A[1] + B[1] + C[1]) / 3, (A[2] + B[2] + C[2]) / 3], e = cell * 0.25;
      const gx = sample(m[0] + e, m[1], m[2])[0] - sample(m[0] - e, m[1], m[2])[0];
      const gy = sample(m[0], m[1] + e, m[2])[0] - sample(m[0], m[1] - e, m[2])[0];
      const gz = sample(m[0], m[1], m[2] + e)[0] - sample(m[0], m[1], m[2] - e)[0];
      if (nx * gx + ny * gy + nz * gz < 0) { const t = B; B = C; C = t; }
      pos.push(...A, ...B, ...C);
      col.push(colour || colourAt(m[0], m[1], m[2]));
    }
    function quad(a, b, c, d, flip) {
      if (a < 0 || b < 0 || c < 0 || d < 0) return;
      // one colour for the whole quad, so colour edges come out as clean steps
      const P = [a, b, c, d].map(i => verts[i]), cc = colourAt((P[0][0] + P[1][0] + P[2][0] + P[3][0]) / 4, (P[0][1] + P[1][1] + P[2][1] + P[3][1]) / 4, (P[0][2] + P[1][2] + P[2][2] + P[3][2]) / 4);
      if (flip) { tri(a, c, b, cc); tri(a, d, c, cc); } else { tri(a, b, c, cc); tri(a, c, d, cc); }
    }
    // each grid edge the surface crosses makes a quad of the four cells around it
    for (let kk = 0; kk < NZ; kk++) for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
      const f0 = field[at(i, j, kk)] < 0;
      if (i < n[0] && j > 0 && kk > 0) {
        const f1 = field[at(i + 1, j, kk)] < 0;
        if (f0 !== f1) {
          const c = (jj, k2) => (jj < 0 || k2 < 0 || jj >= n[1] || k2 >= n[2]) ? -1 : vid[cat(i, jj, k2)];
          quad(c(j - 1, kk - 1), c(j, kk - 1), c(j, kk), c(j - 1, kk), f1);
        }
      }
      if (j < n[1] && i > 0 && kk > 0) {
        const f1 = field[at(i, j + 1, kk)] < 0;
        if (f0 !== f1) {
          const c = (ii, k2) => (ii < 0 || k2 < 0 || ii >= n[0] || k2 >= n[2]) ? -1 : vid[cat(ii, j, k2)];
          quad(c(i - 1, kk - 1), c(i - 1, kk), c(i, kk), c(i, kk - 1), f1);
        }
      }
      if (kk < n[2] && i > 0 && j > 0) {
        const f1 = field[at(i, j, kk + 1)] < 0;
        if (f0 !== f1) {
          const c = (ii, jj) => (ii < 0 || jj < 0 || ii >= n[0] || jj >= n[1]) ? -1 : vid[cat(ii, jj, kk)];
          quad(c(i - 1, j - 1), c(i, j - 1), c(i, j), c(i - 1, j), f1);
        }
      }
    }
    return { soft: { pos, col }, hard };
  }
  if (typeof module !== 'undefined') module.exports = sculpt; else root.sculpt = sculpt;
})(typeof globalThis !== "undefined" ? globalThis : this);
