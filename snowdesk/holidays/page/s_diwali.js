;(() => {
const N = PACK.pos.groups.length, lamps = PACK.pos.groups.map((g, i) => ({ g, q: P2('d' + i), on: 0, want: 0, s: rnd() * 99 })), LW = 96, LH = 54, FS_ = 1024, RR = 1.17, CC = [0, 1.95], petals = [];
const COL = { white: [.86, .84, .80], yellow: [.95, .58, .02], orange: [.93, .22, .008], pink: [.82, .022, .20], red: [.60, .010, .012], teal: [.01, .36, .34], green: [.05, .36, .03], purple: [.22, .022, .40], blue: [.02, .10, .56] }, HUES = ['pink', 'orange', 'yellow', 'teal', 'purple', 'green', 'white', 'blue', 'red'];
const bowls = [.215, 1.56]; let map0, map1, W0, buf0, buf1, dirty = 1, floor, PR, grains = [], hue = 0, script = [], sp = 0, spd = 1, fade = 0, hold = 0, last = null, poured = 0, idle = 0, kind = 0;
const VP = `#version 300 es
layout(location=0) in vec4 a;layout(location=1) in vec4 b;out vec2 e;out vec4 c;const vec2 q[4]=vec2[4](vec2(-1),vec2(1,-1),vec2(-1,1),vec2(1));void main(){vec2 g=q[gl_VertexID];e=g*1.3;c=b;vec2 p=a.xy+a.z*g*1.3;gl_Position=vec4(p,0,1);}`, FP = `#version 300 es
precision highp float;in vec2 e;in vec4 c;out vec4 o;void main(){float d=length(e);float a=smoothstep(1.28,.62,d)*c.a;o=vec4(c.rgb*a,a);}`;
// powder at floor point (x, y) counted from the middle, size r in metres
const grain = (x, y, r, c, a = 1) => { if (hyp(x, y) < RR + .02) grains.push([x / 1.25, y / 1.25, r / 1.25, 0, c[0], c[1], c[2], a]); };
const sym = (n, a, r, s, c, mir = 1) => { for (let k = 0; k < n; k++) { const b = k / n * TAU; grain(r * Math.cos(a + b), r * Math.sin(a + b), s, c); if (mir && a) grain(r * Math.cos(b - a), r * Math.sin(b - a), s, c); } };
/* patterns are poured a little at a time, all the way round at once, the way several people make one together */
function pattern(k) {
  const S_ = [], P = (f, n) => { for (let i = 0; i <= n; i++) S_.push(() => f(i / n)); }, [a, b, c, d, e] = [['pink', 'orange', 'yellow', 'teal', 'purple'], ['purple', 'pink', 'white', 'orange', 'green'], ['orange', 'red', 'yellow', 'blue', 'pink'], ['teal', 'yellow', 'pink', 'white', 'blue']][k % 4].map(n => COL[n]), w = COL.white, n1 = [8, 10, 12, 8][k % 4], n2 = [16, 10, 12, 16][k % 4];
  const ring = (r, s, col) => P(t => { const m = 12; for (let j = 0; j < 3; j++) sym(m, (t + j / 1) * TAU / m, r, s, col, 0); }, 14);
  const petal = (n, r0, r1, wd, col, off = 0) => P(t => { const r = mix(r0, r1, t), s = wd * Math.sin(Math.PI * Math.min(.985, t ** .8 * .94 + .05)); sym(n, off, r, Math.max(.006, s), col, 0); if (off === 0) return; }, 26);
  const outline = (n, r0, r1, wd, col, s = .0105, off = 0) => P(t => { const r = mix(r0, r1, t), h = wd * Math.sin(Math.PI * Math.min(.985, t ** .8 * .94 + .05)) * 1.06, a = Math.atan2(h, r); for (let q = 0; q < n; q++) { const z = off + q / n * TAU; for (const m of [-1, 1]) { grain(r * Math.cos(z + a * m), r * Math.sin(z + a * m), s, col); } } }, 46);
  const dots = (n, r, s, col, off = 0) => P(t => sym(n, off, r, s * t, col, 0), 4);
  P(t => grain(0, 0, .075 * t, c), 5); P(t => sym(n1, t * TAU / n1, .088, .011, w, 0), 5);
  petal(n1, .10, .34, .058, a); outline(n1, .10, .345, .058, w); ring(.385, .016, c); ring(.418, .009, w); const o2 = Math.PI / n2;
  if (k % 2 === 0) { petal(n2, .44, .70, .052, b, o2); outline(n2, .44, .705, .052, w, .0095, o2); dots(n2, .74, .020, d); ring(.80, .015, e); ring(.832, .009, w); petal(n1, .86, 1.12, .125, d, Math.PI / n1); outline(n1, .86, 1.125, .125, w, .011, Math.PI / n1); petal(n1, .90, 1.05, .055, c, Math.PI / n1); dots(n1, 1.06, .036, a); dots(n1, .93, .024, c); }
  else { P(t => { for (let q = 0; q < n2; q++) { const z = q / n2 * TAU; for (const m of [-1, 1]) grain((.46 + .20 * t) * Math.cos(z + m * t * TAU / n2 * .5), (.46 + .20 * t) * Math.sin(z + m * t * TAU / n2 * .5), .013, w); } }, 30); petal(n2, .45, .62, .030, d); dots(n2, .60, .026, b, o2); ring(.70, .020, a); ring(.742, .009, w); petal(n1 * 2, .76, .94, .060, b, Math.PI / n1 / 2); outline(n1 * 2, .76, .945, .060, w, .0095, Math.PI / n1 / 2); dots(n1 * 2, .97, .022, c); ring(1.03, .017, e); P(t => { const m = n1 * 3; for (let q = 0; q < m; q++) { const z = (q + t) / m * TAU, r = 1.065 + .045 * Math.sin(t * Math.PI); grain(r * Math.cos(z), r * Math.sin(z), .0105, w); } }, 14); dots(n1 * 3, 1.075, .017, a, Math.PI / n1 / 3); }
  return S_;
}
const spot = p => { const f = onFloor(p.x, p.y, 0); return f ? [f[0] - CC[0], f[1] - CC[1]] : null; }, lampAt = p => { let b = null, bd = .034; for (const l of lamps) { const d = hyp(p.x - l.q[0][0], (p.y - l.q[0][1] - .004) * 1.1); if (d < bd) { bd = d; b = l; } } return b; };
const wave = (f, o = [AR / 2, .8]) => lamps.map(l => [hyp(l.q[0][0] - o[0], (l.q[0][1] - o[1]) * 2), l]).forEach(([d, l]) => at(d * 2.6, () => f(l)));
SCENE({ pack: PACK, focus: [.5, .72], hint: 'Pour colored powder on the floor with your mouse. Click a lamp, the floor or the flower bowls', wind: 0,
  glsl: `uniform sampler2D bg,l0,l1,l2,sm,fl,m0,m1;uniform float S0,S1,S2,S3;uniform float K[8];uniform vec3 cp,cx,cy,cz;uniform vec2 cf;uniform float hush;
vec3 scene(vec2 u,vec2 i){vec3 q0=L(bg,i)*S0*1.2;vec3 a=L(l0,i)*S1,b=L(l1,i)*S2,d=L(l2,i)*S3;vec4 A=texture(m0,i),B=texture(m1,i);float all=a.r*K[0]*A.r+a.g*K[1]*A.g+a.b*K[2]*A.b+b.r*K[3]*A.a+b.g*K[4]*B.r+b.b*K[5]*B.g+d.r*K[6]*B.b+d.g*K[7]*B.a;vec3 hu=hue(sm,i);vec3 c=q0+hu*all*3.2;
vec2 k=vec2(u.x-AR*.5,.5-u.y)/(cf.x*AR);vec3 r=cx*k.x+cy*k.y-cz;if(r.z<-.01){float h=-cp.z/r.z;vec2 f=cp.xy+r.xy*h-vec2(0.,1.95);float rr=length(f);if(rr<1.19){vec2 w=f/1.25*.5+.5;vec4 p=texture(fl,w);if(p.a>.02){float n=vn(f*420.)*.55+vn(f*170.)*.45;float al=smoothstep(.30,.62,p.a+(n-.5)*.42);vec3 pc=p.rgb/max(p.a,.001);vec2 e=vec2(1./1024.,0.);float gx=texture(fl,w+e.xy).a-texture(fl,w-e.xy).a,gy=texture(fl,w+e.yx).a-texture(fl,w-e.yx).a;vec2 o=f/max(rr,.01);float rim=dot(vec2(gx,gy),-o);
vec3 li=vec3(dot(q0,vec3(.333)))*vec3(.80,.90,1.2)*4.6+vec3(1.,.70,.42)*all*7.2;li=li/max(.55+.45*smoothstep(.0,.9,vn(f*30.)),.5);vec3 pw=pc*li*(.72+.55*n)*(1.+clamp(rim*.55,-.45,.7));c=mix(c,pw,al*.96);}}}
vec4 S=spr(u,0.);c=c*(1.-S.a)+S.rgb;return c+glows(u)*vec3(1.,.74,.48)*1.5;}`,
  uniforms: () => { const c = E.pos._cam, K = new Float32Array(8); for (let g = 0; g < 8; g++) K[g] = 1 + .035 * Math.sin(E.time * 7.3 + g * 2.1) + .03 * Math.sin(E.time * 12.1 + g * 5.3) + .02 * Math.sin(E.time * 2.7 + g); return { S0: E.sc.bg, S1: E.sc.l0, S2: E.sc.l1, S3: E.sc.l2, K, cp: c.pos, cx: c.x, cy: c.y, cz: c.z, cf: [c.f, 0] }; },
  targets: () => ({ fl: floor.t, m0: map0, m1: map1 }),
  init() {
    const mk = () => { const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, LW, LH, 0, gl.RGBA, gl.UNSIGNED_BYTE, null); for (const [q, w] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, q, w); return t; }; map0 = mk(); map1 = mk(); buf0 = new Uint8Array(LW * LH * 4); buf1 = new Uint8Array(LW * LH * 4);
    W0 = lamps.map(l => { const o = new Float32Array(LW * LH); for (let y = 0; y < LH; y++) for (let x = 0; x < LW; x++) { const dx = (x + .5) / LW * AR - l.q[2][0], dy = ((y + .5) / LH - l.q[2][1]) * (l.q[2][1] > .7 ? 1.9 : 1.2); o[y * LW + x] = 1 / (dx * dx + dy * dy + .0011) ** 1.25; } return o; }); this.tot = Array.from({ length: 8 }, () => new Float32Array(LW * LH)); lamps.forEach((l, i) => { const t = this.tot[l.g], w = W0[i]; for (let k = 0; k < t.length; k++) t[k] += w[k]; });
    floor = target(FS_, FS_, true, gl.RGBA8); PR = prog(VP, FP); at(.4, () => wave(l => { l.want = 1; })); script = pattern(kind); const n = script.length * .62 | 0; for (; sp < n; sp++) script[sp]();
  },
  relight() { const sum = Array.from({ length: 8 }, () => new Float32Array(LW * LH)); lamps.forEach((l, i) => { if (l.on < .003) return; const s = sum[l.g], w = W0[i], o = l.on; for (let k = 0; k < s.length; k++) s[k] += w[k] * o; }); for (let g = 0; g < 8; g++) { const B = g < 4 ? buf0 : buf1, s = sum[g], t = this.tot[g], o = g % 4; for (let k = 0; k < s.length; k++) B[k * 4 + o] = 255 * s[k] / (t[k] || 1); } for (const [t, b] of [[map0, buf0], [map1, buf1]]) { gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, LW, LH, gl.RGBA, gl.UNSIGNED_BYTE, b); } },
  step(dt) {
    for (const l of lamps) { const o = l.on; l.on += (l.want - l.on) * Math.min(1, dt * (l.want ? 3.4 : 9)); if (Math.abs(l.want - l.on) < .004) l.on = l.want; if (o !== l.on) dirty = 1; } if (dirty) { this.relight(); dirty = 0; }
    const live = E.m.in && E.time - E.m.moved < 3; idle = live && last ? 0 : idle + dt;
    if (sp < script.length) { if (idle > 1.5 || !poured) { spd += dt * 21; while (spd > 1 && sp < script.length) { spd--; script[sp++](); } if (sp >= script.length) hold = 0; } } else if (!fade) { hold += dt; if (hold > 75 && idle > 45) this.clean(); }
    if (fade > 0) { fade -= dt; if (fade <= 0) { fade = 0; script = pattern(++kind); sp = 0; poured = 0; } }
    for (let i = petals.length; i--;) { const p = petals[i]; p.age += dt; if (p.down) { if (p.age > 40) { p.a -= dt * .5; if (p.a <= 0) petals.splice(i, 1); } continue; } p.vz -= 5 * dt; const f = Math.exp(-dt * 2.1); p.vx *= f; p.vy *= f; p.vz *= Math.exp(-dt * 2.6); p.X += (p.vx + Math.sin(p.age * 5 + p.s) * .22) * dt; p.Y += (p.vy + Math.cos(p.age * 4 + p.s) * .16) * dt; p.Z += p.vz * dt; p.r += p.vr * dt; if (p.Z < .012) { p.Z = .012; p.down = 1; } }
    if (grains.length || fade) { gl.bindFramebuffer(gl.FRAMEBUFFER, floor.f); gl.viewport(0, 0, FS_, FS_); gl.enable(gl.BLEND); if (fade) { const k = Math.exp(-dt * 2.4); gl.useProgram(P.fade.p); gl.blendColor(k, k, k, k); gl.blendFunc(gl.ZERO, gl.CONSTANT_COLOR); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); if (fade < .1) { gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); } } gl.useProgram(PR.p); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); while (grains.length) { const L_ = grains.splice(0, 6000); for (let i = 0; i < L_.length; i++) A.set(L_[i], i * 8); bind(L_.length, 2); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, L_.length); off(); } gl.bindTexture(gl.TEXTURE_2D, floor.t); gl.generateMipmap(gl.TEXTURE_2D); }
  },
  clean() { fade = 2.2; for (let i = 0; i < 26; i++) { const a = rnd() * TAU, r = U(.1, 1.1), [x, y] = project(CC[0] + r * Math.cos(a), CC[1] + r * Math.sin(a), .03); puff(x, y, U(.03, .06), .10, U(-.03, .03), U(-.03, 0), { c: COL[pick(HUES)].map(v => v * .16), life: U(2, 3.5) }); } },
  draw() {
    for (const p of petals) { const [x, y, d] = project(p.X, p.Y, p.Z), k = E.pos._cam.f * AR / d * p.z, f = p.down ? .55 : Math.cos(p.age * 6 + p.s) * .6 + .2, c = Math.cos(p.r), s = Math.sin(p.r), b = .30 * p.b, l = p.c; quad(x, y, k * c, k * s * .6, -k * s * f, k * c * f, E.pos.atlas[p.k], [l[0] * b, l[1] * b, l[2] * b], p.a); }
    lamps.forEach((l, i) => { if (l.on > .03) { const h = Math.max(.012, (l.q[0][1] - l.q[1][1]) * 2.5); flame(l.q[0][0], l.q[0][1] + h * .13, h * (.3 + .7 * l.on), i + 1, Math.min(1, l.on * 1.5)); } });
  },
  move(p, ox, oy) {
    const l = lampAt(p); if (l && !l.want) l.want = 1; const f = spot(p), g = spot({ x: ox, y: oy }); if (!f || !g || hyp(f[0], f[1]) > RR) { last = null; return; } const n = clamp(Math.ceil(hyp(f[0] - g[0], f[1] - g[1]) / .010), 0, 60), c = COL[HUES[hue % HUES.length]]; last = f; poured = 1;
    for (let i = 1; i <= n; i++) { const x = mix(g[0], f[0], i / n), y = mix(g[1], f[1], i / n), r = hyp(x, y), a = Math.atan2(y, x); for (let k = 0; k < 8; k++) for (const m of [1, -1]) { const b = k / 8 * TAU + a * m; grain(r * Math.cos(b), r * Math.sin(b), U(.010, .017), c, .9); } }
  },
  bowl: p => p.y > .60 && p.y < .80 && (Math.abs(p.x - bowls[0]) < .13 || Math.abs(p.x - bowls[1]) < .13),
  toss(x, n = 16) { const X = x < AR / 2 ? -1.95 : 1.95; for (let i = 0; i < n; i++) at(i * .02, () => { if (petals.length > 150) petals.shift(); const a = U(-.9, .9) + (X < 0 ? 0 : Math.PI), v = U(.8, 3); petals.push({ X: X + U(-.15, .15), Y: 2.35 + U(-.15, .15), Z: .14, vx: Math.cos(a) * v, vy: Math.sin(a) * v - .3, vz: U(3, 5.6), age: 0, s: rnd() * 99, r: rnd() * TAU, vr: U(-5, 5), z: U(.030, .046), k: pick(['p0', 'p1', 'p2', 'p3']), b: U(.6, 1.1), a: 1, c: pick([[2.0, 26, 3], [2.2, 48, 4], [2.0, 14, 2]]) }); }); },
  hot(p) { return lampAt(p) || this.bowl(p) || !!(spot(p) && hyp(...spot(p)) < RR); },
  press(p) {
    const l = lampAt(p); if (l) { l.want = l.want && l.on > .9 ? 0 : 1; if (!l.want) puff(l.q[0][0], l.q[0][1] - .01, .008, .14, 0, -.03, { c: [.10, .09, .09], up: .03, life: 3.5 }); return 'lamp'; } if (this.bowl(p)) { this.toss(p.x); return 'petals'; }
    const f = spot(p); if (f && hyp(...f) < RR) { hue++; const r = hyp(...f), a = Math.atan2(f[1], f[0]), c = COL[HUES[hue % HUES.length]]; if (r < .16) { this.clean(); return 'new'; } const w = COL[HUES[(hue + 4) % HUES.length]]; for (let k = 0; k <= 10; k++) at(k * .035, () => { for (let q = 0; q < 8; q++) { const z = q / 8 * TAU + a, X = r * Math.cos(z), Y = r * Math.sin(z); for (let j = 0; j < 7; j++) { const b = j / 7 * TAU + z, d = .055 * k / 10; grain(X + d * Math.cos(b), Y + d * Math.sin(b), .020 * k / 10 + .004, c); } grain(X, Y, .020, w); } }); poured = 1; return 'flower'; }
    const any = lamps.filter(l => l.want).length > N * .5; wave(l => { l.want = any ? 0 : 1; }, [p.x, p.y]); if (any) at(5, () => wave(l => { l.want = 1; })); return 'wave';
  },
  probe: () => ({ lit: lamps.filter(l => l.want).length, N, sp, n: script.length, hue, fade })
});

})();
