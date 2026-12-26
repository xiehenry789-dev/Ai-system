'use strict';
/* Shared by every holiday: light layers are added back together, then sparks, flames, sprites and paint go on top. Units: picture heights, x 0..16/9, y down. */
const AR = 16 / 9, TAU = Math.PI * 2, rnd = Math.random, U = (a, b) => a + rnd() * (b - a), pick = a => a[rnd() * a.length | 0], clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), ease = t => t * t * (3 - 2 * t), hyp = Math.hypot, mix = (a, b, k) => a + (b - a) * k;
const cv = document.getElementById('c'), gl = cv.getContext('webgl2', { antialias: false, alpha: false, powerPreference: 'low-power' });
const E = { time: 0, view: [0, 0, AR, 1], m: { x: -9, y: -9, vx: 0, vy: 0, in: false, moved: 0 }, tex: {}, img: {}, sc: {}, pos: {}, ready: false, Q: 1, W: 0, H: 0 }, NOISE = `
float hh(vec2 p){p=fract(p*vec2(123.34,345.45));p+=dot(p,p+34.345);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hh(i),hh(i+vec2(1,0)),f.x),mix(hh(i+vec2(0,1)),hh(i+vec2(1)),f.x),f.y);}
float fb(vec2 p){return vn(p)*.5+vn(p*2.03+7.1)*.27+vn(p*4.1+3.3)*.15+vn(p*8.3+1.7)*.08;}`;
const VQ = `#version 300 es
const vec2 q[4]=vec2[4](vec2(0),vec2(1,0),vec2(0,1),vec2(1));out vec2 s;void main(){s=q[gl_VertexID];gl_Position=vec4(s*2.-1.,0,1);}`;
const VS = `#version 300 es
layout(location=0) in vec4 a;layout(location=1) in vec4 b;uniform vec4 view;uniform vec2 px;out vec2 e;out vec3 c;out float h;
const vec2 q[4]=vec2[4](vec2(-1),vec2(1,-1),vec2(-1,1),vec2(1));
void main(){vec2 p0=(a.xy-view.xy)/view.zw*px,p1=(a.zw-view.xy)/view.zw*px,d=p1-p0;float L=length(d),w=b.w*px.y/view.w;d=L>.001?d/L:vec2(1,0);vec2 k=q[gl_VertexID],n=vec2(-d.y,d.x);float R=max(w*3.2,2.);
vec2 p=(p0+p1)*.5+d*k.x*(L*.5+R)+n*k.y*R;e=vec2(k.x*(L*.5+R),k.y*R);h=L*.5;float ww=max(w,.62);c=b.rgb*(w/ww)*sqrt(ww*2./(L+ww*2.));e/=ww;h/=ww;gl_Position=vec4(p.x/px.x*2.-1.,1.-p.y/px.y*2.,0,1);}`;
const FS = `#version 300 es
precision highp float;in vec2 e;in vec3 c;in float h;out vec4 o;void main(){float x=max(abs(e.x)-h,0.);float g=exp(-(x*x+e.y*e.y)*1.1);o=vec4(c*g,1);}`;
/* sprites: 0 picture from the atlas, 1 candle flame, 2 smoke, 3 round glow */
const VI = `#version 300 es
layout(location=0) in vec4 a;layout(location=1) in vec4 b;layout(location=2) in vec4 r;layout(location=3) in vec4 d;uniform vec4 view;out vec2 e,w;out vec4 c;out vec2 k;out vec2 at;const vec2 q[4]=vec2[4](vec2(-1),vec2(1,-1),vec2(-1,1),vec2(1));
void main(){vec2 g=q[gl_VertexID];e=g;vec2 p=a.xy+a.zw*g.x+b.xy*g.y;w=p;c=d;k=b.zw;at=mix(r.xy,r.zw,g*.5+.5);if(b.w>.5)at=r.xy;p=(p-view.xy)/view.zw;gl_Position=vec4(p.x*2.-1.,1.-p.y*2.,0,1);}`;
const FI = `#version 300 es
precision highp float;in vec2 e,w;in vec4 c;in vec2 k,at;out vec4 o;uniform sampler2D at0,dep;uniform float t,hasd;${NOISE}
void main(){if(hasd>.5&&k.x>0.){float d=texture(dep,vec2(w.x/1.7777778,w.y)).r;if(k.x>d*hasd+.012)discard;}
if(k.y<.5){vec4 q=texture(at0,at);vec3 l=pow(q.rgb,vec3(2.2));float a=q.a*c.a;o=vec4(l*c.rgb*a,a);}
else if(k.y<1.5){float y=.5-.5*e.y,s=at.x*37.;float bend=(vn(vec2(t*2.2+s,s))-.5)*.75+(vn(vec2(t*7.+s,3.))-.5)*.22;float x=e.x-bend*y*y*.9;float h=1.+.13*(vn(vec2(t*5.+s,9.))-.5);y/=h;float wd=.60*pow(clamp(y+.03,0.,1.),.42)*pow(clamp(1.-y,0.,1.),.78);float q=abs(x)/max(wd,.001);float body=smoothstep(1.,.35,q)*smoothstep(1.,.93,y);float core=smoothstep(.85,.0,q)*smoothstep(.10,.34,y)*smoothstep(.98,.55,y);
vec3 l=mix(vec3(1.,.36,.07),vec3(1.,.66,.26),core)*(body*1.6+core*8.);l=mix(l,vec3(.05,.13,.55)*body*.9,smoothstep(.20,.0,y));float hal=exp(-dot(e*vec2(1.,.8)+vec2(0,.1),e*vec2(1.,.8)+vec2(0,.1))*3.4)*.16*(1.-smoothstep(.7,1.,max(abs(e.x),abs(e.y))));l+=vec3(1.,.42,.12)*hal;o=vec4(l*c.rgb*c.a,body*.55*c.a);}
else if(k.y<2.5){float d=length(e);vec2 p=e*1.7+at.x*37.;float n=vn(p)*.55+vn(p*2.3+9.)*.3+vn(p*5.1)*.15;float a=smoothstep(1.,.1,d+(n-.5)*.9)*n*c.a;o=vec4(c.rgb*a,a);}
else{float d=dot(e,e);float g=exp(-d*5.)*(1.-smoothstep(.6,1.,d));o=vec4(c.rgb*g*c.a,0.);}}`;
const PRE = `#version 300 es
precision highp float;in vec2 s;out vec4 o;uniform sampler2D fi,sp;uniform vec4 view;uniform vec2 px;uniform float t;uniform vec4 mo;const float AR=1.7777778;${NOISE}
vec3 L(sampler2D x,vec2 i){vec3 c=pow(texture(x,i).rgb,vec3(2.2));return c/max(1.-c,.004);}
vec3 Ll(sampler2D x,vec2 i,float l){vec3 c=pow(textureLod(x,i,l).rgb,vec3(2.2));return c/max(1.-c,.004);}
vec3 hue(sampler2D x,vec2 i){vec3 c=pow(texture(x,i).rgb,vec3(2.2));return c/max(dot(c,vec3(.33333)),.01);}
vec2 scr(vec2 p){vec2 q=(p-view.xy)/view.zw;return vec2(q.x,1.-q.y);}
vec3 fire(vec2 p,float l){vec2 q=scr(p);vec2 b=smoothstep(vec2(-.02),vec2(.02),q)*smoothstep(vec2(1.02),vec2(.98),q);return textureLod(fi,q,l).rgb*b.x*b.y;}
vec4 spr(vec2 p,float l){vec2 q=scr(p);vec2 b=step(vec2(0),q)*step(q,vec2(1));return textureLod(sp,q,l)*b.x*b.y;}
vec3 soft(vec2 p,float l){vec2 q=scr(p),d=exp2(l)*.75/px;return(textureLod(fi,q+d*vec2(1,.4),l)+textureLod(fi,q+d*vec2(-.4,1),l)+textureLod(fi,q+d*vec2(-1,-.4),l)+textureLod(fi,q+d*vec2(.4,-1),l)).rgb*.25;}
vec3 softs(vec2 p,float l){vec2 q=scr(p),d=exp2(l)*.75/px;return(textureLod(sp,q+d*vec2(1,.4),l)+textureLod(sp,q+d*vec2(-.4,1),l)+textureLod(sp,q+d*vec2(-1,-.4),l)+textureLod(sp,q+d*vec2(.4,-1),l)).rgb*.25;}
vec3 glowf(vec2 p){return soft(p,2.)*.16+soft(p,3.5)*.13+soft(p,5.)*.11+soft(p,6.5)*.12;}
vec3 glows(vec2 p){return max(softs(p,3.)-.25,0.)*.10+max(softs(p,4.5)-.12,0.)*.10+max(softs(p,6.)-.05,0.)*.12;}
float stars(vec2 u,float den){float r=0.;for(int k=0;k<2;k++){vec2 g=u*(k==0?46.:90.),c=floor(g);float h=hh(c+float(k)*17.);if(h>1.-den){vec2 d=fract(g)-.5-.35*(vec2(hh(c+3.1),hh(c+5.7))-.5);float tw=.75+.25*sin(t*(1.+3.*hh(c+1.))+h*90.);r+=exp(-dot(d,d)*(k==0?420.:260.))*tw*(.3+1.2*fract(h*77.));}}return r;}
vec3 aces(vec3 x){return pow(clamp(x*(2.51*x+.03)/(x*(2.43*x+.59)+.14),0.,1.),vec3(1./2.2));}
`;
const POST = `
void main(){vec2 u=view.xy+vec2(s.x,1.-s.y)*view.zw;vec3 c=scene(u,vec2(u.x/AR,u.y));c=aces(max(c,0.));vec2 v=s-.5;c*=1.-dot(v,v)*.22;c+=(hh(gl_FragCoord.xy+fract(t)*91.)-.5)*.010;o=vec4(c,1);}`;
const FADE = `#version 300 es
precision mediump float;out vec4 o;void main(){o=vec4(0,0,0,1);}`;
function prog(v, f) { const p = gl.createProgram(); for (const [k, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const h = gl.createShader(k); gl.shaderSource(h, s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(h) + '\n' + s.split('\n').map((l, i) => i + 1 + ' ' + l.slice(0, 200)).slice(0, 60).join('\n')); gl.attachShader(p, h); } gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); const u = {}; return { p, u: n => n in u ? u[n] : (u[n] = gl.getUniformLocation(p, n)) }; }
function target(w, h, mip, fmt = gl.RGBA16F, wrap = gl.CLAMP_TO_EDGE) { const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, mip ? Math.floor(Math.log2(Math.max(w, h))) + 1 : 1, fmt, w, h); for (const [a, b] of [[gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, wrap], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, a, b); const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); return { t, f, w, h, mip }; }
const drop = x => { if (x) { gl.deleteTexture(x.t); gl.deleteFramebuffer(x.f); } };
async function image(src, mip, rgba) { const i = new Image(); i.src = src; await i.decode(); const t = gl.createTexture(), F = rgba ? gl.RGBA : gl.RGB; gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1); gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); gl.texImage2D(gl.TEXTURE_2D, 0, F, F, gl.UNSIGNED_BYTE, i); if (mip) gl.generateMipmap(gl.TEXTURE_2D); for (const [a, b] of [[gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, a, b); return t; }
async function pixels(src, w, h, smooth) { const i = new Image(); i.src = src; await i.decode(); const k = document.createElement('canvas'); k.width = w; k.height = h; const g = k.getContext('2d', { willReadFrequently: true }); g.imageSmoothingEnabled = !!smooth; g.drawImage(i, 0, 0, w, h); const d = g.getImageData(0, 0, w, h).data; return (x, y) => { const o = ((clamp(y, 0, .9999) * h | 0) * w + (clamp(x / AR, 0, .9999) * w | 0)) * 4; return [d[o], d[o + 1], d[o + 2]]; }; }
let S = null, P = {}, fireT, sprT;
function resize() {
  const d = Math.min(devicePixelRatio || 1, 2560 / innerWidth, 2) * E.Q, w = Math.max(2, innerWidth * d | 0), h = Math.max(2, innerHeight * d | 0); if (w === E.W && h === E.H) return; E.W = cv.width = w; E.H = cv.height = h;
  const a = w / h, [fx, fy] = S.focus || [.5, .5]; if (a >= AR) { const vh = AR / a; E.view = [0, clamp((1 - vh) * fy, 0, 1 - vh), AR, vh]; } else E.view = [clamp(AR * fx - a / 2, 0, AR - a), 0, a, 1];
  drop(fireT); drop(sprT); const k = Math.min(1, 1920 / w); fireT = target(Math.max(2, w * k | 0), Math.max(2, h * k | 0), true); sprT = target(w, h, true); if (S.resize) S.resize();
}
/* ---------- sparks: streaks of light that fade like the eye forgets them ---------- */
const MAX = 14000, A = new Float32Array(MAX * 16); let stars = [], quads = [], puffs = [], queue = [];
function star(x, y, vx, vy, life, c, o = {}) { if (stars.length < MAX) stars.push({ x, y, px: x, py: y, vx, vy, life, age: 0, c, i: 1, w: .0011, drag: 1.5, g: 1, ...o }); }
const at = (d, f) => queue.push({ t: E.time + d, f });
const sphere = () => { const z = U(-1, 1), a = rnd() * TAU, r = Math.sqrt(1 - z * z); return [r * Math.cos(a), r * Math.sin(a), z]; };
function puff(x, y, r, a, vx = 0, vy = 0, o = {}) { if (puffs.length > 160) puffs.shift(); puffs.push({ x, y, r, a, vx, vy, age: 0, life: U(5, 9), s: rnd(), up: .01, c: [.05, .05, .055], ...o }); }
const quad = (x, y, ax, ay, bx, by, uv, c = [1, 1, 1], a = 1, z = 0, kind = 0) => { quads.push([x, y, ax, ay, bx, by, z, kind, uv[0], uv[1], uv[2], uv[3], c[0], c[1], c[2], a]); };
const flame = (x, y, h, id = 0, a = 1, z = 0) => quad(x, y - h * .5, h * .5, 0, 0, h * .5, [id * .137 % 1 + .01, 0, 0, 0], [1, 1, 1], a, z, 1);
const glow = (x, y, r, c, a = 1) => quad(x, y, r, 0, 0, r, [0, 0, 0, 0], c, a, 0, 3);
function stepSparks(dt, Gv, wind) {
  const more = []; let n = 0;
  for (const s of stars) {
    s.age += dt; if (s.age >= s.life) { if (s.pop) for (let i = 0; i < 5; i++) more.push([s.x, s.y, U(-.068, .068), U(-.068, .068), U(.07, .2), [1, .86, .30], { i: 7, w: .0009 }]); continue; }
    const f = Math.exp(-s.drag * dt); s.vx *= f; s.vy = s.vy * f + Gv * s.g * dt; if (s.age > dt * 1.5) { s.px = s.x; s.py = s.y; } s.x += (s.vx + wind * (s.age > .5 ? 1 : 0)) * dt; s.y += s.vy * dt; if (s.fl !== undefined && s.y > s.fl) { if (s.bn && s.vy > .02) { s.y = s.fl; s.vy *= -s.bn; s.vx *= .7; } else continue; }
    if (s.em) { s.q = (s.q || rnd()) + s.em * dt * (1 - s.age / s.life * .5); while (s.q > 1) { s.q--; const u = rnd(); more.push([s.px + (s.x - s.px) * u, s.py + (s.y - s.py) * u, s.vx * .12 + U(-.005, .005), s.vy * .12 + U(-.005, .005), s.el * U(.45, 1.15), s.ec, { i: s.ei * U(.5, 1.5), w: .0008, drag: 2, g: .55, sp: 1, fl: s.fl }]); } }
    stars[n++] = s;
  }
  stars.length = n; for (const m of more) star(...m);
  for (let i = puffs.length; i--;) { const p = puffs[i]; p.age += dt; if (p.age > p.life) { puffs.splice(i, 1); continue; } const f = Math.exp(-.7 * dt); p.vx *= f; p.vy *= f; p.x += (p.vx + wind * 1.6) * dt; p.y += (p.vy - p.up) * dt; p.r += (.004 + .012 * Math.exp(-p.age)) * dt; }
}
function sparks(dt) {
  let n = 0; const I = Math.min(1, dt / .017) * .55, put = (x0, y0, x1, y1, c, i, w) => { if (n >= MAX) return; const o = n++ * 8; A[o] = x0; A[o + 1] = y0; A[o + 2] = x1; A[o + 3] = y1; A[o + 4] = c[0] * i; A[o + 5] = c[1] * i; A[o + 6] = c[2] * i; A[o + 7] = w; };
  for (const s of stars) { const a = s.age / s.life; let i = s.i * (a < .7 ? 1 - a * .35 : (1 - a) / .3 * .755), c = s.c; if (s.c2 && a > .42) { const k = Math.min(1, (a - .42) * 7); c = c.map((v, j) => mix(v, s.c2[j], k)); } if (s.hot && s.age < .16) { const k = 1 - s.age / .16; i *= 1 + k * 1.6; c = [mix(c[0], 1, k), mix(c[1], .9, k), mix(c[2], .75, k)]; } if (s.sp) i *= rnd() < .5 ? .45 : 1.5; if (s.strobe) i *= Math.sin(s.age * s.strobe + s.life * 99) > .55 ? 1.9 : .06; if (s.tw && a > .7) i *= rnd() < .4 ? .2 : 1.4; put(s.px, s.py, s.x, s.y, c, i * I, s.w); }
  if (S.sparks) S.sparks(put, I); return n;
}
function bind(n, k) { gl.bindBuffer(gl.ARRAY_BUFFER, P.buf); gl.bufferSubData(gl.ARRAY_BUFFER, 0, A, 0, n * k * 4); for (let j = 0; j < 4; j++) if (j < k) { gl.enableVertexAttribArray(j); gl.vertexAttribPointer(j, 4, gl.FLOAT, false, k * 16, j * 16); gl.vertexAttribDivisor(j, 1); } else gl.disableVertexAttribArray(j); }
const off = () => { for (let j = 0; j < 4; j++) gl.disableVertexAttribArray(j); };
function paintFire(dt) {
  if (S.nofire) return; gl.enable(gl.BLEND); gl.bindFramebuffer(gl.FRAMEBUFFER, fireT.f); gl.viewport(0, 0, fireT.w, fireT.h); const k = Math.exp(-dt / (S.linger || .17)); gl.useProgram(P.fade.p); gl.blendColor(k, k, k, k); gl.blendFunc(gl.ZERO, gl.CONSTANT_COLOR); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  const n = sparks(dt); if (n) { gl.useProgram(P.star.p); gl.uniform4fv(P.star.u('view'), E.view); gl.uniform2f(P.star.u('px'), fireT.w, fireT.h); gl.blendFunc(gl.ONE, gl.ONE); bind(n, 2); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, n); off(); }
}
function set(p, o) { for (const n in o) { const v = o[n], u = p.u(n); if (u === null) continue; if (typeof v === 'number') gl.uniform1f(u, v); else { const [d, k] = Array.isArray(v[0]) ? [v.flat(), v[0].length] : [v, 0], f = d instanceof Float32Array ? d : new Float32Array(d); (k ? [0, gl.uniform1fv, gl.uniform2fv, gl.uniform3fv, gl.uniform4fv][k] : [0, gl.uniform1fv, gl.uniform2fv, gl.uniform3fv, gl.uniform4fv][f.length] || gl.uniform1fv).call(gl, u, f); } } }
function textures(p, o) { let i = 0; for (const n in o) { const u = p.u(n); if (u === null) continue; gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, o[n]); gl.uniform1i(u, i++); } gl.activeTexture(gl.TEXTURE0); }
function compose() {
  quads = []; if (S.draw) S.draw(); for (const p of puffs) quad(p.x, p.y, p.r * 1.5, 0, 0, p.r * 1.5, [p.s, 0, 0, 0], typeof p.c === 'function' ? p.c(p) : p.c, p.a * Math.min(1, p.age * 2.5) * (1 - p.age / p.life) ** 1.5, p.z || 0, 2);
  gl.bindFramebuffer(gl.FRAMEBUFFER, sprT.f); gl.viewport(0, 0, sprT.w, sprT.h); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); let n = Math.min(quads.length, MAX); if (n) { for (let i = 0; i < n; i++) A.set(quads[i], i * 16); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.useProgram(P.quad.p); textures(P.quad, { at0: E.tex.atlas || E.tex.none, dep: E.tex.depth || E.tex.none }); set(P.quad, { view: E.view, t: E.time % 600, hasd: E.tex.depth ? S.far || 1 : 0 }); bind(n, 4); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, n); off(); }
  gl.disable(gl.BLEND); for (const x of [fireT, sprT]) { gl.bindTexture(gl.TEXTURE_2D, x.t); gl.generateMipmap(gl.TEXTURE_2D); }
  gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, E.W, E.H); gl.useProgram(P.comp.p); textures(P.comp, { ...E.tex, fi: fireT.t, sp: sprT.t, ...(S.targets ? S.targets() : {}) }); set(P.comp, { view: E.view, px: [E.W, E.H], t: E.time % 600, mo: [E.m.x, E.m.y, E.m.in ? 1 : 0, 0], ...(S.uniforms ? S.uniforms() : {}) }); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
}
function step(dt) { E.time += dt; for (let i = queue.length; i--;) if (queue[i].t <= E.time) { const q = queue[i]; queue.splice(i, 1); q.f(); } S.step(dt); stepSparks(dt, S.G || .0257, S.wind || 0); const f = Math.exp(-dt * 9); E.m.vx *= f; E.m.vy *= f; }
const toScene = (cx, cy) => ({ x: E.view[0] + cx / innerWidth * E.view[2], y: E.view[1] + cy / innerHeight * E.view[3] });
let lastMove = 0; function moveTo(cx, cy, now = performance.now()) { const p = toScene(cx, cy), m = E.m, d = clamp((now - lastMove) / 1000, .004, .2); if (m.in) { m.vx = mix(m.vx, (p.x - m.x) / d, .5); m.vy = mix(m.vy, (p.y - m.y) / d, .5); } const ox = m.in ? m.x : p.x, oy = m.in ? m.y : p.y; m.x = p.x; m.y = p.y; m.in = true; m.moved = E.time; lastMove = now; if (S.move) S.move(p, ox, oy); }
const press = (cx, cy) => { const p = toScene(cx, cy); return S.press ? S.press(p) : undefined; };
/* where a point of the 3-D room lands in the picture: [x, y, distance] */
function project(X, Y, Z) { const c = E.pos._cam, dx = X - c.pos[0], dy = Y - c.pos[1], dz = Z - c.pos[2], d = v => dx * v[0] + dy * v[1] + dz * v[2], w = -d(c.z), k = c.f * AR / w; return [AR / 2 + d(c.x) * k - (c.sx || 0) * AR, .5 - d(c.y) * k + (c.sy || 0) * AR, w]; }
/* where the ray through a point of the picture meets the level plane at height h */
function onFloor(x, y, h = 0) { const c = E.pos._cam, a = (x - AR / 2) / (c.f * AR), b = (.5 - y) / (c.f * AR), r = [0, 1, 2].map(i => c.x[i] * a + c.y[i] * b - c.z[i]); if (r[2] > -1e-4) return null; const k = (h - c.pos[2]) / r[2]; return [c.pos[0] + r[0] * k, c.pos[1] + r[1] * k]; }
const P2 = n => (E.pos[n] || PACK.pos[n] || [[0, 0]]).map(p => [p[0] * AR, p[1], p[2]]), near = (p, q, r) => hyp(p.x - q[0], p.y - q[1]) < r;
const still = src => { document.body.style.background = `#0b0d12 url(${src}) center/cover`; cv.style.display = 'none'; };
async function SCENE(def) {
  S = def; Object.assign(E, { img: S.pack.img, sc: S.pack.sc || {}, pos: S.pack.pos || {} });
  try {
    if (!gl || !gl.getExtension('EXT_color_buffer_float') && !gl.getExtension('EXT_color_buffer_half_float')) throw Error('no webgl'); gl.getExtension('OES_texture_float_linear');
    P = { fade: prog(VQ, FADE), star: prog(VS, FS), quad: prog(VI, FI), comp: prog(VQ, PRE + Object.keys(E.img).filter(k => k[0] !== '_').map(k => `#define H_${k}\n`).join('') + S.glsl + POST) }; gl.bindVertexArray(gl.createVertexArray()); P.buf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, P.buf); gl.bufferData(gl.ARRAY_BUFFER, A.byteLength, gl.DYNAMIC_DRAW);
    E.tex.none = target(2, 2, false, gl.RGBA8).t; await Promise.all(Object.keys(E.img).filter(k => k !== 'still' && k[0] !== '_').map(async k => { E.tex[k] = await image(E.img[k], S.mips && S.mips.includes(k), k === 'atlas'); }));
    if (E.img.mk) E.mask = await pixels(E.img.mk, 480, 270); if (S.init) await S.init(); resize(); addEventListener('resize', resize); cv.addEventListener('webglcontextlost', e => { e.preventDefault(); setTimeout(() => location.reload(), 1500); });
  } catch (e) { console.error(e); window.READY = () => true; return still(E.img.still); }
  addEventListener('pointerdown', e => { if (e.button === 0 && e.target === cv) { moveTo(e.clientX, e.clientY); press(e.clientX, e.clientY); } }); addEventListener('pointermove', e => { moveTo(e.clientX, e.clientY); if (S.hot) cv.style.cursor = S.hot(E.m) ? 'pointer' : S.cursor || ''; }); document.addEventListener('pointerleave', () => { E.m.in = false; });
  E.ready = true; window.READY = () => true; const test = location.hash.includes('test'); window.hol = { E, S, step, paintFire, compose, press, moveTo, toScene, get n() { return { stars: stars.length, puffs: puffs.length, quads: quads.length, queue: queue.length }; }, toPage: (x, y) => [(x - E.view[0]) / E.view[2] * innerWidth, (y - E.view[1]) / E.view[3] * innerHeight], run(sec, dt = 1 / 60) { for (let t = 0; t < sec; t += dt) { step(dt); paintFire(dt); } compose(); } };
  const h = document.getElementById('hint'); if (h && !test) { h.textContent = S.hint; setTimeout(() => h.classList.add('on'), 1800); setTimeout(() => h.classList.remove('on'), 24000); }
  let last = performance.now(), slow = 0; if (!test) requestAnimationFrame(function f(t) { requestAnimationFrame(f); let d = Math.min(.1, (t - last) / 1000); if (d < .012) return; last = t; slow = d < .099 ? slow * .97 + (d > .027 ? .03 : 0) : slow; if (slow > .8 && E.Q > .5) { E.Q *= .8; slow = 0; resize(); } for (let k = d; k > 0; k -= .034) { const q = Math.min(k, .034); step(q); paintFire(q); } compose(); });
}
for (const k of ['contextmenu', 'dragstart', 'selectstart']) addEventListener(k, e => e.preventDefault());
