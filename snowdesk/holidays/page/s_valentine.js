;(() => {
const fl = P2('flame'), rose = P2('rose'), sill = P2('sill')[0][1], drops = [], runs = [], petals = [], pend = []; let lit = 1, lk = 1, fog, wet, PR = {}, decay = 0, nextPetal = 9, lastX = 0, lastY = 0, wind = 0;
const VP = `#version 300 es
layout(location=0) in vec4 a;layout(location=1) in vec4 b;out vec2 e;out vec4 k;const vec2 q[4]=vec2[4](vec2(-1),vec2(1,-1),vec2(-1,1),vec2(1));out float h;
void main(){vec2 g=q[gl_VertexID];vec2 d=a.zw-a.xy;float L=length(d);d=L>1e-5?d/L:vec2(1,0);vec2 n=vec2(-d.y,d.x);float R=b.x*1.5;vec2 p=(a.xy+a.zw)*.5+d*g.x*(L*.5+R)+n*g.y*R;e=vec2(g.x*(L*.5+R),g.y*R)/b.x;h=L*.5/b.x;k=b;gl_Position=vec4(p.x/1.7777778*2.-1.,p.y*2.-1.,0,1);}`;
const FP = `#version 300 es
precision highp float;in vec2 e;in vec4 k;in float h;out vec4 o;void main(){float x=max(abs(e.x)-h,0.);float d=sqrt(x*x+e.y*e.y);float a=smoothstep(1.32,.72,d)*k.y;if(k.z>.5){a=smoothstep(1.25,.8,d);o=vec4(vec2(e.x,e.y)*a,a*k.y,a);}else o=vec4(a,0,0,a);}`;
const stroke = (x0, y0, x1, y1, w, s = 1) => pend.push([x0, y0, x1, y1, w, s, 0, 0]);
const inPane = (x, y) => E.mask(x, y)[0] > 128;
function heart(cx, cy, r) { let p = null; for (let i = 0; i <= 64; i++) { const t = i / 64 * TAU + .02, x = cx + 16 * Math.sin(t) ** 3 * r / 16 + Math.sin(i * .9) * r * .012, y = cy - (13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t)) * r / 16; if (p) { const q = p; at(i * .021, () => { stroke(q[0], q[1], x, y, .0125); if (rnd() < .05) run(x, y + .012); }); } p = [x, y]; } }
function run(x, y, r = U(.0035, .0055)) { if (runs.length < 14 && inPane(x, y)) runs.push({ x, y, r, v: 0, s: rnd() * 99, wait: U(.2, 2.5), left: U(.10, .55) }); }
const drop = (x, y, r) => drops.push({ x, y, r, v: 0, s: rnd() * 99, a: 0 });
function petal(x, y) { if (petals.length > 16) petals.shift(); petals.push({ x, y, vx: U(-.02, .02), vy: 0, r: rnd() * TAU, vr: U(-1.6, 1.6), f: rnd() * 9, k: pick(['p0', 'p1', 'p2', 'p3']), z: U(.017, .024), gy: U(.875, .985), down: 0, tilt: U(.32, .5), age: 0 }); }
SCENE({ pack: PACK, focus: [.5, .5], hint: 'Draw on the foggy window with your mouse. Click the glass for a heart, or the candle, or the roses', mips: ['ou'],
  glsl: `uniform sampler2D bg,dk,rm,ou,mk,fog,wet;uniform float S0,S1,S2,S3,ck;uniform vec2 cp;
vec3 room(vec2 j){return L(bg,j)*S0*ck+L(dk,j)*S1+L(rm,j)*S2;}
vec3 scene(vec2 u,vec2 i){float pane=smoothstep(.35,.65,texture(mk,i).r);vec3 c=room(i);
if(pane>0.){vec2 px=vec2(1./1280.,1./720.);float w=texture(fog,i).r;vec2 g=vec2(texture(fog,i+vec2(px.x,0.)).r-texture(fog,i-vec2(px.x,0.)).r,texture(fog,i+vec2(0.,px.y)).r-texture(fog,i-vec2(0.,px.y)).r);
float gr=vn(u*vec2(900.))*.5+vn(u*430.)*.5;float clr=smoothstep(.30,.62,w+(gr-.5)*.22*smoothstep(0.,.3,w)*smoothstep(1.,.6,w));
vec2 q=i-g*.020;if(texture(mk,q).r<.6)q=i;vec3 sh=room(q);
float st=0.;for(int k=0;k<2;k++){vec2 p=u*vec2(k==0?95.:150.,k==0?2.6:3.6)+vec2(u.y*(k==0?7.:10.),-t*(k==0?6.5:8.));vec2 ce=floor(p);vec2 f=fract(p);float h=hh(ce+float(k)*9.);st+=step(.86,h)*exp(-pow((f.x-.5)*5.,2.))*smoothstep(0.,.3,f.y)*smoothstep(1.,.5,f.y);}
vec3 far=Ll(ou,i,5.)*S3;sh*=mix(.50,1.,smoothstep(.02,.5,dot(sh,vec3(.333))));sh+=far*st*.40;
vec2 jt=(vec2(hh(floor(gl_FragCoord.xy)+7.),hh(floor(gl_FragCoord.xy)+91.))-.5)*.0075+(vec2(vn(u*90.),vn(u*90.+40.))-.5)*.006;vec3 bl=Ll(ou,i+jt,3.2)*S3*.55+Ll(ou,i,5.2)*S3*.45;float cl=.86+.20*fb(u*vec2(3.,2.2));float edge=smoothstep(0.,.9,u.y);
vec3 cd=vec3(1.,.55,.22)*ck*.085*exp(-dot(u-cp,u-cp)*7.);vec3 milk=vec3(.052,.058,.085)*(.65+.5*edge)+cd;vec3 f=(bl*.62+milk*.80)*cl*(.93+.14*gr);
vec3 p=mix(f,sh,clr);p*=1.+(g.y*1.4)*.55*(1.-clr);
vec4 W=texture(wet,i);if(W.a>.01){vec2 n=W.xy/W.a;float d=length(n);float vis=W.b;vec2 k=clamp(i-n*vec2(.10,.17)*(.35+.65*d),vec2(.03),vec2(.97));vec3 l=Ll(ou,k,1.2)*S3*1.15;l*=mix(1.,.30,smoothstep(.70,1.05,d)*smoothstep(-.4,.7,-n.y))*(1.+.7*smoothstep(.2,.95,n.y));l+=vec3(.8,.85,1.)*exp(-dot(n-vec2(-.35,-.42),n-vec2(-.35,-.42))*34.)*.22;p=mix(p,l,smoothstep(.25,.75,W.a)*clamp(vis*.9*clr+max(vis-1.,0.),0.,1.));}
p+=(L(rm,i)*S2)*0.;c=mix(c,p,pane);}
vec4 S=spr(u,0.);c=c*(1.-S.a)+S.rgb;return c+glows(u)*vec3(1.,.7,.4)*1.6+fire(u,0.)+glowf(u)*.6;}`,
  uniforms: () => ({ S0: E.sc.bg, S1: E.sc.dk, S2: E.sc.rm, S3: E.sc.ou, ck: lk * (1 + .035 * Math.sin(E.time * 8.1) + .03 * Math.sin(E.time * 13.7) + .03 * Math.sin(E.time * 3.3)) * 1.25, cp: [fl[0][0], fl[0][1]] }),
  targets: () => ({ fog: fog.t, wet: wet.t }),
  init() { fog = target(1280, 720, false); wet = target(1280, 720, false); PR = prog(VP, FP); for (let i = 0; i < 230; i++) { const x = U(.09, 1.69), y = U(0, .76); if (inPane(x, y)) { drop(x, y, U(.0014, .0036) * (rnd() < .18 ? 1.7 : 1)); drops.at(-1).a = 1; } } at(.8, () => heart(.72, .34, .135)); },
  step(dt) {
    lk += (lit - lk) * Math.min(1, dt * (lit ? 3 : 9)); decay += dt; wind = Math.sin(E.time * .7) * .5 + Math.sin(E.time * 1.7) * .3;
    if (rnd() < dt * 1.7 && drops.length < 300) { const x = U(.09, 1.69), y = U(0, .76); if (inPane(x, y)) drop(x, y, U(.0014, .0034)); }
    for (let i = drops.length; i--;) { const d = drops[i]; d.a = Math.min(1, d.a + dt * 5); if (!d.go) { d.r += dt * .000012; if (d.r > .0058 || rnd() < dt * .0012 * (d.r > .003 ? 4 : 0)) d.go = 1; } else { const v = .05 + .16 * (.5 + .5 * Math.sin(d.y * 31 + d.s)) * (.4 + d.r * 130); d.v += (v - d.v) * dt * 3; d.y += d.v * dt; d.x += Math.sin(d.y * 40 + d.s) * .012 * dt; for (let j = drops.length; j--;) { const e = drops[j]; if (e !== d && Math.abs(e.x - d.x) < d.r + e.r && Math.abs(e.y - d.y) < d.r + e.r) { d.r = Math.min(.0075, Math.cbrt(d.r ** 3 + e.r ** 3)); drops.splice(j, 1); if (j < i) i--; } } if (d.y > .785) { drops.splice(i, 1); } } }
    for (let i = runs.length; i--;) { const r = runs[i]; if ((r.wait -= dt) > 0) { continue; } const v = (.03 + .16 * Math.max(0, Math.sin(r.y * 23 + r.s))) * 1.1, y0 = r.y, x0 = r.x; r.y += v * dt; r.x += Math.sin(r.y * 37 + r.s) * .010 * dt; r.left -= v * dt; stroke(x0, y0 - .001, r.x, r.y, r.r * .72, .85); if (r.left < 0 || !inPane(r.x, r.y + .004)) { runs.splice(i, 1); drop(r.x, r.y, r.r); } }
    if (E.time > nextPetal) { const q = pick(rose); petal(q[0], q[1]); nextPetal = E.time + U(16, 34); }
    for (const p of petals) { p.age += dt; if (p.down) continue; p.vy += (.16 - p.vy) * dt * 1.6; p.vx += (Math.sin(p.age * 2.6 + p.f) * .10 - .01 - p.vx) * dt * 2.4; p.x += p.vx * dt; p.y += p.vy * dt; p.r += p.vr * dt; if (p.y > p.gy) { p.y = p.gy; p.down = 1; } }
    // paint into the fog
    gl.useProgram(PR.p); gl.enable(gl.BLEND); gl.bindFramebuffer(gl.FRAMEBUFFER, fog.f); gl.viewport(0, 0, 1280, 720);
    if (decay > .5) { const k = Math.exp(-decay / 42); decay = 0; gl.useProgram(P.fade.p); gl.blendColor(k, k, k, k); gl.blendFunc(gl.ZERO, gl.CONSTANT_COLOR); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); gl.useProgram(PR.p); }
    if (pend.length) { const n = Math.min(1500, pend.length); for (let i = 0; i < n; i++) A.set(pend[i], i * 8); pend.length = 0; gl.blendEquation(gl.MAX); gl.blendFunc(gl.ONE, gl.ONE); bind(n, 2); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, n); off(); gl.blendEquation(gl.FUNC_ADD); }
  },
  draw() {
    let n = 0; const put = (d, vis, st = 1) => { A.set([d.x, d.y - d.r * (st - 1), d.x + .00001, d.y, d.r * (d.a ?? 1), vis, 1, 0], n++ * 8); }; for (const d of drops) put(d, .95); for (const r of runs) put(r, 2.2);
    gl.bindFramebuffer(gl.FRAMEBUFFER, wet.f); gl.viewport(0, 0, 1280, 720); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.useProgram(PR.p); bind(n, 2); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, n); off();
    for (const p of petals) { const f = p.down ? p.tilt : Math.cos(p.age * 2.9 + p.f) * .85 + .08, c = Math.cos(p.r), s = Math.sin(p.r), k = p.down ? .13 + .14 * lk : .20 + .12 * lk; if (p.down) quad(p.x + .004, p.y + .007, p.z * 1.05 * c, p.z * s * .42, -p.z * s, p.z * c * .42, E.pos.atlas[p.k], [0, 0, 0], .30); quad(p.x, p.y, p.z * c, p.z * s * (p.down ? .45 : 1), -p.z * s * f, p.z * c * f, E.pos.atlas[p.k], [k, k * .92, k * .92]); }
    if (lk > .05) flame(fl[0][0] + wind * .0006, fl[0][1] + .006, .078 * (.35 + .65 * lk), 1, Math.min(1, lk * 1.4));
  },
  move(p, ox, oy) { if (hyp(p.x - ox, p.y - oy) < .0004) return; if (inPane(p.x, p.y) || inPane(ox, oy)) { stroke(ox, oy, p.x, p.y, .0135); const d = hyp(p.x - lastX, p.y - lastY); if (d > .16) { lastX = p.x; lastY = p.y; if (rnd() < .55) run(p.x, p.y + .012); } } },
  candle: p => Math.abs(p.x - fl[0][0]) < .055 && p.y > fl[1][1] - .05 && p.y < .94, roses: p => p.x > 1.18 && p.x < 1.58 && p.y > .43 && p.y < .72 && !inPane(p.x, p.y),
  hot(p) { return this.candle(p) || this.roses(p); },
  press(p) { if (this.candle(p)) { lit = lit ? 0 : 1; if (!lit) for (let i = 0; i < 6; i++) at(i * .22, () => puff(fl[0][0], fl[0][1] - .01, .006, .16, U(-.006, .006), -.05, { c: [.16, .16, .18], up: .035, life: 4.5 })); return 'candle'; } if (this.roses(p)) { for (let i = 0; i < 4; i++) at(i * U(.05, .25), () => { const q = pick(rose); petal(q[0] + U(-.02, .02), q[1]); }); return 'roses'; } if (inPane(p.x, p.y)) { heart(clamp(p.x, .24, 1.5), clamp(p.y, .14, .58), U(.075, .12)); return 'heart'; } petal(U(1.25, 1.5), .5); return 'sill'; }
});
})();
