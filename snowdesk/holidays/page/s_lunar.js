;(() => {
const bits = [], hz = P2("hz")[0][1], fire = P2('fire'), lans = [], UV = n => E.pos.atlas[n], col = { x: fire[0][0], top: 0, bot: fire[1][1] };
const cr = { state: 'ready', y: 0, t: 0, fl: 0, back: 0 }; let next = 6, warm = 1, want = 1;
// each lantern floats in the real space of the picture: x sideways, z away from us, y up; water is at height 0
function release(x, z, y = .2, slow) { if (lans.length > 26) lans.shift(); lans.push({ X: x, Z: z, Y: y, v: 0, up: U(.9, 1.25), s: rnd() * 99, a: 0, age: 0, h: z < 12 ? U(.9, 1.05) : 1.05, w: slow || 0 }); }
SCENE({ pack: PACK, focus: [.6, .5], hint: 'Click the lake or sky to let a lantern go. Click the red firecrackers to light them', wind: .003,
  glsl: `uniform sampler2D bg,warm,fl,mk;uniform float S0,S1,S2,wk,fk,gone,burnY;uniform vec4 col;uniform float hy;
#ifdef H_ns
uniform sampler2D ns,nw;uniform float S3,S4;
#endif
vec3 scene(vec2 u,vec2 i){vec4 m=texture(mk,i);float water=smoothstep(.5,.9,m.r);vec2 nn=vec2(0),j=i;
if(water>0.){float z=1./max(u.y-hy,.010);vec2 w=vec2((u.x-AR*.5)*z,z)*vec2(1.3,1.8);nn=vec2(vn(w+vec2(t*.18,t*.35))+.5*vn(w*2.6-vec2(t*.3,-t*.5)),vn(w*1.2+vec2(7.-t*.2,t*.4))+.5*vn(w*3.+vec2(t*.4,3.)))-.75;float k=smoothstep(hy,1.,u.y);vec2 g=i+nn*vec2(.0008+.004*k,.0016+.010*k);if(texture(mk,g).r>.7)j=g;}
vec3 c=L(bg,j)*S0*1.25+L(warm,j)*S1*wk+L(fl,i)*S2*fk;
#ifdef H_ns
if(i.x>.9){vec2 q=vec2((i.x-.9)*10.,i.y);float on=smoothstep(-.004,.004,q.y-burnY)*gone;vec3 e=L(ns,q)*S3*1.25+L(nw,q)*S4*wk+L(fl,vec2(.885,i.y))*S2*fk;c=mix(c,e,on*smoothstep(0.,.10,q.x));}
#endif
float front=1.-m.g;vec4 S=spr(u,0.);c=c*(1.-S.a*front)+S.rgb*front;c+=glows(u)*vec3(1.,.72,.45)*2.4;
vec3 X=fire(u,0.)+glowf(u);
if(water>0.){vec4 r=vec4(0);float W=0.;for(int k=0;k<9;k++){float d=float(k)*.030+hh(gl_FragCoord.xy+fract(t))*.028,wt=exp(-d*6.);vec2 p=vec2(u.x+nn.x*(.010+d*.10),2.*hy-u.y-d*.55+nn.y*.02);r+=spr(p,1.6+d*4.)*wt;W+=wt;}r/=W;float gli=smoothstep(.30,.95,nn.y+.72+nn.x*.35);c+=r.rgb*(.5+1.5*gli)*water*.95;}
return c+X;}`,
  uniforms: () => ({ S0: E.sc.bg, S1: E.sc.warm, S2: E.sc.fl, S3: E.sc.ns || 1, S4: E.sc.nw || 1, wk: warm * (1 + .012 * Math.sin(E.time * 7) + .012 * Math.sin(E.time * 11.3)), fk: cr.fl, gone: cr.state === 'ready' ? 0 : 1 - cr.back, burnY: cr.y, hy: hz, col: [0, 0, 0, 0] }),
  init() { for (let i = 0; i < 7; i++) { release(U(-34, 12), U(38, 85), U(3, 26)); lans[i].age = 20; lans[i].v = lans[i].up; lans[i].a = 1; } },
  step(dt) {
    warm += (want - warm) * Math.min(1, dt * 2); if (E.time > next) { const z = U(30, 80); release(U(-.42, .22) * z, z, .3); next = E.time + U(6, 13); }
    for (let i = lans.length; i--;) { const l = lans[i]; l.age += dt; l.a = Math.min(1, l.a + dt * .9); if (l.age > l.w) l.v += (l.up - l.v) * dt * .35; l.Y += l.v * dt; l.X += (.22 + .16 * Math.sin(E.time * .23 + l.s)) * dt * Math.min(1, l.age / 5); l.Z += .35 * dt; const q = project(l.X, l.Z, l.Y); if (q[1] < -.12 || q[0] > AR + .2 || q[0] < -.2) lans.splice(i, 1); }
    cr.fl *= Math.exp(-dt * 16);
    if (cr.state === 'fuse') { cr.t += dt; const y = mix(col.bot + .05, col.bot, cr.t / .9); star(col.x, y, U(-.1, .1), U(-.12, .05), U(.1, .3), [1, .75, .35], { i: 3, w: .0009, g: 2 }); star(col.x, y, U(-.1, .1), U(-.12, .05), U(.1, .3), [1, .85, .5], { i: 3, w: .0009, g: 2 }); if (cr.t > .9) { cr.state = 'burn'; cr.y = col.bot + .02; cr.t = 0; cr.q = 0; } }
    if (cr.state === 'burn') { cr.y -= dt * .145; cr.q += dt * 24; while (cr.q > 1) { cr.q--; this.pop(col.x + U(-.035, .035), cr.y + U(-.03, .02)); } if (cr.y < -.03) { cr.state = 'gone'; cr.t = 0; cr.y = -1; } }
    if (cr.state === 'gone' && (cr.t += dt) > 9) { cr.state = 'back'; cr.t = 0; } if (cr.state === 'back') { cr.t += dt; cr.back = clamp(cr.t / 1.6); if (cr.t > 1.6) { cr.state = 'ready'; cr.back = 0; } }
    for (let i = bits.length; i--;) { const b = bits[i]; b.age += dt; b.vy += .9 * dt; const f = Math.exp(-dt * 3.2); b.vx = b.vx * f + Math.sin(b.age * 7 + b.s) * .03 * dt * 8; b.vy *= f; b.x += b.vx * dt; b.y += b.vy * dt; b.r += b.vr * dt; if (b.y > 1.05) bits.splice(i, 1); }
  },
  pop(x, y) { cr.fl = Math.min(2.4, cr.fl + U(.5, 1)); for (let i = 0; i < 9; i++) { const a = rnd() * TAU, v = U(.15, .8); star(x, y, Math.cos(a) * v, Math.sin(a) * v, U(.05, .22), [1, .86, .6], { i: 4, w: .001, drag: 5, g: 1 }); } star(x, y, 0, 0, .06, [1, .92, .75], { i: 9, w: .012, g: 0 }); puff(x, y, U(.02, .045), U(.16, .3), U(-.06, .02), U(-.03, .02), { c: [.20, .20, .22], life: U(4, 8), up: .012 }); for (let i = 0; i < 4 && bits.length < 260; i++) { const a = rnd() * TAU, v = U(.2, .9); bits.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - .2, r: rnd() * TAU, vr: U(-9, 9), s: rnd() * 9, age: 0, z: U(.004, .008), k: U(.5, 1) }); } },
  draw() {
    const L_ = lans.slice().sort((a, b) => b.Z - a.Z), uv = UV('lan'), bv = UV('bit'); for (const l of L_) { const [x, y, d] = project(l.X, l.Z, l.Y + l.h * .6), h = l.h * E.pos._cam.f * AR / d * .5, w = h * .81, r = .05 * Math.sin(E.time * .7 + l.s), c = Math.cos(r), s = Math.sin(r), f = 1 + .06 * Math.sin(E.time * 6 + l.s) + .05 * Math.sin(E.time * 13 + l.s * 2), haze = Math.exp(-d / 160), k = 1.9 * f * haze * l.a; quad(x, y, w * c, w * s, -h * s, h * c, uv, [k, k * .94, k * .84], l.a); }
    for (const b of bits) { const f = Math.cos(b.age * 11 + b.s), c = Math.cos(b.r), s = Math.sin(b.r), k = .8 * b.k + cr.fl * .5; quad(b.x, b.y, b.z * c, b.z * s, -b.z * s * f, b.z * c * f, bv, [k, k, k]); }
  },
  string: p => p.x > fire[0][0] - .06 && p.y < col.bot + .04, hang: p => ['hang0', 'hang1', 'hang2'].some(n => { const q = P2(n); return near(p, q[0], Math.abs(q[3][0] - q[0][0]) * 1.15); }),
  hot: () => true,
  press(p) {
    if (this.string(p)) { if (cr.state === 'ready') { cr.state = 'fuse'; cr.t = 0; return 'fuse'; } return 'busy'; } if (this.hang(p)) { want = want ? 0 : 1; return 'lamps'; }
    if (p.y > hz + .012) { const g = onFloor(p.x, p.y, 0); release(g[0], clamp(g[1], 4.5, 90), .02, .6); return 'water'; } const z = U(16, 34), k = (p.x - AR / 2) / (E.pos._cam.f * AR); release(k * z, z, clamp((hz - p.y) / (E.pos._cam.f * AR) * z + 1.6, .4, 40), 0); lans.at(-1).v = .8; return 'sky';
  }
});
})();

