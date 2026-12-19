// New monster designs in a chunky, toy-like low-poly style: big heads and eyes, thick limbs, paws
// with claws, horns, spikes, two-tone bellies. Each design is a rig (parts on joints, named the
// way client/Modules/MonsterRig animates them: root, head, legL/legR/armL/armR, legsN, armsN, tailN,
// segsN, W0/W1, orbsN...) whose parts are lists of simple shapes; make_monster_meshes.js turns each
// part into one faceted mesh. Forward is +Z, the ground is y = 0, sizes are in studs.
module.exports = function (T) {
  const D2R = Math.PI / 180;
  const q = (x, y, z) => { const o = new T.Quaternion().setFromEuler(new T.Euler(x * D2R, y * D2R, z * D2R, 'YXZ')); return [o.x, o.y, o.z, o.w]; };
  const mix = (a, b, t) => a.map((v, i) => Math.round(v + (b[i] - v) * t));
  const light = (c, t) => mix(c, [255, 255, 255], t);
  const dark = (c, t) => mix(c, [0, 0, 0], t);
  const IVORY = [246, 236, 214], WHITE = [250, 250, 246], INK = [34, 28, 40];

  function Rig(base) {
    const parts = [], by = {};
    const R = {
      base, parts,
      part(name, parent, pos, rot) { const p = { name, parent: parent || null, pos, q: rot ? q(...rot) : [0, 0, 0, 1], side: pos[0] < -0.01 ? -1 : pos[0] > 0.01 ? 1 : 0, shapes: [] }; parts.push(p); by[name] = p; return p; },
      add(name, k, s, p, c, o) { o = o || {}; by[name].shapes.push({ k, s, p, q: o.qq || (o.r ? q(...o.r) : [0, 0, 0, 1]), c, g: o.g ? 1 : 0, d: o.d === undefined ? 1 : o.d, h: o.h ? 1 : 0 }); },
      by,
    };
    return R;
  }

  // ── pieces ──
  // two big cartoon eyes on a head part, looking along +Z (or `dir`)
  // eyes: small fierce glossy ones under a heavy brow (the brow is sculpted into the head), or big
  // round cute ones (o.cute) for slimes and wisps; o.glow makes them glowing slits instead
  function eyes(R, part, x, y, z, size, pupil, o) {
    o = o || {};
    for (const sx of [-1, 1]) {
      const px = sx * x;
      if (o.cute) {
        if (o.glow) { R.add(part, 'ball', [size, size * (o.tall || 1), size * 0.7], [px, y, z], o.glow, { g: 1 }); continue; }
        R.add(part, 'ball', [size, size * (o.tall || 1.1), size * 0.8], [px, y, z], WHITE, { h: 1 });
        R.add(part, 'ball', [size * 0.6, size * 0.68, size * 0.5], [px + sx * size * 0.04, y - size * 0.04, z + size * 0.3], pupil || INK, { h: 1 });
        R.add(part, 'ball', [size * 0.2, size * 0.2, size * 0.15], [px + sx * size * 0.12, y + size * 0.16, z + size * 0.5], WHITE, { h: 1 });
        continue;
      }
      const e = size * 1.05;
      if (o.mask) R.add(part, 'ball', [e * 1.9, e * 1.25, e * 0.9], [px + sx * e * 0.1, y, z - e * 0.25], o.mask);
      if (o.glow) R.add(part, 'ball', [e * 1.05, e * 0.45, e * 0.5], [px, y, z + e * 0.3], o.glow, { g: 1, r: [0, 0, sx * 14] });
      else {
        R.add(part, 'ball', [e, e * 0.66, e * 0.45], [px, y, z + e * 0.02], pupil || INK, { h: 1, r: [0, 0, sx * 12] });
        R.add(part, 'ball', [e * 0.26, e * 0.26, e * 0.16], [px + sx * e * 0.18, y + e * 0.12, z + e * 0.22], WHITE, { h: 1 });
      }
      // the brow: a ridge of the head's own colour, lower at the inner end
      if (o.skin) R.add(part, 'ball', [e * 1.45, e * 0.5, e * 0.85], [px - sx * e * 0.05, y + e * 0.42, z - e * 0.08], o.skin, { r: [0, 0, -sx * 20] });
    }
  }
  // a limb piece from point A to point B (a cylinder, or a cone tapering towards B)
  function seg(R, part, A, B, w, c, o) {
    const d = new T.Vector3(B[0] - A[0], B[1] - A[1], B[2] - A[2]), len = d.length();
    const qq = new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), d.normalize());
    R.add(part, (o && o.cone) ? 'cone' : 'cyl', [w, len, w], [(A[0] + B[0]) / 2, (A[1] + B[1]) / 2, (A[2] + B[2]) / 2], c, Object.assign({ qq: [qq.x, qq.y, qq.z, qq.w] }, o || {}));
  }
  // a flat triangle a-b-c as two Roblox wedges (the classic two-wedge triangle), t thick
  function tri(R, part, A, B, Cc, t, c) {
    let a = new T.Vector3(...A), b = new T.Vector3(...B), cc = new T.Vector3(...Cc);
    const d2 = (u, v) => u.distanceToSquared(v);
    const ab0 = d2(a, b), ac0 = d2(a, cc), bc0 = d2(b, cc);
    if (ab0 > ac0 && ab0 > bc0) [a, cc] = [cc, a];
    else if (ac0 > bc0 && ac0 > ab0) [a, b] = [b, a];
    const ab = b.clone().sub(a), ac = cc.clone().sub(a), bc = cc.clone().sub(b);
    const right = ac.clone().cross(ab).normalize(), up = bc.clone().cross(right).normalize(), back = bc.clone().normalize();
    const h = Math.abs(ab.dot(up));
    if (h < 1e-4) return;
    const put = (pos, rt, bk, depth) => {
      const m = new T.Matrix4().makeBasis(rt, up, bk), qq = new T.Quaternion().setFromRotationMatrix(m);
      R.add(part, 'wedge', [t, h, Math.abs(depth)], [pos.x, pos.y, pos.z], c, { h: 1, qq: [qq.x, qq.y, qq.z, qq.w] });
    };
    put(a.clone().add(b).multiplyScalar(0.5), right, back, ab.dot(back));
    put(a.clone().add(cc).multiplyScalar(0.5), right.clone().negate(), back.clone().negate(), ac.dot(back));
  }
  function claws(R, part, x, y, z, w, n, c, size) {
    for (let i = 0; i < n; i++) {
      const cx = x + (n === 1 ? 0 : (i / (n - 1) - 0.5) * w);
      R.add(part, 'cone', [size, size * 1.7, size], [cx, y, z], c || IVORY, { r: [80, 0, 0] });
    }
  }
  function horns(R, part, x, y, z, len, c, curl, spread) {
    for (const sx of [-1, 1]) {
      R.add(part, 'cone', [len * 0.42, len, len * 0.42], [sx * x, y + len * 0.35, z], c, { r: [-(curl || 25), 0, -sx * (spread || 20)] });
    }
  }
  function spikes(R, part, n, y0, z0, z1, h, c, w) {
    for (let i = 0; i < n; i++) {
      const t = n === 1 ? 0.5 : i / (n - 1), z = z0 + (z1 - z0) * t, hh = h * (0.7 + 0.5 * Math.sin(t * Math.PI));
      R.add(part, 'cone', [w || hh * 0.6, hh, (w || hh * 0.6) * 0.6], [0, y0 + hh * 0.35 - Math.pow(Math.abs(t - 0.5) * 2, 2) * h * 0.4, z], c, { r: [-22, 0, 0] });
    }
  }

  // ── four-legged beasts (wolves, hounds, panthers, bears, gators, lizards, griffins) ──
  // body types: proportions a design starts from (its own settings win)
  const KIND = {
    wolf: { leg: 0.44, bulk: 0.82, head: 0.38, snout: 0.78, ears: 'pointy', tail: 3, tailLen: 0.6, tailThick: 1.7, bushy: true },
    cat: { leg: 0.42, bulk: 0.78, head: 0.34, snout: 0.3, ears: 'pointy', tail: 4, tailLen: 1.0, tailThick: 0.7, tailUp: 25 },
    lizard: { leg: 0.24, splay: 0.58, bulk: 0.88, wide: 1.2, head: 0.36, snout: 1.0, ears: null, tail: 4, tailLen: 1.05, tailThick: 1.5, tailUp: 4, point: true, legThick: 1.1 },
    bear: {},
  };
  function quad(o) {
    o = Object.assign({}, KIND[o.kind || 'bear'], o);
    const R = Rig(o.base || 'wolf');
    const H = o.height || 4, L = o.len || 5, bulk = o.bulk || 1, legH = H * (o.leg || 0.36), bodyH = H * 0.42 * bulk, bodyW = H * 0.42 * bulk * (o.wide || 1);
    const c = o.c, belly = o.belly || light(c, 0.55), acc = o.acc || dark(c, 0.35);
    const by = legH + bodyH * 0.42;
    R.part('root', null, [0, 0, 0]);
    R.add('root', 'ball', [bodyW, bodyH, L * 0.62], [0, by, -L * 0.05], c);
    R.add('root', 'ball', [bodyW * 1.22, bodyH * 1.18, L * 0.42], [0, by + bodyH * 0.08, L * 0.17], c);
    if (o.back !== false) R.add('root', 'ball', [bodyW * 0.82, bodyH * 0.6, L * 0.72], [0, by + bodyH * 0.3, -L * 0.04], o.back || mix(c, acc, 0.55));
    R.add('root', 'ball', [bodyW * 0.85, bodyH * 0.62, L * 0.52], [0, by - bodyH * 0.22, L * 0.08], belly);
    if (o.mane) for (let i = 0; i < 7; i++) { const a = (i / 6 - 0.5) * 200 * D2R; R.add('root', 'cone', [bodyH * 0.32, bodyH * 0.55, bodyH * 0.25], [Math.sin(a) * bodyW * 0.5, by + bodyH * 0.25 + Math.cos(a) * bodyH * 0.35, L * 0.25], o.mane, { r: [-30, 0, -Math.sin(a) * 60] }); }
    if (o.spikes) spikes(R, 'root', o.spikes, by + bodyH * 0.45, L * 0.2, -L * 0.3, bodyH * 0.45, o.spikeC || acc);
    if (o.shell) { R.add('root', 'ball', [bodyW * 1.35, bodyH * 0.95, L * 0.75], [0, by + bodyH * 0.25, -L * 0.03], o.shell); R.add('root', 'ball', [bodyW * 0.9, bodyH * 0.35, L * 0.4], [0, by + bodyH * 0.68, -L * 0.03], light(o.shell, 0.25)); }
    // the head
    const hs = H * (o.head || 0.42), hz = L * 0.44, hy = by + bodyH * (o.headUp || 0.35);
    R.part('head', 'root', [0, hy, hz]);
    R.add('head', 'ball', [hs * 1.05, hs * 0.92, hs], [0, hs * 0.1, hs * 0.2], c);
    if (!o.beak && o.cheek !== false && !(o.snout > 0.7)) for (const sx of [-1, 1]) R.add('head', 'ball', [hs * 0.42, hs * 0.42, hs * 0.5], [sx * hs * 0.36, -hs * 0.12, hs * 0.22], o.cheek || belly);
    const sn = o.snout === undefined ? 0.55 : o.snout;
    if (o.beak) {
      R.add('head', 'cone', [hs * 0.38, hs * 0.65, hs * 0.38], [0, hs * 0.0, hs * 0.75], o.beak, { r: [90, 0, 0] });
    } else if (sn > 0) {
      R.add('head', 'ball', [hs * 0.62, hs * 0.45, hs * sn * 1.3], [0, -hs * 0.1, hs * (0.5 + sn * 0.45)], belly);
      R.add('head', 'ball', [hs * 0.22, hs * 0.16, hs * 0.16], [0, hs * 0.08, hs * (0.55 + sn * 1.05)], INK);
      R.add('head', 'box', [hs * 0.56, hs * 0.05, hs * sn * 0.9], [0, -hs * 0.27, hs * (0.48 + sn * 0.5)], dark(c, 0.6), { h: 1 });
      if (o.fangs !== false) {
        for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.11, hs * 0.24, hs * 0.11], [sx * hs * 0.17, -hs * 0.33, hs * (0.55 + sn * 0.75)], IVORY, { d: -1 });
        for (let i = 0; i < 4; i++) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.06, hs * 0.1, hs * 0.06], [sx * hs * 0.25, -hs * 0.3, hs * (0.45 + sn * 0.12 * i)], IVORY, { d: -1 });
      }
    }
    eyes(R, 'head', hs * 0.28, hs * 0.22, hs * 0.56, hs * (o.eye || 0.36), o.pupil, { skin: c, mask: o.mask, glow: o.glowEyes });
    if (o.ears === 'pointy') for (const sx of [-1, 1]) {
      R.add('head', 'cone', [hs * 0.34, hs * 0.55, hs * 0.2], [sx * hs * 0.32, hs * 0.62, hs * 0.02], o.earC || mix(c, acc, 0.4), { r: [-10, 0, -sx * 18] });
      R.add('head', 'cone', [hs * 0.2, hs * 0.38, hs * 0.08], [sx * hs * 0.31, hs * 0.58, hs * 0.1], o.earIn || mix(belly, [240, 150, 160], 0.4), { r: [-10, 0, -sx * 18] });
    }
    if (o.ears === 'round') for (const sx of [-1, 1]) R.add('head', 'ball', [hs * 0.32, hs * 0.32, hs * 0.14], [sx * hs * 0.38, hs * 0.52, 0], acc);
    if (o.horns) horns(R, 'head', hs * 0.28, hs * 0.48, -hs * 0.05, hs * o.horns, o.hornC || IVORY, 35, 22);
    if (o.crest) spikes(R, 'head', 3, hs * 0.5, hs * 0.3, -hs * 0.3, hs * 0.45, o.crest);
    // legs: legL/legR in front, armL/armR behind (as the game's own beasts)
    const lt = H * 0.16 * (o.legThick || 1) * bulk;
    for (const [name, sx, z] of [['legL', -1, L * 0.26], ['legR', 1, L * 0.26], ['armL', -1, -L * 0.28], ['armR', 1, -L * 0.28]]) {
      const x = sx * bodyW * (o.splay || 0.34);
      const top = by - bodyH * 0.1;
      R.part(name, 'root', [x, top, z]);
      const f = name.startsWith('leg') ? 1.15 : 0.95, w = lt * f, paw = o.paw || o.sock || acc;
      R.add(name, 'ball', [w * 1.7, w * 2.0, w * 1.8], [0, -w * 0.3, 0], c);
      R.add(name, 'ball', [w * 1.35, top * 0.66, w * 1.4], [0, -top * 0.33, -w * 0.05], c);
      R.add(name, 'ball', [w * 1.02, top * 0.52, w * 1.05], [0, -top * 0.68, w * 0.04], o.sock || mix(c, paw, 0.45));
      R.add(name, 'ball', [w * 1.5, w * 0.8, w * 1.75], [0, -top + w * 0.34, w * 0.25], paw);
      claws(R, name, 0, -top + w * 0.24, w * 1.05, w * 0.85, 3, o.clawC, w * 0.32);
    }
    // the tail
    const tn = o.tail === undefined ? 3 : o.tail;
    let prev = 'root', tz = -L * 0.36, ty = by + bodyH * 0.1, tl = (o.tailLen || 0.5) * L / Math.max(1, tn), tw = bodyH * 0.35 * (o.tailThick || 1);
    for (let i = 0; i < tn; i++) {
      const name = 'tail' + i;
      const up = o.tailUp === undefined ? 12 : o.tailUp;
      R.part(name, prev, i === 0 ? [0, ty, tz] : [0, 0, -tl], [i === 0 ? -up : -up * 0.35, 0, 0]);
      const t = i / Math.max(1, tn - 1), w = o.bushy ? tw * (0.75 + 0.5 * Math.sin((t * 0.8 + 0.2) * Math.PI)) : tw * (1 - i / (tn + 0.6));
      const tip = i === tn - 1;
      R.add(name, 'ball', [w, w * 0.95, tl * 1.55], [0, 0, -tl / 2], tip && o.tailTip ? o.tailTip : (o.bushy && tip ? light(c, 0.4) : c));
      if (tip && o.point) R.add(name, 'cone', [w * 0.6, tl * 0.9, w * 0.5], [0, 0, -tl * 1.2], c, { r: [-90, 0, 0] });
      if (o.tailSpikes) R.add(name, 'cone', [w * 0.6, w * 0.9, w * 0.4], [0, w * 0.55, -tl / 2], o.spikeC || acc, { r: [-25, 0, 0] });
      prev = name;
    }
    if (o.wings) wings(R, 'root', bodyW * 0.45, by + bodyH * 0.35, L * 0.12, H * 1.25, o.wings, o.batWings, o.wingTip);
    return R;
  }

  function wings(R, parent, x, y, z, span, c, bat, tip) {
    for (const [name, sx] of [['W0', -1], ['W1', 1]]) {
      R.part(name, parent, [sx * x, y, z]);
      // the wing is laid out flat, then tilted up from the shoulder (a dihedral) so it reads in 3D
      const Wq = new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 0, 1), sx * (bat ? 26 : 32) * D2R).multiply(new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 1, 0), sx * (bat ? 6 : 14) * D2R));
      const P = (v) => { const r = new T.Vector3(v[0], v[1], v[2]).applyQuaternion(Wq); return [r.x, r.y, r.z]; };
      const L = (t, A, B) => A.map((v, i) => v + (B[i] - v) * t);
      // a flat leaf/plate from A to B (wing-local), lying in the wing's plane
      // hand: the outer part of a feathered wing droops down from the wrist (a gull wing), so the
      // wing is never one flat sheet seen edge-on
      let pivot = null, Hq = new T.Quaternion();
      const plate = (A, B, w, t, col, soft, hand) => {
        const a = new T.Vector3(...A), b = new T.Vector3(...B), d = b.clone().sub(a), len = d.length();
        const hq = hand ? Hq : new T.Quaternion();
        const qq = Wq.clone().multiply(hq).multiply(new T.Quaternion().setFromUnitVectors(new T.Vector3(1, 0, 0), d.normalize()));
        let m0 = a.add(b).multiplyScalar(0.5);
        if (hand) m0 = m0.sub(pivot).applyQuaternion(Hq).add(pivot);
        const m = m0.applyQuaternion(Wq);
        R.add(name, 'ball', [len * 1.08, t, w], [m.x, m.y, m.z], col, { h: soft ? 0 : 1, qq: [qq.x, qq.y, qq.z, qq.w] });
      };
      const X = (v) => [sx * v[0] * span, v[1] * span, v[2] * span];
      if (bat) {
        // leathery: a bony arm up to the wrist, four long fingers, skin panels stretched between them
        const bone = mix(dark(c, 0.3), [235, 205, 150], 0.3), skin = c, skin2 = light(c, 0.14);
        const E = X([0.2, 0.12, -0.03]), Wr = X([0.4, 0.24, 0.0]);
        const tips = [X([0.74, 0.14, -0.12]), X([0.68, 0.0, -0.34]), X([0.52, -0.06, -0.48]), X([0.32, -0.06, -0.5])];
        const B0 = X([0.06, -0.06, -0.34]);
        R.add(name, 'ball', [span * 0.15, span * 0.15, span * 0.15], [0, 0, 0], skin);
        seg(R, name, P([0, 0, 0]), P(E), span * 0.065, bone, { h: 1 });
        seg(R, name, P(E), P(Wr), span * 0.05, bone, { h: 1 });
        for (const j of [E, Wr]) R.add(name, 'ball', [span * 0.085, span * 0.085, span * 0.085], P(j), bone, { h: 1 });
        R.add(name, 'cone', [span * 0.06, span * 0.15, span * 0.06], P(L(1, Wr, X([0.42, 0.33, 0.04]))), IVORY, { h: 1, r: [0, 0, -sx * 20] });
        for (const t of tips) { seg(R, name, P(Wr), P(t), span * 0.026, bone, { h: 1 }); R.add(name, 'cone', [span * 0.04, span * 0.08, span * 0.04], P(t), IVORY, { h: 1, r: [-90, 0, 0] }); }
        // skin: a fan of triangles between neighbouring fingers, notched in at the trailing edge
        const edges = [tips[0], tips[1], tips[2], tips[3], B0], th = span * 0.02;
        for (let i = 0; i < 4; i++) {
          const a = edges[i], b2 = edges[i + 1], notch = L(0.16, L(0.5, a, b2), Wr), col = i % 2 ? skin2 : skin;
          tri(R, name, P(Wr), P(a), P(notch), th, col);
          tri(R, name, P(Wr), P(notch), P(b2), th, col);
        }
        // the inner skin back to the body
        tri(R, name, P([0, 0, 0]), P(E), P(Wr), th, skin2);
        tri(R, name, P([0, 0, 0]), P(Wr), P(B0), th, skin2);
      } else {
        // feathered: a soft arm along the leading edge, rows of coverts on top, secondaries hanging
        // back from the forearm and long primaries fanning out from the hand, with darker tips
        const tipC = tip || dark(c, 0.3), mid = dark(c, 0.08), cov = light(c, 0.3);
        const S0 = [0, 0, 0], E = X([0.26, 0.05, 0.02]), Wr = X([0.5, 0.09, -0.01]), Hd = X([0.66, 0.08, -0.06]);
        pivot = new T.Vector3(...Wr); Hq = new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 0, 1), -sx * 28 * D2R);
        plate(S0, E, span * 0.17, span * 0.12, c, true);
        plate(E, Wr, span * 0.14, span * 0.1, c, true);
        plate(Wr, Hd, span * 0.11, span * 0.08, c, true, true);
        // primaries: fan from the hand, the outermost nearly in line with the arm
        for (let i = 0; i < 5; i++) {
          const base = L(i / 5, Hd, Wr), ang = (62 - i * 10) * D2R, len = span * (0.5 - i * 0.03);
          const end = [base[0] + sx * Math.sin(ang) * len, base[1] - span * 0.01 * i, base[2] - Math.cos(ang) * len];
          const yb = span * (0.004 * i);
          plate([base[0], base[1] - yb, base[2]], [end[0], end[1] - yb, end[2]], span * 0.1, span * 0.026, i % 2 ? mid : c, false, true);
          plate([L(0.62, base, end)[0], end[1] - yb + span * 0.008, L(0.62, base, end)[2]], [end[0], end[1] - yb + span * 0.008, end[2]], span * 0.085, span * 0.026, tipC, false, true);
        }
        // secondaries: along the forearm and upper arm, sweeping back
        for (let i = 0; i < 6; i++) {
          const base = L(i / 5.5, Wr, S0), ang = (14 - i * 3) * D2R, len = span * (0.44 - i * 0.03);
          const end = [base[0] + sx * Math.sin(ang) * len, base[1] - span * 0.03, base[2] - Math.cos(ang) * len];
          const yb = span * 0.006 * (i % 2);
          plate([base[0], base[1] - yb, base[2]], [end[0], end[1] - yb, end[2]], span * 0.14, span * 0.026, i % 2 ? mid : c);
          plate([L(0.7, base, end)[0], end[1] - yb + span * 0.008, L(0.7, base, end)[2]], [end[0], end[1] - yb + span * 0.008, end[2]], span * 0.1, span * 0.026, tipC);
        }
        // two rows of coverts over the top
        for (let row = 0; row < 2; row++) for (let i = 0; i < 5; i++) {
          const base = L(i / 4.5, Wr, S0), len = span * (row ? 0.16 : 0.26);
          const end = [base[0] + sx * span * 0.03, base[1] + span * (0.035 + row * 0.02), base[2] - len];
          plate([base[0], base[1] + span * (0.04 + row * 0.02), base[2] + span * 0.02], end, span * 0.15, span * 0.03, row ? cov : light(c, 0.15));
        }
      }
    }
  }

  // a box (or other shape) from A to B, its width w across and d deep; X stays sideways when A-B
  // lies in the YZ plane, so a blade's flat faces stay to the sides
  function rod(R, part, A, B, w, d, c, o) {
    const v = new T.Vector3(B[0] - A[0], B[1] - A[1], B[2] - A[2]), len = v.length();
    const qq = new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), v.normalize());
    R.add(part, (o && o.k) || 'box', [w, len, d], [(A[0] + B[0]) / 2, (A[1] + B[1]) / 2, (A[2] + B[2]) / 2], c, Object.assign({}, o || {}, { qq: [qq.x, qq.y, qq.z, qq.w] }));
  }
  const at = (P, D, t) => [P[0] + D[0] * t, P[1] + D[1] * t, P[2] + D[2] * t];
  // a cloth panel hanging between four corners (two triangles), with a ragged hem if asked
  function cloth(R, part, tl, tr, br, bl, t, c, rag) {
    tri(R, part, tl, tr, br, t, c); tri(R, part, tl, br, bl, t, c);
    if (rag) for (let i = 0; i < rag; i++) {
      const f0 = i / rag, f1 = (i + 1) / rag, lerp = f => [bl[0] + (br[0] - bl[0]) * f, bl[1] + (br[1] - bl[1]) * f, bl[2] + (br[2] - bl[2]) * f];
      const p0 = lerp(f0), p1 = lerp(f1), m = lerp((f0 + f1) / 2), drop = Math.abs(tl[1] - bl[1]) * (0.12 + 0.1 * ((i * 7) % 3) / 2);
      tri(R, part, p0, p1, [m[0], m[1] - drop, m[2] - drop * 0.15], t, c);
    }
  }

  // ── two-legged brutes (ogres, knights, skeletons, goblins, mummies, treants, kings) ──
  // a real figure: hips, belt, waist and a broad chest, a neck, shoulders with pauldrons, arms in
  // upper arm, elbow, forearm, bracer and fist, legs in thigh, knee, boot and toe; then clothes
  // (tabard, loincloth, cape, hood), regalia (crowns, spiked pauldrons) and a weapon held ready
  function biped(o) {
    const R = Rig(o.base || 'golem');
    const H = o.height || 7, bulk = o.bulk || 1, legH = H * (o.leg || 0.3), tw = H * 0.4 * bulk, th = H * 0.42, td = H * 0.27 * bulk;
    const c = o.c, skin = o.skin || c, belly = o.belly || light(c, 0.45), acc = o.acc || dark(c, 0.35);
    const block = o.blocky, B = block ? 'box' : 'ball', gold = o.trim || [232, 192, 92];
    const legC = o.legC || acc, boots = o.foot || dark(legC, 0.28), leather = o.belt || dark(acc, 0.15);
    const hipY = legH, ty = legH + th * 0.5, chestY = legH + th * 0.7, shY = legH + th * 0.9;
    const plain = !o.cap && !o.canopy;
    R.part('root', null, [0, 0, 0]);
    // the trunk: hips, waist, chest
    R.add('root', 'ball', [tw * 0.8, th * 0.32, td * 0.92], [0, hipY + th * 0.1, -td * 0.02], legC);
    R.add('root', B, [tw * 0.78, th * 0.52, td * 0.86], [0, hipY + th * 0.36, 0], c);
    R.add('root', B, [tw * 1.08, th * 0.56, td * 0.98], [0, chestY, -td * 0.03], c, { r: [8, 0, 0] });
    if (o.armour) {
      R.add('root', B, [tw * 1.13, th * 0.58, td * 1.07], [0, chestY + th * 0.02, 0], o.armour, { r: [8, 0, 0] });
      R.add('root', 'box', [tw * 0.08, th * 0.42, td * 0.1], [0, chestY, td * 0.53], light(o.armour, 0.2), { r: [8, 0, 0] });
      R.add('root', 'cyl', [tw * 0.92, th * 0.12, td * 1.0], [0, hipY + th * 0.3, 0], dark(o.armour, 0.3));
    } else if (!o.ribs && !o.wraps) {
      R.add('root', 'ball', [tw * 0.5, th * 0.34, td * 0.3], [0, hipY + th * 0.36, td * 0.33], belly);
    }
    if (o.ribs) {
      R.add('root', 'cyl', [tw * 0.16, th * 0.7, tw * 0.16], [0, hipY + th * 0.4, -td * 0.2], o.ribs);
      // ribs: curved slats either side of the breastbone, shorter towards the belly
      R.add('root', 'box', [tw * 0.1, th * 0.5, td * 0.08], [0, chestY - th * 0.05, td * 0.48], o.ribs, { h: 1 });
      for (let i = 0; i < 4; i++) for (const sx of [-1, 1]) R.add('root', 'box', [tw * (0.5 - i * 0.06), th * 0.06, td * 0.12], [sx * tw * 0.26, chestY + th * (0.14 - i * 0.12), td * 0.42], o.ribs, { h: 1, r: [0, -sx * 28, sx * 12] });
    }
    if (o.wraps) for (let i = 0; i < 5; i++) R.add('root', 'ring', [tw * (i < 3 ? 1.1 : 0.84), th * 0.09, td * (i < 3 ? 1.05 : 0.9)], [0, hipY + th * (0.82 - i * 0.16), 0], i % 2 ? o.wraps : dark(o.wraps, 0.12), { h: 1, r: [0, 0, (i % 2 ? 7 : -6)] });
    // the belt and its buckle
    if (!o.ribs) {
      R.add('root', 'cyl', [tw * 0.86, th * 0.1, td * 0.96], [0, hipY + th * 0.18, 0], leather);
      R.add('root', 'box', [tw * 0.18, th * 0.12, td * 0.08], [0, hipY + th * 0.18, td * 0.48], gold);
      if (o.pouch) R.add('root', 'box', [tw * 0.2, th * 0.16, td * 0.2], [tw * 0.36, hipY + th * 0.12, td * 0.26], o.pouch, { r: [0, 30, 0] });
    }
    if (o.collar) R.add('root', 'ring', [tw * 0.8, th * 0.1, td * 0.95], [0, shY - th * 0.02, td * 0.05], o.collar, { r: [10, 0, 0] });
    if (o.moss) for (const [x, y, z, s] of [[-0.3, 0.86, 0.1, 0.35], [0.25, 0.9, -0.1, 0.3], [0.1, 0.8, 0.3, 0.22]]) R.add('root', 'ball', [tw * s, th * 0.12, td * s], [tw * x, hipY + th * y, td * z], o.moss);
    if (o.cracks) for (const [x, y, r] of [[-0.18, 0.55, 25], [0.2, 0.4, -30], [0.02, 0.72, 70]]) R.add('root', 'box', [tw * 0.05, th * 0.3, td * 0.05], [tw * x, hipY + th * y, td * 0.5], o.cracks, { r: [0, 0, r], g: true });
    if (o.heart) { R.add('root', 'gem', [tw * 0.26, th * 0.3, td * 0.2], [0, chestY, td * 0.5], o.heart, { g: true }); }
    if (o.fins) for (let i = 0; i < 4; i++) R.add('root', 'ball', [tw * 0.08, th * (0.55 - i * 0.08), td * 0.4], [0, shY - th * i * 0.18, -td * (0.42 + i * 0.05)], o.fins, { h: 1, r: [-25, 0, 0] });
    if (o.backSpikes) spikes(R, 'root', 4, shY - th * 0.1, -td * 0.2, -td * 0.55, th * 0.45, o.spikeC || acc);
    // the hunch of the shoulders, the neck
    if (plain) R.add('root', B, [tw * 0.74, th * 0.34, td * 0.74], [0, shY - th * 0.04, -td * 0.12], o.armour || c);
    R.add('root', 'cyl', [tw * 0.3, th * 0.22, tw * 0.3], [0, shY + th * 0.04, td * 0.08], skin);
    // ── the head ──
    const hs = H * (o.head || 0.25);
    R.part('head', 'root', [0, shY + th * (o.cap || o.canopy ? 0.06 : 0.02), td * 0.2]);
    if (o.cap) {
      R.add('head', 'ball', [hs * 0.8, hs * 0.75, hs * 0.75], [0, hs * 0.3, 0], belly);
      R.add('head', 'ball', [hs * 2.1, hs * 0.85, hs * 2.1], [0, hs * 0.85, 0], o.cap);
      R.add('head', 'ball', [hs * 1.7, hs * 0.3, hs * 1.7], [0, hs * 0.5, 0], o.gills || light(o.cap, 0.55));
      for (const [x, z, s] of [[0.45, 0.3, 1], [-0.5, 0.1, 0.8], [0.1, -0.55, 1.1], [-0.15, 0.6, 0.7], [0.65, -0.3, 0.6], [-0.55, -0.45, 0.8]]) R.add('head', 'ball', [hs * 0.3 * s, hs * 0.14, hs * 0.3 * s], [x * hs, hs * 1.2, z * hs], o.spots || WHITE, { g: !!o.spots });
    } else if (o.canopy) {
      R.add('head', 'ball', [hs * 0.9, hs * 0.95, hs * 0.85], [0, hs * 0.45, 0], c);
      for (const [x, y, z, s] of [[0, 1.4, 0, 1.5], [-0.75, 1.1, 0.1, 1.05], [0.75, 1.15, -0.1, 1.1], [0.1, 1.2, -0.65, 1.1], [0, 1.85, 0.1, 1.0]]) R.add('head', 'ball', [hs * s, hs * s * 0.85, hs * s], [x * hs, y * hs, z * hs], o.canopy);
      for (const [x, y, z, s] of [[-0.5, 1.55, 0.45, 0.6], [0.55, 1.6, 0.35, 0.55], [0.1, 2.15, -0.2, 0.55]]) R.add('head', 'ball', [hs * s, hs * s * 0.8, hs * s], [x * hs, y * hs, z * hs], light(o.canopy, 0.18));
      for (const sx of [-1, 1]) seg(R, 'head', [sx * hs * 0.25, hs * 0.75, 0], [sx * hs * 0.7, hs * 1.3, hs * 0.1], hs * 0.16, c);
      if (o.blooms) for (const [x, y, z] of [[-0.6, 1.35, 0.6], [0.7, 1.4, 0.5], [0.2, 1.95, 0.45], [-0.2, 1.1, 0.85]]) R.add('head', 'ball', [hs * 0.2, hs * 0.2, hs * 0.2], [x * hs, y * hs, z * hs], o.blooms, { g: true });
    } else if (o.helm) {
      R.add('head', 'box', [hs * 0.96, hs * 0.8, hs * 0.96], [0, hs * 0.42, 0], o.helm);
      R.add('head', 'ball', [hs * 1.0, hs * 0.66, hs * 1.0], [0, hs * 0.8, 0], o.helm);
      R.add('head', 'box', [hs * 0.74, hs * 0.1, hs * 0.1], [0, hs * 0.55, hs * 0.48], INK, { h: 1 });
      R.add('head', 'box', [hs * 0.1, hs * 0.4, hs * 0.1], [0, hs * 0.38, hs * 0.5], dark(o.helm, 0.2), { h: 1 });
      R.add('head', 'box', [hs * 0.08, hs * 0.18, hs * 1.0], [0, hs * 1.12, 0], light(o.helm, 0.2));
      if (o.plume) for (let i = 0; i < 4; i++) R.add('head', 'ball', [hs * 0.2, hs * (0.42 - i * 0.05), hs * 0.42], [0, hs * (1.25 - i * 0.1), -hs * (0.05 + i * 0.3)], i % 2 ? light(o.plume, 0.15) : o.plume, { r: [-30 - i * 15, 0, 0] });
    } else {
      R.add('head', B, [hs, hs * 0.95, hs * 0.92], [0, hs * 0.45, hs * 0.05], skin);
      if (!o.skull) R.add('head', B, [hs * 0.6, hs * 0.38, hs * 0.5], [0, hs * 0.18, hs * 0.3], skin);
      if (!o.skull && !o.glowEyes) R.add('head', 'ball', [hs * 0.2, hs * 0.22, hs * 0.2], [0, hs * 0.36, hs * 0.56], dark(skin, 0.08));
    }
    if (!o.helm) {
      const ez = o.cap ? hs * 0.36 : (o.canopy ? hs * 0.42 : hs * 0.48), ey = o.cap ? hs * 0.35 : hs * 0.52;
      eyes(R, 'head', hs * 0.22, ey, ez - hs * 0.04, hs * (o.eye || 0.28), o.pupil, { glow: o.glowEyes, skin: o.cap ? null : skin, cute: o.cap });
    } else if (o.glowEyes) eyes(R, 'head', hs * 0.18, hs * 0.55, hs * 0.5, hs * 0.18, null, { glow: o.glowEyes });
    if (o.tusks) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.14, hs * 0.32, hs * 0.14], [sx * hs * 0.22, hs * 0.2, hs * 0.5], IVORY, { r: [0, 0, sx * 10] });
    if (o.jaw) R.add('head', 'box', [hs * 0.7, hs * 0.22, hs * 0.4], [0, hs * 0.05, hs * 0.3], o.jaw);
    if (o.beard) { R.add('head', 'cone', [hs * 0.6, hs * 0.6, hs * 0.3], [0, -hs * 0.05, hs * 0.4], o.beard, { d: -1 }); R.add('head', 'ball', [hs * 0.6, hs * 0.14, hs * 0.2], [0, hs * 0.28, hs * 0.52], o.beard); }
    if (o.skull) {
      R.add('head', 'box', [hs * 0.62, hs * 0.3, hs * 0.55], [0, hs * 0.02, hs * 0.18], skin);
      for (const sx of [-1, 1]) R.add('head', 'ball', [hs * 0.3, hs * 0.26, hs * 0.2], [sx * hs * 0.2, hs * 0.5, hs * 0.38], INK, { h: 1 });
      R.add('head', 'ball', [hs * 0.12, hs * 0.14, hs * 0.1], [0, hs * 0.3, hs * 0.47], INK, { h: 1 });
      for (let i = -2; i <= 2; i++) R.add('head', 'box', [hs * 0.08, hs * 0.1, hs * 0.06], [i * hs * 0.1, hs * 0.13, hs * 0.46], IVORY, { h: 1 });
    }
    if (o.hood) {
      R.add('head', 'ball', [hs * 1.2, hs * 1.12, hs * 1.06], [0, hs * 0.56, -hs * 0.14], o.hood);
      R.add('head', 'cone', [hs * 0.6, hs * 0.65, hs * 0.5], [0, hs * 1.05, -hs * 0.42], o.hood, { r: [-55, 0, 0] });
      R.add('head', 'ring', [hs * 1.0, hs * 0.2, hs * 0.9], [0, hs * 0.5, hs * 0.2], dark(o.hood, 0.2), { r: [80, 0, 0] });
    }
    if (o.horns) horns(R, 'head', hs * 0.33, hs * 0.75, 0, hs * o.horns, o.hornC || IVORY, 10, 35);
    if (o.crown) {
      const cy = o.helm ? hs * 1.05 : (o.hood ? hs * 1.08 : hs * 0.92);
      R.add('head', 'cyl', [hs * 0.98, hs * 0.18, hs * 0.98], [0, cy, 0], o.crown);
      for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2; R.add('head', 'cone', [hs * 0.16, hs * (i % 2 ? 0.3 : 0.45), hs * 0.16], [Math.sin(a) * hs * 0.44, cy + hs * 0.2, Math.cos(a) * hs * 0.44], o.crown, { r: [Math.cos(a) * -12, 0, Math.sin(a) * 12] }); }
      R.add('head', 'gem', [hs * 0.16, hs * 0.22, hs * 0.1], [0, cy, hs * 0.5], o.crownGem || [255, 80, 90], { g: true });
    }
    if (o.fins) for (const sx of [-1, 1]) R.add('head', 'ball', [hs * 0.5, hs * 0.6, hs * 0.08], [sx * hs * 0.55, hs * 0.5, -hs * 0.05], o.fins, { h: 1, r: [0, sx * 35, sx * 30] });
    if (o.fishMouth) { R.add('head', 'box', [hs * 0.75, hs * 0.07, hs * 0.2], [0, hs * 0.2, hs * 0.4], INK, { h: 1 }); for (let i = -2; i <= 2; i++) R.add('head', 'cone', [hs * 0.07, hs * 0.13, hs * 0.07], [i * hs * 0.14, hs * 0.26, hs * 0.45], IVORY, { h: 1, d: -1 }); }
    if (o.ears) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.22, hs * 0.6, hs * 0.12], [sx * hs * 0.6, hs * 0.55, 0], skin, { r: [0, 0, -sx * 70] });
    // ── arms ──
    const aw = H * 0.13 * bulk * (o.armThick || 1), al = H * (o.arm || 0.44), f = o.fist || 1;
    const sleeve = o.sleeve || skin, fore = o.forearm || skin, hand = o.hand || skin, padC = o.shoulders || o.armour;
    for (const [name, sx] of [['armL', -1], ['armR', 1]]) {
      R.part(name, 'root', [sx * tw * 0.52, shY - th * 0.06, 0]);
      if (padC) {
        R.add(name, 'ball', [aw * 1.95, aw * 1.4, aw * 1.85], [sx * aw * 0.22, aw * 0.15, 0], padC);
        R.add(name, 'cyl', [aw * 2.0, aw * 0.22, aw * 1.9], [sx * aw * 0.28, -aw * 0.32, 0], dark(padC, 0.3), { r: [0, 0, sx * 12] });
        if (o.spiky) for (const [z, h] of [[-0.35, 0.9], [0.3, 0.7], [0, 1.15]]) R.add(name, 'cone', [aw * 0.38, aw * h, aw * 0.38], [sx * aw * 0.45, aw * 0.7, aw * z], o.spikeC || light(padC, 0.3), { r: [0, 0, -sx * 25] });
      } else R.add(name, B, [aw * 1.35, aw * 1.3, aw * 1.3], [sx * aw * 0.12, 0, 0], sleeve);
      R.add(name, B, [aw * 1.0, al * 0.5, aw * 1.0], [sx * aw * 0.22, -al * 0.27, 0], sleeve);
      R.add(name, 'ball', [aw * 0.86, aw * 0.86, aw * 0.86], [sx * aw * 0.26, -al * 0.52, 0], o.armour ? dark(o.armour, 0.1) : sleeve);
      R.add(name, B, [aw * 1.1, al * 0.46, aw * 1.1], [sx * aw * 0.28, -al * 0.73, aw * 0.1], fore, { r: [-10, 0, 0] });
      if (!block && !o.twigs && !o.scythes) R.add(name, 'cyl', [aw * 1.2, al * 0.15, aw * 1.2], [sx * aw * 0.28, -al * 0.79, aw * 0.12], o.bracer || (o.armour ? o.armour : leather), { r: [-10, 0, 0] });
      const hp = [sx * aw * 0.3, -al * 0.98, aw * 0.2];
      if (o.twigs) for (const [a, l] of [[-25, 1], [0, 1.2], [25, 1]]) {
        const d = [sx * Math.sin(a * D2R) * 0.5, -0.8, 0.4 + Math.cos(a * D2R) * 0.1], A0 = [hp[0], hp[1] + aw * 0.3, hp[2]];
        seg(R, name, A0, at(A0, d, aw * 1.1 * l), aw * 0.34, hand, { cone: true });
      } else if (!o.scythes) {
        R.add(name, 'ball', [aw * 1.05 * f, aw * 1.0 * f, aw * 1.12 * f], hp, hand);
        R.add(name, 'ball', [aw * 0.4 * f, aw * 0.5 * f, aw * 0.4 * f], [hp[0] - sx * aw * 0.4 * f, hp[1] + aw * 0.1, hp[2] + aw * 0.3 * f], hand);
      }
      if (o.scythes) {
        const bl = H * 0.55;
        const w0 = [hp[0], hp[1], hp[2]], k1 = [sx * aw * 0.25, hp[1] + bl * 0.55, aw * 0.15 + bl * 0.35], k2 = [sx * aw * 0.25, hp[1] + bl * 0.45, aw * 0.15 + bl * 0.8];
        seg(R, name, w0, k1, aw * 0.5, o.scythes, { h: 1 });
        seg(R, name, k1, k2, aw * 0.45, light(o.scythes, 0.35), { h: 1, cone: true });
      }
      if (o.armClaws) claws(R, name, hp[0], hp[1] - aw * 0.3, hp[2] + aw * 0.45, aw * 0.8, 3, IVORY, aw * 0.25);
    }
    // ── what the hands hold ──
    const hpR = [aw * 0.3, -al * 0.98, aw * 0.2], hpL = [-aw * 0.3, -al * 0.98, aw * 0.2];
    if (o.sword) {
      const big = o.greatsword ? 1.35 : 1, up = [0, 0.62, 0.78], bl = H * 0.5 * big, bw = aw * 0.5 * big;
      rod(R, 'armR', at(hpR, up, -aw * 0.6), at(hpR, up, aw * 0.5), aw * 0.26, aw * 0.26, leather, { k: 'cyl' });
      R.add('armR', 'ball', [aw * 0.42, aw * 0.42, aw * 0.42], at(hpR, up, -aw * 0.7), gold);
      rod(R, 'armR', at(hpR, up, aw * 0.55), at(hpR, up, aw * 0.75), aw * 0.32, bw * 2.4, o.guard || gold);
      const b0 = at(hpR, up, aw * 0.75), b1 = at(hpR, up, aw * 0.75 + bl);
      rod(R, 'armR', b0, b1, aw * 0.12, bw, o.sword, { h: 1 });
      if (o.swordGlow) rod(R, 'armR', at(b0, up, bl * 0.05), at(b0, up, bl * 0.85), aw * 0.16, bw * 0.3, o.swordGlow, { g: true, h: 1 });
      rod(R, 'armR', b1, at(b1, up, bw * 1.1), aw * 0.12, bw, o.sword, { k: 'cone', h: 1 });
    }
    if (o.club) {
      const up = [0, 0.5, 0.86], cl = H * 0.42;
      rod(R, 'armR', at(hpR, up, -aw * 0.5), at(hpR, up, cl), aw * 0.5, aw * 0.5, o.club, { k: 'cyl' });
      const e = at(hpR, up, cl * 0.85);
      R.add('armR', 'ball', [aw * 1.05, cl * 0.42, aw * 1.05], e, o.club, { qq: q(-30, 0, 0) });
      for (const [x, y, z] of [[1, 0, 0], [-1, 0.2, 0.1], [0, 0.4, 0.7], [0.3, -0.3, 0.5], [-0.5, 0.5, -0.4]]) R.add('armR', 'cone', [aw * 0.22, aw * 0.42, aw * 0.22], [e[0] + x * aw * 0.5, e[1] + y * cl * 0.4, e[2] + z * aw * 0.5], IVORY, { r: [z * 70, 0, -x * 70] });
    }
    if (o.shield) {
      const sp = [hpL[0] - aw * 0.75, hpL[1] + al * 0.3, hpL[2] + aw * 0.1], r = H * 0.44;
      R.add('armL', 'cyl', [r, aw * 0.28, r], sp, o.shield, { r: [0, 0, 90] });
      R.add('armL', 'ring', [r * 1.04, aw * 0.36, r * 1.04], sp, o.shieldRim || [150, 150, 160], { r: [0, 0, 90], h: 1 });
      R.add('armL', 'ball', [aw * 0.35, aw * 0.6, aw * 0.6], [sp[0] - aw * 0.2, sp[1], sp[2]], o.shieldRim || IVORY);
      R.add('armL', 'box', [aw * 0.1, r * 0.7, aw * 0.3], [sp[0] - aw * 0.15, sp[1], sp[2]], o.shieldRim || [150, 150, 160], { h: 1 });
      R.add('armL', 'box', [aw * 0.1, aw * 0.3, r * 0.7], [sp[0] - aw * 0.15, sp[1], sp[2]], o.shieldRim || [150, 150, 160], { h: 1 });
    }
    if (o.bow) {
      const bx = -aw * 0.3, by0 = -al * 0.98, bz = aw * 0.7, r = H * 0.32, pts = [];
      for (let i = 0; i <= 6; i++) { const a = (-70 + i * (140 / 6)) * D2R; pts.push([bx, by0 + Math.sin(a) * r, bz + Math.cos(a) * r * 0.45]); }
      for (let i = 0; i < 6; i++) seg(R, 'armL', pts[i], pts[i + 1], aw * (i === 0 || i === 5 ? 0.14 : 0.22), o.bow, { h: 1 });
      R.add('armL', 'ball', [aw * 0.3, aw * 0.4, aw * 0.3], pts[3], leather);
      seg(R, 'armL', pts[0], pts[6], aw * 0.04, IVORY, { h: 1 });
    }
    if (o.quiver) {
      rod(R, 'root', [tw * 0.25, hipY + th * 0.35, -td * 0.55], [-tw * 0.2, shY + th * 0.15, -td * 0.55], tw * 0.24, tw * 0.24, o.quiver, { k: 'cyl' });
      for (const dx of [-0.06, 0, 0.06]) R.add('root', 'cone', [tw * 0.1, th * 0.16, tw * 0.03], [-tw * (0.26 + dx), shY + th * 0.3, -td * (0.55 + dx)], o.fletch || [235, 235, 230], { r: [0, 0, 32] });
    }
    if (o.staff) {
      rod(R, 'armR', [hpR[0], hpR[1] - H * 0.4, hpR[2] + aw * 0.1], [hpR[0], hpR[1] + H * 0.5, hpR[2] + aw * 0.4], aw * 0.24, aw * 0.24, o.staff, { k: 'cyl' });
      const top = [hpR[0], hpR[1] + H * 0.55, hpR[2] + aw * 0.42];
      R.add('armR', 'ring', [aw * 0.9, aw * 0.2, aw * 0.9], top, o.staff, { r: [90, 0, 0], h: 1 });
      R.add('armR', 'gem', [aw * 0.5, aw * 0.75, aw * 0.5], top, o.staffGem || o.glowEyes || light(o.staff, 0.5), { g: true });
    }
    // ── legs ──
    const lw = H * 0.15 * bulk;
    for (const [name, sx] of [['legL', -1], ['legR', 1]]) {
      R.part(name, 'root', [sx * tw * 0.24, legH, 0]);
      R.add(name, B, [lw * 1.2, legH * 0.56, lw * 1.25], [0, -legH * 0.25, 0], legC);
      R.add(name, 'ball', [lw * 0.95, lw * 0.9, lw * 0.95], [0, -legH * 0.52, lw * 0.12], o.armour ? light(o.armour, 0.1) : legC);
      R.add(name, B, [lw * 1.0, legH * 0.44, lw * 1.05], [0, -legH * 0.72, 0], o.shin || boots);
      if (!block && !o.barefoot) R.add(name, 'cyl', [lw * 1.16, legH * 0.08, lw * 1.2], [0, -legH * 0.54, 0], dark(boots, 0.2));
      R.add(name, 'box', [lw * 1.1, legH * 0.16, lw * 1.35], [0, -legH * 0.92, lw * 0.22], o.barefoot ? skin : boots);
      R.add(name, 'ball', [lw * 1.1, legH * 0.2, lw * 0.75], [0, -legH * 0.9, lw * 0.85], o.barefoot ? skin : boots);
      if (o.toeClaws) claws(R, name, 0, -legH * 0.92, lw * 1.15, lw * 0.7, 3, IVORY, lw * 0.22);
    }
    // ── clothes: front tabard or loincloth, cape ──
    if (o.tabard) {
      const top = hipY + th * 0.14, bot = legH * (o.tabardLow || 0.35), z = td * 0.5;
      cloth(R, 'root', [-tw * 0.2, top, z], [tw * 0.2, top, z], [tw * 0.17, bot, z + td * 0.05], [-tw * 0.17, bot, z + td * 0.05], tw * 0.03, o.tabard, o.ragged ? 3 : 0);
      cloth(R, 'root', [-tw * 0.2, top, -z], [tw * 0.2, top, -z], [tw * 0.17, bot, -z - td * 0.05], [-tw * 0.17, bot, -z - td * 0.05], tw * 0.03, dark(o.tabard, 0.15), o.ragged ? 3 : 0);
      if (o.emblem) R.add('root', 'gem', [tw * 0.14, tw * 0.18, tw * 0.05], [0, (top + bot) / 2 + th * 0.05, z + td * 0.06], o.emblem, { g: !!o.emblemGlow });
    }
    if (o.cape) {
      const top = shY + th * 0.02, bot = legH * (o.capeLow === undefined ? 0.22 : o.capeLow), zt = -td * 0.5, zb = -td * 0.95;
      cloth(R, 'root', [-tw * 0.5, top, zt], [tw * 0.5, top, zt], [tw * 0.62, bot, zb], [-tw * 0.62, bot, zb], tw * 0.04, o.cape, o.ragged ? 4 : 0);
      R.add('root', 'cyl', [td * 0.36, tw * 1.0, td * 0.36], [0, top + th * 0.02, -td * 0.32], o.fur || o.cape, { qq: q(0, 0, 90) });
      for (const sx of [-1, 1]) R.add('root', 'ball', [tw * 0.12, tw * 0.12, tw * 0.12], [sx * tw * 0.36, top, td * 0.3], gold);
    }
    if (o.tail) { R.part('tail0', 'root', [0, legH + th * 0.2, -td * 0.45]); R.add('tail0', 'cone', [lw * 0.8, H * 0.35, lw * 0.8], [0, 0, -H * 0.15], c, { r: [-70, 0, 0] }); }
    if (o.wings) wings(R, 'root', tw * 0.3, shY - th * 0.1, -td * 0.45, H * 0.9, o.wings, o.batWings, o.wingTip);
    if (o.halo) { R.part('halo', 'head', [0, hs * 1.45, -hs * 0.1]); R.add('halo', 'ring', [hs * 1.3, hs * 0.1, hs * 1.3], [0, 0, 0], o.halo, { g: true }); }
    return R;
  }

  // ── golems: a hunched boulder of a body, a small head sunk low in front, huge gorilla arms
  // with armoured bracers and big fists, stumpy legs, loose low-poly rocks and armour plates ──
  function golem(o) {
    const R = Rig(o.base || 'golem');
    const H = o.height || 7, bulk = o.bulk || 1, c = o.c, acc = o.acc || dark(c, 0.35), belly = o.belly || light(c, 0.25);
    const plate = o.plate || C(84, 112, 168), plateD = dark(plate, 0.3), rockC = [light(c, 0.12), dark(c, 0.15), acc];
    const legH = H * 0.2, tw = H * 0.46 * bulk, th = H * 0.46, td = H * 0.38 * bulk, ty = legH + th * 0.52;
    R.part('root', null, [0, 0, 0]);
    // the body: broad rounded shoulders over a narrower waist, leaning forward
    R.add('root', 'ball', [tw * 0.9, th, td], [0, ty, 0], c);
    R.add('root', 'ball', [tw * 1.12, th * 0.62, td * 0.95], [0, ty + th * 0.26, -td * 0.04], c, { r: [12, 0, 0] });
    R.add('root', 'ball', [tw * 0.66, th * 0.5, td * 0.72], [0, legH + th * 0.12, -td * 0.02], acc);
    R.add('root', 'ball', [tw * 0.62, th * 0.5, td * 0.3], [0, ty - th * 0.02, td * 0.34], belly);
    // an armour breastplate with a rim, strapped across the chest
    R.add('root', 'box', [tw * 0.6, th * 0.36, td * 0.16], [0, ty + th * 0.12, td * 0.43], plate, { h: 1, r: [-14, 0, 0] });
    R.add('root', 'box', [tw * 0.66, th * 0.06, td * 0.2], [0, ty + th * 0.3, td * 0.39], plateD, { h: 1, r: [-14, 0, 0] });
    R.add('root', 'box', [tw * 0.66, th * 0.06, td * 0.2], [0, ty - th * 0.05, td * 0.47], plateD, { h: 1, r: [-14, 0, 0] });
    R.add('root', 'ball', [tw * 0.1, tw * 0.1, tw * 0.06], [0, ty + th * 0.13, td * 0.52], o.gem || light(plate, 0.5), { h: 1, g: !!o.glowEyes });
    R.add('root', 'cyl', [tw * 0.74, th * 0.1, td * 0.8], [0, legH + th * 0.2, 0], plateD, { h: 1 });
    // loose rocks on the back and shoulders
    const rocks = [[-0.34, 0.42, -0.2, 0.3], [0.3, 0.46, -0.28, 0.26], [0.02, 0.5, -0.36, 0.32], [-0.18, 0.2, -0.46, 0.24], [0.22, 0.12, -0.44, 0.22], [0.05, 0.62, -0.1, 0.2]];
    rocks.forEach(([x, y, z, sz], i) => R.add('root', 'ball', [tw * sz, tw * sz * 0.8, tw * sz * 0.9], [tw * x, ty + th * y, td * z], rockC[i % 3], { h: 1, r: [i * 37, i * 53, i * 21] }));
    if (o.crystals) [[-0.25, 0.55, -0.25, 0.55, -20], [0.05, 0.62, -0.35, 0.75, 5], [0.3, 0.52, -0.2, 0.5, 25], [-0.05, 0.35, -0.5, 0.45, -5]].forEach(([x, y, z, sz, rz]) =>
      R.add('root', 'gem', [tw * 0.16 * sz * 2, th * sz, tw * 0.16 * sz * 2], [tw * x, ty + th * y, td * z], o.crystals, { h: 1, r: [-25, 0, rz] }));
    if (o.moss) for (const [x, y, z, sz] of [[-0.3, 0.52, 0.0, 0.42], [0.25, 0.55, -0.1, 0.36], [0.0, 0.6, -0.2, 0.4]]) R.add('root', 'ball', [tw * sz, th * 0.14, td * sz], [tw * x, ty + th * y, td * z], o.moss);
    if (o.cracks) for (const [x, y, r] of [[-0.28, -0.12, 25], [0.3, -0.2, -30], [-0.4, 0.2, 70], [0.38, 0.25, -60]]) R.add('root', 'box', [tw * 0.035, th * 0.3, td * 0.04], [tw * x, ty + th * y, td * 0.4], o.cracks, { r: [0, 0, r], g: true });
    if (o.lava) R.add('root', 'ball', [tw * 0.4, th * 0.3, td * 0.1], [0, ty - th * 0.22, td * 0.42], o.lava, { g: true });
    // the head: small, low and forward under a heavy brow
    const hs = H * (o.head || 0.22);
    R.part('head', 'root', [0, ty + th * 0.3, td * 0.4]);
    R.add('head', 'box', [hs * 1.05, hs * 0.85, hs * 0.9], [0, hs * 0.3, 0], o.skin || c);
    R.add('head', 'box', [hs * 1.2, hs * 0.24, hs * 0.42], [0, hs * 0.6, hs * 0.28], acc, { r: [12, 0, 0] });
    R.add('head', 'box', [hs * 0.86, hs * 0.32, hs * 0.5], [0, hs * 0.0, hs * 0.22], dark(o.skin || c, 0.1));
    for (const sx of [-1, 1]) R.add('head', 'box', [hs * 0.26, hs * 0.1, hs * 0.06], [sx * hs * 0.22, hs * 0.44, hs * 0.45], o.glowEyes || C(255, 220, 110), { g: true, r: [0, 0, sx * 10] });
    R.add('head', 'box', [hs * 0.5, hs * 0.05, hs * 0.04], [0, hs * 0.1, hs * 0.47], INK, { h: 1 });
    if (o.helm) {
      R.add('head', 'box', [hs * 1.2, hs * 0.42, hs * 1.0], [0, hs * 0.66, -hs * 0.04], o.helm, { h: 1 });
      for (const sx of [-1, 1]) R.add('head', 'box', [hs * 0.14, hs * 0.55, hs * 0.75], [sx * hs * 0.58, hs * 0.38, 0], o.helm, { h: 1 });
      R.add('head', 'box', [hs * 0.1, hs * 0.26, hs * 0.95], [0, hs * 0.95, -hs * 0.06], dark(o.helm, 0.3), { h: 1 });
    }
    if (o.horns) horns(R, 'head', hs * 0.45, hs * 0.75, -hs * 0.05, hs * o.horns, o.hornC || IVORY, 30, 35);
    // the arms: big round pauldrons, long arms, armoured forearms and huge fists
    const aw = H * 0.17 * bulk, al = H * 0.42, f = o.fist || 1.2;
    for (const [name, sx] of [['armL', -1], ['armR', 1]]) {
      R.part(name, 'root', [sx * tw * 0.56, ty + th * 0.3, 0]);
      R.add(name, 'ball', [aw * 1.75, aw * 1.25, aw * 1.7], [sx * aw * 0.15, aw * 0.3, 0], o.shoulders || plate, { h: 1, r: [0, 0, -sx * 18] });
      R.add(name, 'cyl', [aw * 1.6, aw * 0.25, aw * 1.6], [sx * aw * 0.12, -aw * 0.02, 0], plateD, { h: 1, r: [0, 0, -sx * 18] });
      R.add(name, 'ball', [aw * 1.2, al * 0.55, aw * 1.2], [sx * aw * 0.3, -al * 0.25, 0], c);
      R.add(name, 'ball', [aw * 1.35, al * 0.5, aw * 1.35], [sx * aw * 0.42, -al * 0.6, aw * 0.08], c);
      R.add(name, 'cyl', [aw * 1.5, al * 0.26, aw * 1.5], [sx * aw * 0.42, -al * 0.62, aw * 0.08], o.forearm || plate, { h: 1 });
      R.add(name, 'cyl', [aw * 1.58, al * 0.05, aw * 1.58], [sx * aw * 0.42, -al * 0.5, aw * 0.08], plateD, { h: 1 });
      R.add(name, 'ball', [aw * 1.3 * f, aw * 1.15 * f, aw * 1.35 * f], [sx * aw * 0.42, -al * 0.98, aw * 0.22], o.hand || dark(c, 0.15));
      for (let i = -1; i <= 1; i++) R.add(name, 'ball', [aw * 0.42 * f, aw * 0.38 * f, aw * 0.42 * f], [sx * aw * 0.42 + i * aw * 0.38 * f, -al * 0.98 - aw * 0.12 * f, aw * 0.22 + aw * 0.55 * f], rockC[(i + 3) % 3], { h: 1, r: [i * 30, i * 40, 15] });
      if (o.crystals) R.add(name, 'gem', [aw * 0.5, aw * 1.2, aw * 0.5], [sx * aw * 0.4, aw * 0.9, -aw * 0.2], o.crystals, { h: 1, r: [-20, 0, -sx * 25] });
    }
    if (o.sword) { R.add('armR', 'box', [aw * 0.25, H * 0.75, aw * 0.7], [aw * 0.42, -al * 0.95 - H * 0.28, aw * 0.9], o.sword, { h: 1, r: [70, 0, 0] }); R.add('armR', 'box', [aw * 1.3, aw * 0.22, aw * 0.3], [aw * 0.42, -al * 0.95, aw * 0.6], plateD, { h: 1 }); }
    // the legs: short, thick stumps with a kneecap plate and broad feet
    const lw = H * 0.22 * bulk;
    for (const [name, sx] of [['legL', -1], ['legR', 1]]) {
      R.part(name, 'root', [sx * tw * 0.26, legH + th * 0.05, 0]);
      R.add(name, 'ball', [lw, legH * 1.2, lw], [0, -legH * 0.45, 0], acc);
      R.add(name, 'box', [lw * 1.1, legH * 0.36, lw * 1.35], [0, -legH * 0.92, lw * 0.15], dark(acc, 0.2));
      R.add(name, 'ball', [lw * 0.5, lw * 0.36, lw * 0.22], [0, -legH * 0.28, lw * 0.46], plate, { h: 1 });
    }
    return R;
  }

  // ── birds and bats ──
  function bird(o) {
    const R = Rig(o.base || 'griffin');
    const H = o.height || 3, c = o.c, belly = o.belly || light(c, 0.5), acc = o.acc || dark(c, 0.3);
    const legH = H * (o.leg || 0.25), bs = H * 0.6;
    R.part('root', null, [0, 0, 0]);
    R.add('root', 'ball', [bs, bs * 0.95, bs * 1.1], [0, legH + bs * 0.45, 0], c);
    R.add('root', 'ball', [bs * 0.72, bs * 0.7, bs * 0.6], [0, legH + bs * 0.38, bs * 0.25], belly);
    R.part('head', 'root', [0, legH + bs * 0.85, bs * 0.3]);
    const hs = H * (o.head || 0.42);
    R.add('head', 'ball', [hs, hs * 0.95, hs], [0, hs * 0.3, hs * 0.1], o.headC || c);
    if (o.beak) R.add('head', 'cone', [hs * 0.34, hs * 0.55, hs * 0.3], [0, hs * 0.18, hs * 0.65], o.beak, { r: [100, 0, 0] });
    if (o.ears) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.42, hs * 0.8, hs * 0.16], [sx * hs * 0.32, hs * 0.85, 0], c, { r: [0, 0, -sx * 25] });
    if (o.fangs) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.1, hs * 0.2, hs * 0.1], [sx * hs * 0.12, hs * 0.02, hs * 0.55], IVORY, { d: -1 });
    if (o.crest) spikes(R, 'head', 3, hs * 0.75, hs * 0.2, -hs * 0.35, hs * 0.5, o.crest);
    eyes(R, 'head', hs * 0.25, hs * 0.38, hs * 0.46, hs * (o.eye || 0.34), o.pupil, { glow: o.glowEyes, skin: o.headC || c, mask: o.mask });
    for (const [name, sx] of [['legL', -1], ['legR', 1]]) {
      R.part(name, 'root', [sx * bs * 0.22, legH, 0]);
      R.add(name, 'cyl', [H * 0.07, legH, H * 0.07], [0, -legH * 0.5, 0], o.legC || [240, 180, 60]);
      claws(R, name, 0, -legH, H * 0.08, H * 0.12, 3, o.legC || [240, 180, 60], H * 0.05);
    }
    R.part('tail0', 'root', [0, legH + bs * 0.4, -bs * 0.5]);
    for (let i = 0; i < 3; i++) R.add('tail0', 'box', [H * 0.12, H * 0.03, H * 0.45], [(i - 1) * H * 0.1, 0, -H * 0.18], i === 1 ? acc : c, { r: [-15, (i - 1) * 18, 0] });
    wings(R, 'root', bs * 0.42, legH + bs * 0.65, 0, H * (o.span || 1.5), o.wingC || c, o.bat, o.wingTip);
    return R;
  }

  // ── many-legged things (spiders, scorpions, crabs, beetles) ──
  function bug(o) {
    const R = Rig(o.base || 'spider');
    const H = o.height || 2.5, L = o.len || 4, c = o.c, acc = o.acc || dark(c, 0.35), belly = o.belly || light(c, 0.4);
    const legN = o.legs || 8, body = H * 0.55;
    R.part('root', null, [0, 0, 0]);
    const by = H * 0.55;
    R.add('root', 'ball', [body * 1.1, body * 0.75, body * 0.9], [0, by, 0], c);
    R.add('root', 'ball', [body * 1.45 * (o.abdomen || 1), body * 1.15 * (o.abdomen || 1), body * 1.5 * (o.abdomen || 1)], [0, by + body * 0.18, -body * 1.0], o.shell || c);
    if (o.marking) R.add('root', 'ball', [body * 0.6, body * 0.25, body * 0.7], [0, by + body * 0.75, -body * 1.0], o.marking);
    if (o.shellShine) R.add('root', 'ball', [body * 0.9, body * 0.3, body * 1.0], [0, by + body * 0.72, -body * 0.9], light(o.shell || c, 0.3));
    if (o.beetle) {
      R.add('root', 'ball', [body * 1.85, body * 1.3, body * 2.3], [0, by + body * 0.25, -body * 0.65], o.shell || c);
      R.add('root', 'ball', [body * 0.07, body * 1.32, body * 2.33], [0, by + body * 0.26, -body * 0.65], dark(o.shell || c, 0.45), { h: 1 });
      R.add('root', 'ball', [body * 0.5, body * 0.25, body * 0.7], [-body * 0.35, by + body * 0.75, -body * 0.4], light(o.shell || c, 0.35), { h: 1 });
    }
    R.part('head', 'root', [0, by + body * 0.05, body * 0.5]);
    const hs = H * (o.head || 0.42);
    R.add('head', 'ball', [hs * 1.1, hs * 0.85, hs * 0.85], [0, 0, hs * 0.2], c);
    eyes(R, 'head', hs * 0.25, hs * 0.18, hs * 0.5, hs * (o.eye || 0.36), o.pupil, { glow: o.glowEyes, skin: c });
    if (o.extraEyes) for (const sx of [-1, 1]) R.add('head', 'ball', [hs * 0.15, hs * 0.15, hs * 0.12], [sx * hs * 0.12, hs * 0.38, hs * 0.55], o.extraEyes, { g: true });
    if (o.fangs) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.16, hs * 0.38, hs * 0.16], [sx * hs * 0.18, -hs * 0.3, hs * 0.55], o.fangs, { d: -1, r: [20, 0, 0] });
    if (o.horn) R.add('head', 'cone', [hs * 0.3, hs * 0.9, hs * 0.3], [0, hs * 0.45, hs * 0.45], o.horn, { r: [35, 0, 0] });
    for (let i = 0; i < legN; i++) {
      const sx = i % 2 ? 1 : -1, row = Math.floor(i / 2), rows = legN / 2;
      const z = body * (0.35 - row * (1.1 / Math.max(1, rows - 1)));
      const name = 'legs' + i;
      R.part(name, 'root', [sx * body * 0.45, by, z]);
      const reach = H * (o.legReach || (legN > 6 ? 0.62 : 0.52)), up = H * (o.beetle ? 0.08 : 0.3), lw = H * (o.beetle ? 0.19 : 0.15);
      const fz = (rows - 1) / 2 - row, knee = [sx * reach * 0.5, up, fz * body * 0.18], foot = [sx * reach * 1.0, -by + H * 0.06, fz * body * 0.45];
      seg(R, name, [0, 0, 0], knee, lw * 1.1, o.legC || acc);
      R.add(name, 'ball', [lw * 1.35, lw * 1.35, lw * 1.35], knee, o.legC || acc);
      seg(R, name, knee, foot, lw * 0.9, o.legC || acc);
      R.add(name, 'ball', [lw * 1.0, lw * 1.0, lw * 1.0], foot, o.legC || acc);
      R.add(name, 'cone', [lw * 0.6, H * 0.16, lw * 0.6], [foot[0], foot[1] - H * 0.02, foot[2]], o.tipC || IVORY, { d: -1 });
    }
    if (o.pincers) for (const [name, sx] of [['arms0', -1], ['arms1', 1]]) {
      R.part(name, 'root', [sx * body * 0.4, by, body * 0.55]);
      const p = H * 0.5 * o.pincers;
      R.add(name, 'cyl', [H * 0.14, p, H * 0.14], [sx * p * 0.2, 0, p * 0.4], o.legC || acc, { r: [70, 0, -sx * 20] });
      R.add(name, 'ball', [p * 0.55, p * 0.4, p * 0.75], [sx * p * 0.3, 0, p * 0.95], o.claw || c);
      R.add(name, 'cone', [p * 0.2, p * 0.55, p * 0.2], [sx * p * 0.42, 0, p * 1.45], o.claw || c, { r: [90, 0, 0] });
      R.add(name, 'cone', [p * 0.16, p * 0.45, p * 0.16], [sx * p * 0.15, 0, p * 1.35], light(o.claw || c, 0.3), { r: [90, 0, 0] });
    }
    if (o.stinger) {
      let prev = 'root', n = 5, seg = H * 0.38;
      for (let i = 0; i < n; i++) {
        const name = 'tail' + i;
        R.part(name, prev, i === 0 ? [0, by + body * 0.3, -body * 1.7] : [0, seg * 0.75, -seg * 0.6 + i * seg * 0.18]);
        R.add(name, 'ball', [seg * (1 - i * 0.1), seg * 0.9, seg * (1 - i * 0.1)], [0, 0, 0], i === n - 1 ? o.stinger : c);
        if (i === n - 1) R.add(name, 'cone', [seg * 0.4, seg * 0.9, seg * 0.4], [0, -seg * 0.2, seg * 0.6], IVORY, { r: [120, 0, 0] });
        prev = name;
      }
    }
    return R;
  }

  // ── slimes and other blobs ──
  function slime(o) {
    const R = Rig(o.base || 'slime');
    const H = o.height || 3, c = o.c;
    R.part('root', null, [0, 0, 0]);
    R.add('root', 'ball', [H * 1.35, H * 0.95, H * 1.3], [0, H * 0.45, 0], c);
    R.add('root', 'ball', [H * 1.5, H * 0.3, H * 1.45], [0, H * 0.12, 0], dark(c, 0.15));
    R.add('root', 'ball', [H * 0.45, H * 0.25, H * 0.4], [-H * 0.25, H * 0.82, H * 0.15], light(c, 0.55));
    if (o.inside) R.add('root', o.inside[0], [H * 0.35, H * 0.35, H * 0.35], [H * 0.15, H * 0.4, -H * 0.1], o.inside[1], { r: [30, 20, 10] });
    if (o.crown) spikes(R, 'root', 3, H * 0.85, H * 0.25, -H * 0.25, H * 0.4, o.crown);
    // a goopy rim of lumps where it meets the ground, drips running down its sides
    for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2 + 0.2; R.add('root', 'ball', [H * 0.34, H * 0.18, H * 0.34], [Math.cos(a) * H * 0.66, H * 0.07, Math.sin(a) * H * 0.63], i % 2 ? c : dark(c, 0.08)); }
    for (const [a, l] of [[0.5, 0.22], [1.3, 0.16], [2.4, 0.2], [3.3, 0.14], [4.1, 0.2], [5.4, 0.17]]) {
      const x = Math.cos(a) * H * 0.62, z = Math.sin(a) * H * 0.6, y = H * 0.36;
      R.add('root', 'cone', [H * 0.13, H * l, H * 0.13], [x, y - H * l * 0.5, z], c, { d: -1 });
      R.add('root', 'ball', [H * 0.12, H * 0.13, H * 0.12], [x * 1.03, y - H * l, z * 1.03], light(c, 0.1));
    }
    // bubbles caught in the goo, and a second shine
    for (const [x, y, z, r] of [[0.32, 0.62, 0.4, 0.12], [-0.38, 0.4, 0.45, 0.09], [0.45, 0.32, -0.3, 0.1], [-0.15, 0.75, -0.35, 0.08]]) R.add('root', 'ball', [H * r, H * r, H * r], [H * x, H * y, H * z], light(c, 0.45));
    R.add('root', 'ball', [H * 0.18, H * 0.1, H * 0.14], [H * 0.25, H * 0.88, H * 0.05], WHITE);
    R.part('head', 'root', [0, H * 0.5, H * 0.45]);
    eyes(R, 'head', H * 0.2, H * 0.05, H * 0.15, H * 0.3, o.pupil, { glow: o.glowEyes, cute: true });
    R.add('head', 'ball', [H * 0.32, H * 0.15, H * 0.1], [0, -H * 0.17, H * 0.2], dark(c, 0.6), { h: 1 });
    R.add('head', 'ball', [H * 0.16, H * 0.07, H * 0.08], [0, -H * 0.2, H * 0.24], [240, 120, 140], { h: 1 });
    for (const sx of [-1, 1]) R.add('head', 'ball', [H * 0.12, H * 0.07, H * 0.04], [sx * H * 0.32, -H * 0.1, H * 0.12], mix(c, [255, 140, 160], 0.5), { h: 1 });
    return R;
  }

  // ── spirits, wisps and elementals: a glowing heart with a face, things circling it ──
  function spirit(o) {
    const R = Rig(o.base || 'wisp');
    const H = o.height || 3, c = o.c, glow = o.glow || light(c, 0.3);
    R.part('root', null, [0, 0, 0]);
    const cy = H * 0.6;
    if (o.cloak) {
      R.add('root', 'cone', [H * 0.75, H * 1.0, H * 0.7], [0, cy - H * 0.05, 0], o.cloak, { d: 1 });
      R.add('root', 'ball', [H * 0.7, H * 0.5, H * 0.65], [0, cy + H * 0.35, 0], o.cloak);
    } else if (o.rocks) {
      // a living boulder: rough rocks round a burning heart, cracks of light between them
      for (const [x, y, z, s] of [[0, 0.05, 0, 0.62], [-0.22, 0.2, -0.05, 0.42], [0.24, 0.18, -0.02, 0.44], [0, -0.25, 0.02, 0.42], [0, 0.32, -0.08, 0.4]]) R.add('root', 'ball', [H * s, H * s * 0.85, H * s * 0.9], [H * x, cy + H * y, H * z], o.rocks);
      for (const [x, y, r] of [[-0.1, 0.1, 30], [0.12, -0.05, -40], [0.02, 0.24, 80]]) R.add('root', 'box', [H * 0.05, H * 0.3, H * 0.05], [H * x, cy + H * y, H * 0.3], glow, { g: true, r: [0, 0, r] });
      for (const [x, y, z, s] of [[-0.3, 0.45, 0, 0.22], [0.3, 0.42, 0.05, 0.2], [0, 0.55, -0.1, 0.24]]) R.add('root', 'gem', [H * s * 0.7, H * s * 1.4, H * s * 0.7], [H * x, cy + H * y, H * z], light(o.rocks, 0.25), { r: [x * 60, 0, -x * 90] });
    } else if (o.devil) {
      // a little devil: round body, pot belly, horns, a pointed tail and leathery wings
      R.add('root', 'ball', [H * 0.62, H * 0.66, H * 0.58], [0, cy, 0], c);
      R.add('root', 'ball', [H * 0.42, H * 0.4, H * 0.3], [0, cy - H * 0.08, H * 0.16], light(c, 0.35));
      for (const sx of [-1, 1]) seg(R, 'root', [sx * H * 0.12, cy - H * 0.25, 0], [sx * H * 0.16, cy - H * 0.55, H * 0.04], H * 0.13, dark(c, 0.25));
      R.part('tail0', 'root', [0, cy - H * 0.15, -H * 0.25], [-30, 0, 0]);
      seg(R, 'tail0', [0, 0, 0], [0, 0, -H * 0.45], H * 0.07, dark(c, 0.2));
      R.add('tail0', 'cone', [H * 0.16, H * 0.2, H * 0.06], [0, 0, -H * 0.52], dark(c, 0.35), { r: [-90, 0, 0] });
      wings(R, 'root', H * 0.18, cy + H * 0.12, -H * 0.22, H * 0.85, dark(c, 0.3), true);
    } else {
      // a flame: a round heart with licks of fire rising off it
      // a teardrop of flame: a round heart drawn up into a pointed tip, tongues licking off it,
      // a hot core showing through, and a tail of embers trailing below
      R.add('root', 'ball', [H * 0.68, H * 0.62, H * 0.64], [0, cy, 0], c);
      R.add('root', 'ball', [H * 0.5, H * 1.0, H * 0.48], [0, cy + H * 0.5, -H * 0.04], c, { r: [-10, 0, 0] });
      R.add('root', 'ball', [H * 0.3, H * 0.66, H * 0.28], [0, cy + H * 0.55, H * 0.02], light(c, 0.25), { r: [-6, 0, 0] });
      for (const sx of [-1, 1]) {
        R.add('root', 'ball', [H * 0.22, H * 0.56, H * 0.2], [sx * H * 0.3, cy + H * 0.32, -H * 0.02], light(c, 0.12), { r: [-6, 0, -sx * 32] });
        R.add('root', 'ball', [H * 0.14, H * 0.32, H * 0.14], [sx * H * 0.36, cy + H * 0.02, -H * 0.12], dark(c, 0.08), { r: [-20, 0, -sx * 60] });
      }
      R.add('root', 'ball', [H * 0.24, H * 0.62, H * 0.22], [0, cy + H * 0.35, -H * 0.24], dark(c, 0.12), { r: [-32, 0, 0] });
      R.add('root', 'ball', [H * 0.4, H * 0.4, H * 0.4], [0, cy + H * 0.05, H * 0.04], glow, { g: true });
      R.add('root', 'ball', [H * 0.18, H * 0.44, H * 0.18], [0, cy + H * 0.4, H * 0.06], glow, { g: true });
      R.add('root', 'ball', [H * 0.36, H * 0.4, H * 0.36], [0, cy - H * 0.38, -H * 0.1], mix(c, glow, 0.3), { r: [30, 0, 0] });
      R.add('root', 'ball', [H * 0.2, H * 0.24, H * 0.2], [0, cy - H * 0.62, -H * 0.24], light(c, 0.2));
      R.add('root', 'ball', [H * 0.1, H * 0.1, H * 0.1], [0, cy - H * 0.8, -H * 0.36], glow, { g: true });
    }
    R.part('head', 'root', [0, cy + H * (o.cloak ? 0.3 : (o.rocks ? 0.34 : 0.08)), H * (o.cloak ? 0.3 : (o.rocks ? 0.22 : (o.devil ? 0.26 : 0.24)))]);
    if (o.cloak) {
      R.add('head', 'ball', [H * 0.42, H * 0.38, H * 0.14], [0, -H * 0.01, -H * 0.03], INK, { h: 1 });
      R.add('root', 'ball', [H * 0.62, H * 0.2, H * 0.4], [0, cy + H * 0.5, H * 0.22], o.cloak);
      R.add('root', 'cone', [H * 0.4, H * 0.45, H * 0.36], [0, cy + H * 0.62, -H * 0.18], o.cloak, { r: [-50, 0, 0] });
      // a ragged hem of points drifting off the bottom of the robe
      for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2; R.add('root', 'cone', [H * 0.2, H * (i % 2 ? 0.22 : 0.32), H * 0.12], [Math.sin(a) * H * 0.33, cy - H * 0.58, Math.cos(a) * H * 0.31], i % 2 ? o.cloak : dark(o.cloak, 0.15), { d: -1, r: [Math.cos(a) * 14, 0, -Math.sin(a) * 14] }); }
      R.add('root', 'ring', [H * 0.5, H * 0.08, H * 0.46], [0, cy + H * 0.18, 0], o.sash || dark(o.cloak, 0.3), { h: 1 });
    }
    if (o.rocks) {
      R.add('head', 'ball', [H * 0.4, H * 0.34, H * 0.3], [0, H * 0.02, -H * 0.06], o.rocks);
      eyes(R, 'head', H * 0.1, H * 0.03, H * 0.08, H * 0.13, null, { glow: o.glowEyes || glow });
    } else if (o.devil) {
      eyes(R, 'head', H * 0.12, H * 0.05, H * 0.03, H * 0.15, o.pupil, { skin: c, glow: o.glowEyes });
      horns(R, 'head', H * 0.16, H * 0.14, -H * 0.12, H * 0.28, o.hornC || IVORY, 30, 28);
      R.add('head', 'box', [H * 0.2, H * 0.03, H * 0.05], [0, -H * 0.1, H * 0.05], INK, { h: 1, r: [0, 0, 0] });
      for (const sx of [-1, 1]) R.add('head', 'cone', [H * 0.04, H * 0.07, H * 0.04], [sx * H * 0.06, -H * 0.12, H * 0.06], IVORY, { d: -1 });
    } else {
      eyes(R, 'head', H * 0.13, 0, H * 0.1, H * 0.2, o.pupil, { glow: o.glowEyes, tall: 1.2, cute: !o.cloak });
      if (!o.cloak) R.add('head', 'ball', [H * 0.1, H * 0.07, H * 0.04], [0, -H * 0.15, H * 0.06], INK, { h: 1 });
    }
    if (o.rocks) for (const [name, sx] of [['arms0', -1], ['arms1', 1]]) {
      // floating fists of stone
      R.part(name, 'root', [sx * H * 0.42, cy + H * 0.1, 0]);
      R.add(name, 'gem', [H * 0.24, H * 0.34, H * 0.24], [sx * H * 0.08, -H * 0.12, H * 0.05], o.rocks, { r: [0, 0, sx * 25] });
      R.add(name, 'ball', [H * 0.3, H * 0.28, H * 0.3], [sx * H * 0.12, -H * 0.38, H * 0.1], o.rocks, { h: 1 });
      R.add(name, 'ball', [H * 0.12, H * 0.12, H * 0.12], [sx * H * 0.12, -H * 0.38, H * 0.24], glow, { g: true });
    }
    const n = o.orbs || 3;
    for (let i = 0; i < n; i++) {
      const name = 'orbs' + i, a = (i / n) * Math.PI * 2;
      R.part(name, 'root', [0, cy, 0]);
      R.add(name, o.orbKind || 'gem', [H * 0.22, H * 0.22, H * 0.22], [Math.cos(a) * H * 0.62, Math.sin(a * 2) * H * 0.15, Math.sin(a) * H * 0.62], o.orbC || glow, { g: !o.orbC });
    }
    if (o.arms) for (const [name, sx] of [['arms0', -1], ['arms1', 1]]) {
      R.part(name, 'root', [sx * H * 0.3, cy + H * 0.1, 0]);
      seg(R, name, [0, 0, 0], [sx * H * 0.2, -H * 0.42, H * 0.12], H * 0.17, o.cloak || c);
      R.add(name, 'ball', [H * 0.26, H * 0.22, H * 0.26], [sx * H * 0.21, -H * 0.44, H * 0.12], o.cloak || c);
      R.add(name, 'cone', [H * 0.3, H * 0.2, H * 0.3], [sx * H * 0.21, -H * 0.5, H * 0.12], o.cloak || c, { d: -1 });
      R.add(name, 'ball', [H * 0.15, H * 0.17, H * 0.15], [sx * H * 0.23, -H * 0.58, H * 0.14], o.hand || IVORY, { g: !!o.handGlow });
      if (o.lantern && sx > 0) {
        seg(R, name, [sx * H * 0.23, -H * 0.62, H * 0.16], [sx * H * 0.23, -H * 0.8, H * 0.16], H * 0.03, [70, 66, 70], { h: 1 });
        R.add(name, 'box', [H * 0.2, H * 0.04, H * 0.2], [sx * H * 0.23, -H * 1.05, H * 0.16], [60, 56, 60], { h: 1 });
        R.add(name, 'ball', [H * 0.18, H * 0.24, H * 0.18], [sx * H * 0.23, -H * 0.93, H * 0.16], o.lantern, { g: true });
        R.add(name, 'cone', [H * 0.22, H * 0.1, H * 0.22], [sx * H * 0.23, -H * 0.78, H * 0.16], [60, 56, 60], { h: 1 });
      }
    }
    if (o.wings) wings(R, 'root', H * 0.25, cy + H * 0.2, -H * 0.2, H * 1.1, o.wings, !!o.batWings);
    return R;
  }

  // ── serpents and worms ──
  function serpent(o) {
    const R = Rig(o.base || 'worm');
    const H = o.height || 3, c = o.c, belly = o.belly || light(c, 0.5), acc = o.acc || dark(c, 0.3), n = o.segs || 6;
    R.part('root', null, [0, 0, 0]);
    const w = H * 0.55;
    R.add('root', 'ball', [w, w * 0.9, w * 1.1], [0, w * 0.45, 0], c);
    let prev = 'root';
    for (let i = 0; i < n; i++) {
      const name = 'segs' + i, s = w * (1 - (i + 1) / (n + 2) * 0.75);
      R.part(name, prev, [0, i === 0 ? w * 0.42 : 0, -w * 0.75]);
      R.add(name, 'ball', [s * 1.1, s, w * 1.25], [0, 0, 0], c);
      R.add(name, 'ball', [s * 0.8, s * 0.4, w * 1.0], [0, -s * 0.33, 0], belly);
      R.add(name, 'ball', [s * 0.75, s * 0.35, w * 0.5], [0, s * 0.36, 0], acc);
      if (o.plates) R.add(name, 'cone', [s * 0.4, s * 0.55, s * 0.25], [0, s * 0.45, 0], o.plates, { r: [-20, 0, 0] });
      prev = name;
    }
    R.part('head', 'root', [0, w * (o.rear ? 1.6 : 0.6), w * 0.45]);
    const hs = H * 0.6;
    if (o.maw) {
      R.add('head', 'ball', [hs * 0.72, hs * 0.72, hs * 0.12], [0, 0, hs * 0.78], INK, { h: 1 });
      for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2; R.add('head', 'cone', [hs * 0.09, hs * 0.2, hs * 0.09], [Math.cos(a) * hs * 0.3, Math.sin(a) * hs * 0.3, hs * 0.8], IVORY, { h: 1, r: [0, 0, a / D2R + 90] }); }
    }
    if (o.rear) R.add('root', 'cyl', [w * 0.6, w * 1.3, w * 0.6], [0, w * 1.0, w * 0.3], c, { r: [20, 0, 0] });
    R.add('head', 'ball', [hs, hs * 0.8, hs * 1.1], [0, 0, hs * 0.3], c);
    R.add('head', 'ball', [hs * 0.75, hs * 0.35, hs * 0.85], [0, -hs * 0.25, hs * 0.4], belly);
    if (!o.maw) for (const sx of [-1, 1]) R.add('head', 'cone', [hs * 0.12, hs * 0.28, hs * 0.12], [sx * hs * 0.18, -hs * 0.32, hs * 0.8], IVORY, { d: -1 });
    eyes(R, 'head', hs * 0.3, hs * 0.22, hs * (o.maw ? 0.5 : 0.56), hs * 0.28, o.pupil, { glow: o.glowEyes, skin: c });
    if (o.hood) for (const sx of [-1, 1]) {
      R.add('head', 'ball', [hs * 0.95, hs * 1.2, hs * 0.14], [sx * hs * 0.5, hs * 0.05, -hs * 0.12], o.hood, { h: 1, r: [0, sx * 30, sx * 12] });
      R.add('head', 'ball', [hs * 0.35, hs * 0.35, hs * 0.05], [sx * hs * 0.55, hs * 0.15, -hs * 0.02], o.crest || IVORY, { h: 1, r: [0, sx * 30, 0] });
    }
    if (o.crest) spikes(R, 'head', 3, hs * 0.4, hs * 0.2, -hs * 0.4, hs * 0.5, o.crest);
    if (o.horns) horns(R, 'head', hs * 0.25, hs * 0.35, 0, hs * 0.8, o.horns, 40, 20);
    return R;
  }

  // ── every monster of the game: which design, its colours and its touches ──
  const C = (r, g, b) => [r, g, b];
  const DESIGNS = {
    frostwolf: () => quad({ kind: 'wolf', c: C(226, 236, 248), acc: C(120, 150, 196), sock: C(150, 180, 220), ears: 'pointy', mane: C(186, 210, 240), tail: 3, tailTip: C(150, 180, 220), pupil: C(40, 80, 160), brow: true }),
    g_rimefang: () => quad({ kind: 'wolf', c: C(214, 232, 252), acc: C(90, 130, 190), sock: C(120, 170, 230), ears: 'pointy', mane: C(150, 210, 255), spikes: 5, spikeC: C(170, 230, 255), tail: 3, tailTip: C(170, 230, 255), glowEyes: C(120, 220, 255), bulk: 1.15 }),
    stalker: () => quad({ kind: 'cat', c: C(70, 58, 100), acc: C(40, 30, 60), belly: C(120, 104, 150), ears: 'pointy', tail: 4, tailLen: 0.8, glowEyes: C(190, 120, 255), leg: 0.38, base: 'panther' }),
    lavahound: () => quad({ kind: 'wolf', c: C(60, 48, 52), acc: C(30, 22, 24), belly: C(140, 70, 50), ears: 'pointy', spikes: 5, spikeC: C(255, 110, 40), tail: 3, tailTip: C(255, 120, 40), glowEyes: C(255, 150, 60), horns: 0.7, hornC: C(200, 50, 40) }),
    g_ashmaw: () => quad({ c: C(50, 42, 46), acc: C(26, 20, 22), belly: C(160, 70, 40), ears: 'pointy', spikes: 6, spikeC: C(255, 120, 40), tail: 4, tailTip: C(255, 120, 40), glowEyes: C(255, 160, 60), horns: 0.9, hornC: C(220, 60, 40), wings: C(150, 40, 30), batWings: true, bulk: 1.2 }),
    basilisk: () => quad({ kind: 'lizard', c: C(110, 150, 70), acc: C(70, 100, 50), belly: C(220, 210, 150), leg: 0.3, splay: 0.5, snout: 0.75, spikes: 6, spikeC: C(200, 80, 50), crest: C(220, 90, 60), tail: 4, tailLen: 0.9, tailSpikes: true, base: 'basilisk' }),
    bog: () => quad({ kind: 'lizard', c: C(84, 120, 70), acc: C(50, 76, 46), belly: C(200, 196, 140), leg: 0.24, splay: 0.55, len: 6.5, snout: 1.0, spikes: 7, spikeC: C(60, 90, 50), tail: 4, tailLen: 0.9, tailSpikes: true, wide: 1.2, ears: null, base: 'gator' }),
    g_mothermire: () => quad({ kind: 'lizard', c: C(96, 110, 70), acc: C(60, 70, 46), belly: C(210, 200, 140), leg: 0.24, splay: 0.55, len: 6.5, snout: 1.0, spikes: 7, spikeC: C(160, 200, 90), tail: 4, tailLen: 0.9, tailSpikes: true, wide: 1.3, horns: 0.6, glowEyes: C(190, 255, 120), base: 'gator' }),
    fireimp: () => quad({ kind: 'lizard', c: C(230, 110, 50), acc: C(150, 50, 30), belly: C(255, 210, 120), leg: 0.3, splay: 0.5, snout: 0.6, crest: C(255, 200, 60), tail: 4, tailLen: 0.9, tailTip: C(255, 220, 80), base: 'salamander' }),
    g_pyraxis: () => quad({ kind: 'lizard', c: C(220, 90, 40), acc: C(130, 40, 20), belly: C(255, 200, 110), leg: 0.3, splay: 0.5, snout: 0.6, spikes: 6, spikeC: C(255, 210, 80), horns: 0.8, tail: 4, tailLen: 0.9, tailTip: C(255, 220, 90), bulk: 1.2, glowEyes: C(255, 220, 90), base: 'salamander' }),
    griffin: () => quad({ kind: 'cat', c: C(214, 168, 96), acc: C(150, 110, 60), belly: C(244, 226, 190), beak: C(250, 190, 60), ears: 'pointy', wings: C(240, 236, 226), tail: 3, tailTip: C(150, 110, 60), base: 'griffin' }),
    g_stormbeak: () => quad({ kind: 'cat', c: C(90, 110, 160), acc: C(50, 60, 100), belly: C(220, 226, 240), beak: C(250, 210, 70), crest: C(255, 230, 100), wings: C(170, 190, 240), tail: 3, tailTip: C(255, 230, 100), glowEyes: C(150, 220, 255), bulk: 1.15, base: 'griffin' }),
    golem: () => golem({ c: C(150, 146, 136), acc: C(100, 96, 90), belly: C(176, 172, 160), moss: C(110, 160, 70), cracks: C(255, 210, 100), glowEyes: C(255, 220, 110), shoulders: C(84, 112, 168), hand: C(66, 64, 84), forearm: C(84, 112, 168), fist: 1.2, bulk: 1.1, base: 'golem' }),
    icegolem: () => golem({ plate: C(90, 140, 210), crystals: C(180, 235, 255),  c: C(200, 226, 245), acc: C(130, 170, 210), belly: C(230, 244, 255), cracks: C(140, 230, 255), glowEyes: C(140, 230, 255), shoulders: C(90, 140, 210), hand: C(70, 100, 160), fist: 1.35, bulk: 1.15, base: 'yeti' }),
    magmagolem: () => golem({ plate: C(74, 64, 66), lava: C(255, 120, 40),  c: C(70, 60, 58), acc: C(44, 36, 34), belly: C(90, 70, 60), cracks: C(255, 120, 40), glowEyes: C(255, 150, 50), shoulders: C(50, 44, 46), hand: C(40, 34, 36), forearm: C(150, 60, 40), fist: 1.4, bulk: 1.2, base: 'cindertoad' }),
    crystalgolem: () => golem({ plate: C(84, 70, 140), crystals: C(215, 180, 255),  c: C(130, 110, 190), acc: C(80, 66, 130), belly: C(190, 170, 240), cracks: C(220, 180, 255), glowEyes: C(230, 200, 255), fist: 1.3, base: 'shardback' }),
    g_prismwarden: () => golem({ plate: C(230, 196, 110), crystals: C(235, 200, 255),  c: C(150, 120, 210), acc: C(90, 70, 150), belly: C(210, 190, 250), cracks: C(240, 200, 255), glowEyes: C(250, 220, 255), fist: 1.3, bulk: 1.08, horns: 0.9, hornC: C(220, 180, 255), base: 'shardback' }),
    obsidiangolem: () => golem({ plate: C(76, 66, 92),  c: C(40, 34, 48), acc: C(22, 18, 28), belly: C(70, 60, 84), armour: C(60, 52, 72), cracks: C(200, 90, 255), glowEyes: C(220, 120, 255), helm: C(54, 46, 64), sword: C(150, 140, 170), fist: 1.2, base: 'obknight' }),
    brute: () => biped({ c: C(150, 170, 90), skin: C(150, 170, 90), acc: C(100, 76, 50), belly: C(200, 206, 150), tusks: true, ears: true, hand: C(130, 150, 80), legC: C(110, 80, 50), shoulders: C(120, 90, 60), spiky: true, spikeC: C(220, 214, 196), tabard: C(120, 80, 54), ragged: true, club: C(120, 84, 54), barefoot: true, fist: 1.2, bulk: 1.2, head: 0.29, base: 'brute' }),
    archer: () => biped({ c: C(90, 110, 60), skin: C(120, 160, 80), acc: C(90, 64, 44), belly: C(160, 120, 80), ears: true, legC: C(90, 64, 44), hood: C(70, 100, 56), cape: C(70, 100, 56), capeLow: 0.6, ragged: true, quiver: C(110, 76, 48), bow: C(140, 96, 50), sleeve: C(90, 110, 60), height: 4.5, head: 0.31, eye: 0.32, base: 'archer' }),
    raider: () => biped({ c: C(150, 70, 60), skin: C(220, 170, 130), acc: C(80, 60, 50), armour: C(110, 80, 60), legC: C(70, 56, 50), hood: C(90, 40, 40), tabard: C(130, 50, 46), ragged: true, pouch: C(110, 80, 50), sword: C(200, 200, 210), beard: C(90, 60, 40), height: 5.5, head: 0.27, base: 'bandit' }),
    g_kharr: () => biped({ c: C(140, 60, 50), skin: C(210, 160, 120), acc: C(60, 44, 36), armour: C(90, 70, 70), shoulders: C(70, 60, 64), spiky: true, spikeC: C(230, 200, 140), legC: C(60, 46, 40), cape: C(160, 30, 36), ragged: true, fur: C(120, 100, 80), tabard: C(150, 36, 40), emblem: C(240, 200, 90), sword: C(220, 220, 230), greatsword: true, swordGlow: C(255, 140, 60), horns: 0.75, crown: C(200, 170, 90), crownGem: C(255, 120, 60), beard: C(80, 50, 36), height: 7, head: 0.26, bulk: 1.25, base: 'bandit' }),
    skeleton: () => biped({ c: C(236, 230, 214), skin: C(240, 236, 222), acc: C(150, 146, 136), ribs: C(250, 246, 236), skull: true, shoulders: C(110, 116, 130), legC: C(220, 214, 200), shin: C(220, 214, 200), barefoot: true, glowEyes: C(120, 220, 255), sword: C(180, 186, 200), shield: C(120, 90, 60), shieldRim: C(150, 150, 160), tabard: C(70, 70, 110), ragged: true, bulk: 0.8, base: 'skknight' }),
    g_bonetyrant: () => biped({ c: C(230, 222, 200), skin: C(236, 230, 214), acc: C(140, 130, 116), ribs: C(250, 246, 236), skull: true, shoulders: C(80, 60, 100), spiky: true, spikeC: C(236, 230, 214), legC: C(214, 206, 190), shin: C(214, 206, 190), barefoot: true, glowEyes: C(170, 120, 255), sword: C(170, 150, 200), greatsword: true, swordGlow: C(190, 130, 255), cape: C(70, 40, 100), ragged: true, fur: C(50, 40, 60), tabard: C(80, 50, 110), ragged2: true, crown: C(220, 190, 110), crownGem: C(190, 120, 255), horns: 0.9, bulk: 1.1, height: 9, base: 'skknight' }),
    mummy: () => biped({ c: C(220, 204, 166), skin: C(220, 204, 166), acc: C(150, 130, 100), wraps: C(200, 184, 146), legC: C(200, 184, 146), shin: C(200, 184, 146), barefoot: true, collar: C(230, 190, 80), tabard: C(60, 90, 150), ragged: true, emblem: C(230, 190, 80), glowEyes: C(120, 255, 170), bulk: 0.9, base: 'mummy' }),
    oakheart: () => biped({ c: C(120, 84, 52), skin: C(120, 84, 52), acc: C(80, 56, 36), belly: C(160, 120, 80), canopy: C(90, 170, 70), legC: C(100, 70, 44), shin: C(90, 62, 40), barefoot: true, belt: C(90, 150, 70), hand: C(100, 70, 44), twigs: true, moss: C(110, 180, 80), blooms: C(255, 200, 220), bulk: 1.15, height: 9, base: 'treant' }),
    g_thornwood: () => biped({ c: C(100, 70, 46), skin: C(100, 70, 46), acc: C(64, 44, 30), canopy: C(70, 150, 70), legC: C(84, 58, 38), shin: C(76, 52, 34), barefoot: true, belt: C(60, 120, 60), hand: C(84, 58, 38), twigs: true, backSpikes: true, spikeC: C(150, 200, 80), glowEyes: C(190, 255, 120), heart: C(190, 255, 120), cracks: C(190, 255, 120), blooms: C(230, 120, 255), crown: C(120, 180, 70), crownGem: C(200, 255, 120), bulk: 1.3, height: 10, base: 'snapjaw' }),
    vinehorror: () => biped({ scythes: C(190, 230, 110), bulk: 0.8, arm: 0.36, c: C(80, 140, 70), skin: C(80, 140, 70), acc: C(50, 90, 46), belly: C(170, 210, 120), armClaws: true, legC: C(60, 100, 50), horns: 0.8, hornC: C(200, 230, 120), tail: true, base: 'mantis' }),
    shroomling: () => biped({ c: C(240, 230, 210), skin: C(240, 230, 210), acc: C(170, 150, 130), cap: C(210, 70, 70), legC: C(220, 206, 186), barefoot: true, belt: C(120, 160, 80), height: 4, head: 0.36, base: 'shroomfolk' }),
    sporebeast: () => biped({ c: C(200, 180, 210), skin: C(200, 180, 210), acc: C(120, 100, 140), cap: C(140, 80, 170), spots: C(220, 255, 150), legC: C(170, 150, 180), barefoot: true, height: 9, head: 0.33, bulk: 1.3, fist: 1.3, base: 'mycogiant' }),
    g_sporemother: () => biped({ c: C(210, 190, 220), skin: C(210, 190, 220), acc: C(120, 90, 140), cap: C(170, 70, 190), spots: C(240, 160, 255), legC: C(180, 160, 190), barefoot: true, cape: C(120, 60, 140), ragged: true, capeLow: 0.1, heart: C(240, 160, 255), staff: C(110, 80, 60), staffGem: C(240, 160, 255), height: 11, head: 0.34, bulk: 1.4, fist: 1.3, glowEyes: C(240, 160, 255), base: 'mycogiant' }),
    skyguard: () => biped({ c: C(200, 206, 225), skin: C(230, 232, 240), acc: C(150, 156, 180), armour: C(200, 206, 225), helm: C(210, 214, 232), plume: C(80, 120, 220), glowEyes: C(150, 210, 255), wings: C(240, 244, 255), tabard: C(70, 110, 210), emblem: C(240, 220, 120), staff: C(220, 190, 90), staffGem: C(150, 220, 255), base: 'galesentinel' }),
    sentinel: () => biped({ c: C(220, 214, 190), skin: C(230, 224, 200), acc: C(160, 140, 90), armour: C(236, 210, 130), helm: C(240, 220, 150), plume: C(200, 60, 60), glowEyes: C(255, 240, 170), wings: C(250, 244, 220), sword: C(240, 236, 220), shield: C(200, 60, 60), shieldRim: C(240, 210, 120), tabard: C(200, 60, 60), emblem: C(250, 230, 150), halo: C(255, 230, 140), bulk: 1.1, base: 'sentinel' }),
    g_seraph: () => biped({ c: C(230, 224, 200), skin: C(240, 234, 210), acc: C(170, 150, 100), armour: C(245, 220, 140), helm: C(250, 230, 160), plume: C(255, 240, 200), glowEyes: C(255, 250, 200), wings: C(255, 250, 235), sword: C(250, 246, 230), greatsword: true, swordGlow: C(255, 240, 160), tabard: C(250, 246, 236), emblem: C(255, 220, 120), emblemGlow: true, crown: C(255, 220, 120), crownGem: C(255, 250, 200), halo: C(255, 240, 160), spiky: true, bulk: 1.2, height: 10, base: 'sentinel' }),
    boss: () => biped({ c: C(60, 40, 70), skin: C(90, 80, 100), acc: C(40, 26, 46), armour: C(70, 54, 86), helm: C(60, 48, 74), glowEyes: C(255, 80, 80), horns: 1.1, hornC: C(230, 200, 120), sword: C(200, 196, 210), greatsword: true, swordGlow: C(255, 70, 70), guard: C(200, 170, 100), crown: C(220, 180, 90), crownGem: C(255, 60, 60), cape: C(110, 20, 40), capeLining: C(40, 10, 20), ragged: true, capeLow: 0.05, fur: C(60, 50, 60), tabard: C(110, 20, 40), emblem: C(230, 190, 100), shoulders: C(110, 86, 120), spiky: true, spikeC: C(230, 200, 120), bulk: 1.2, height: 9, base: 'boss' }),
    seabrute: () => biped({ fins: C(240, 120, 90), fishMouth: true, c: C(70, 130, 160), skin: C(70, 130, 160), acc: C(40, 80, 110), belly: C(200, 230, 230), legC: C(60, 110, 140), barefoot: true, belt: C(60, 120, 80), tabard: C(60, 130, 90), ragged: true, backSpikes: true, spikeC: C(240, 120, 90), armClaws: true, toeClaws: true, fist: 1.3, bulk: 1.3, head: 0.25, base: 'spinefish' }),
    spider: () => bug({ c: C(70, 50, 100), acc: C(40, 28, 60), shell: C(80, 56, 116), marking: C(230, 60, 70), fangs: C(240, 230, 220), extraEyes: C(255, 80, 90), legs: 8 }),
    junglespider: () => bug({ c: C(50, 110, 60), acc: C(30, 60, 36), shell: C(60, 130, 70), marking: C(250, 200, 60), fangs: C(240, 230, 220), extraEyes: C(255, 220, 80), legs: 8, base: 'snapjaw' }),
    cavespider: () => bug({ c: C(90, 80, 76), acc: C(56, 50, 46), shell: C(110, 100, 94), shellShine: true, legs: 6, abdomen: 0.9, base: 'rollbug' }),
    scorpion: () => bug({ c: C(220, 150, 70), acc: C(150, 90, 40), shell: C(230, 160, 80), legs: 6, pincers: 1, claw: C(200, 120, 50), stinger: C(150, 60, 40), abdomen: 0.8, base: 'scorpion' }),
    crab: () => bug({ c: C(230, 100, 80), acc: C(160, 60, 50), shell: C(240, 120, 90), shellShine: true, legs: 6, pincers: 1.3, claw: C(240, 110, 80), abdomen: 0.7, base: 'reefcrab' }),
    g_kragmaw: () => bug({ c: C(200, 80, 70), acc: C(120, 40, 36), shell: C(150, 70, 90), shellShine: true, legs: 6, pincers: 1.5, claw: C(230, 100, 80), abdomen: 0.8, height: 3.5, glowEyes: C(120, 255, 220), base: 'reefcrab' }),
    mirebeetle: () => bug({ beetle: true, legReach: 0.34, c: C(60, 90, 60), acc: C(36, 54, 36), shell: C(70, 120, 80), shellShine: true, horn: C(200, 190, 140), legs: 6, abdomen: 1.1, base: 'beetle' }),
    crystalbeetle: () => bug({ beetle: true, legReach: 0.34, c: C(110, 90, 170), acc: C(70, 56, 110), shell: C(150, 120, 220), shellShine: true, horn: C(220, 190, 255), legs: 6, abdomen: 1.1, glowEyes: C(230, 200, 255), base: 'resonator' }),
    greenslime: () => slime({ c: C(110, 220, 90), inside: ['ball', C(80, 170, 60)] }),
    frostslime: () => slime({ c: C(170, 220, 250), inside: ['gem', C(220, 245, 255)], crown: C(220, 245, 255), base: 'frostmoth' }),
    wisp: () => spirit({ c: C(170, 120, 255), glow: C(220, 190, 255), orbs: 3 }),
    swampwisp: () => spirit({ c: C(120, 200, 90), glow: C(200, 255, 140), orbs: 3, base: 'bloodfly' }),
    shardwisp: () => spirit({ c: C(200, 170, 255), glow: C(240, 220, 255), orbs: 4, base: 'prismeye' }),
    stormwisp: () => spirit({ c: C(120, 170, 255), glow: C(210, 230, 255), orbs: 3, base: 'jelly' }),
    ghost: () => spirit({ c: C(200, 210, 230), cloak: C(150, 160, 190), glowEyes: C(140, 230, 255), lantern: C(140, 230, 255), arms: true, orbs: 0, base: 'banshee' }),
    cinderimp: () => spirit({ c: C(80, 60, 60), cloak: C(60, 46, 46), sash: C(255, 120, 40), glowEyes: C(255, 140, 50), arms: true, hand: C(255, 140, 60), handGlow: true, orbs: 2, orbC: null, base: 'ashwraith' }),
    gravebat: () => spirit({ c: C(80, 70, 100), cloak: C(60, 50, 80), glowEyes: C(150, 255, 160), lantern: C(150, 255, 160), arms: true, orbs: 3, wings: C(70, 60, 90), batWings: true, base: 'gravecaller' }),
    emberelem: () => spirit({ c: C(255, 120, 40), glow: C(255, 190, 80), rocks: C(70, 56, 52), orbs: 3, base: 'elemental' }),
    stormelem: () => spirit({ c: C(120, 160, 255), glow: C(200, 230, 255), rocks: C(90, 100, 130), orbs: 3, base: 'stormsprite' }),
    imp: () => spirit({ c: C(220, 90, 70), glow: C(255, 200, 100), orbs: 0, devil: true }),
    duskbat: () => bird({ c: C(90, 70, 110), belly: C(150, 130, 170), ears: true, fangs: true, bat: true, wingC: C(110, 80, 130), legC: C(60, 46, 70), span: 1.8, base: 'bat' }),
    shellback: () => bird({ c: C(110, 80, 70), headC: C(220, 120, 110), belly: C(190, 170, 150), beak: C(240, 220, 160), wingC: C(90, 66, 58), span: 1.9, height: 3.5, base: 'vulture' }),
    sandwyrm: () => serpent({ maw: true, c: C(210, 170, 110), acc: C(170, 130, 80), belly: C(240, 220, 170), plates: C(150, 110, 70), horns: C(240, 230, 210), segs: 7 }),
    g_sekhmara: () => serpent({ c: C(220, 180, 90), acc: C(170, 120, 60), belly: C(250, 230, 170), plates: C(120, 80, 50), horns: C(250, 220, 120), segs: 8, height: 4.5, glowEyes: C(255, 230, 120) }),
    naga: () => serpent({ c: C(60, 150, 140), acc: C(40, 100, 100), belly: C(220, 230, 190), hood: C(50, 110, 120), crest: C(240, 200, 90), segs: 6, rear: true, base: 'naga' }),
  };

  // ── a boss's regalia, added over its design: a crown of points with a burning gem on the head,
  // an armoured saddle with glowing runes down the spine, gold bands round a serpent's coils ──
  const REGAL = {
    g_rimefang: { crown: C(170, 230, 255), plate: C(90, 130, 190), glow: C(170, 230, 255) },
    g_pyraxis: { crown: C(255, 210, 80), plate: C(120, 40, 20), glow: C(255, 200, 80) },
    g_mothermire: { crown: C(170, 210, 100), plate: C(70, 80, 50), glow: C(190, 255, 120) },
    g_stormbeak: { crown: C(255, 230, 100), plate: C(60, 70, 120), glow: C(200, 230, 255) },
    g_ashmaw: { crown: C(70, 56, 56), plate: C(40, 34, 36), glow: C(255, 130, 40) },
    g_sekhmara: { crown: C(250, 210, 90), bands: C(250, 210, 90), glow: C(80, 160, 255) },
    g_kragmaw: { crown: C(240, 150, 130), plate: C(120, 50, 60), glow: C(120, 255, 220) },
    g_prismwarden: { crown: C(240, 210, 120), glow: C(240, 200, 255) },
  };
  const vol = s => s.s[0] * s.s[1] * s.s[2];
  const biggest = p => p && p.shapes.reduce((b, s) => (!b || vol(s) > vol(b) ? s : b), null);
  function regalia(R, g) {
    const hb = biggest(R.by.head), bb = biggest(R.by.root);
    if (hb && g.crown) {
      const w = Math.max(hb.s[0], hb.s[2]) * 0.62, cy = hb.p[1] + hb.s[1] * 0.46, cz = hb.p[2] - hb.s[2] * 0.08;
      R.add('head', 'cyl', [w, w * 0.2, w], [0, cy, cz], g.crown);
      for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2; R.add('head', 'cone', [w * 0.2, w * (i % 2 ? 0.34 : 0.55), w * 0.2], [Math.sin(a) * w * 0.44, cy + w * 0.22, cz + Math.cos(a) * w * 0.44], g.crown, { r: [Math.cos(a) * -14, 0, Math.sin(a) * 14] }); }
      R.add('head', 'gem', [w * 0.2, w * 0.3, w * 0.14], [0, cy + w * 0.02, cz + w * 0.5], g.glow, { g: true });
    }
    if (bb && g.plate) {
      const [x, y, z] = bb.p, [sx, sy, sz] = bb.s;
      R.add('root', 'ball', [sx * 0.9, sy * 0.4, sz * 0.62], [x, y + sy * 0.36, z], g.plate);
      R.add('root', 'cyl', [sx * 0.95, sy * 0.06, sx * 0.95], [x, y + sy * 0.24, z], g.crown || dark(g.plate, 0.3));
      for (let i = 0; i < 3; i++) R.add('root', 'gem', [sx * 0.14, sy * 0.2, sx * 0.14], [x, y + sy * 0.55, z + sz * (0.18 - i * 0.18)], g.glow, { g: true });
    }
    if (g.bands) for (const p of R.parts) if (/^segs\d/.test(p.name)) {
      const b = biggest(p); if (!b) continue;
      const w = Math.max(b.s[0], b.s[1]) * 1.02;
      R.add(p.name, 'ring', [w, b.s[2] * 0.18, w], b.p, g.bands, { r: [90, 0, 0], h: 1 });
      R.add(p.name, 'gem', [w * 0.16, w * 0.22, w * 0.12], [b.p[0], b.p[1] + w * 0.48, b.p[2]], g.glow, { g: true });
    }
    return R;
  }

  return function design(name) { const f = DESIGNS[name]; if (!f) return null; const R = f(); return REGAL[name] ? regalia(R, REGAL[name]) : R; };
};
