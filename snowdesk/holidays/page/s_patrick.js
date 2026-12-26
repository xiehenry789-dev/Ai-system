;(() => {
const hz = P2('hz')[0][1], place = () => { let x, y; do { x = U(.07, AR - .07); y = U(.735, .945); } while (x > pot[1][0] - .08 && x < pot[2][0] + .08); return [x, y, 1.3 * PACK.pos._cam.f * AR / (y - hz)]; }, pot = P2('pot'), anti = P2('sun')[0], F = PACK.pos._cam.f * AR, coins = [], fades = []; let rain = 0, wr = 0, storm = 0, bow = .0, wb = 0, wet = 0, next = 16, found = 0, luck = 0, cl = null, glint = 3, flash = 0;
const hide = () => { const n = place(); cl = { q: n, t: E.time, a: 0, r: U(-.6, .6), z: clamp(.050 * F / n[2] * .92, .012, .034), got: 0 }; };
function shower(sec = 7) { if (wr > .5) return; wr = 1; wb = 0; at(sec, () => { wr = 0; }); at(sec * .72, () => { wb = 1; }); at(sec + 26, () => { wb = 0; }); next = E.time + sec + U(45, 80); }
function burst(n = 14, x = (pot[1][0] + pot[2][0]) / 2, y = pot[0][1] + .01) { for (let i = 0; i < n; i++) at(i * .018, () => { if (coins.length > 70) coins.shift(); coins.push({ x: x + U(-.06, .06), y: y + U(-.01, .01), vx: U(-.34, .34), vy: U(-.95, -.55), p: rnd() * 8, w: U(9, 19) * (rnd() < .5 ? -1 : 1), z: U(.013, .017), g: U(.90, .985), r: U(-.5, .5), age: 0, b: 0, s: rnd() * 9 }); }); }
SCENE({ pack: PACK, focus: [.6, .55], hint: 'Click the sky for rain and a rainbow. Click the gold. There is one four-leaf clover, can you find it?', mips: ['mk'], wind: 0, G: .02,
  glsl: `uniform sampler2D bg,sk,mk;uniform float S0,S1,dark,bow,wr,luck,wet;uniform vec4 an;uniform float fl;
vec3 spec(float x){vec3 c=clamp(vec3(1.5)-abs(vec3(4.*x)-vec3(3.05,2.05,1.0)),0.,1.);c.r+=.42*smoothstep(.22,.0,x);return c*smoothstep(0.,.10,x)*smoothstep(1.,.88,x);}
vec3 scene(vec2 u,vec2 i){float sky=texture(mk,i).b,ss=smoothstep(.55,1.,textureLod(mk,i,5.).b)*smoothstep(.5,.9,textureLod(mk,i,3.).b);vec3 a,b;
float land=1.-sky;float gr=smoothstep(.64,1.,u.y)*land;vec2 j=i;j.x+=(vn(vec2(u.x*7.-t*1.1,u.y*5.+t*.3))-.5)*.0045*gr*gr+(vn(vec2(u.x*46.-t*2.2,u.y*30.))-.5)*.0013*gr;
if(ss>0.){float T=t/46.,p0=fract(T),p1=fract(T+.5);vec2 v=vec2(.055,.004)*ss*(.35+1.3*smoothstep(.45,.0,u.y));vec2 q0=i-v*(p0-.5),q1=i-v*(p1-.5);float w=abs(p0-.5)*2.;a=mix(L(bg,q0),L(bg,q1),w);b=mix(L(sk,q0),L(sk,q1),w);}else{a=L(bg,j);b=L(sk,j);}
a*=S0;b*=S1;float sh=fb(vec2(u.x*1.1-t*.022,(u.y-${hz.toFixed(3)})*2.6+t*.006)*1.6);sh=smoothstep(.36,.60,sh);float far=land*smoothstep(${(hz - .03).toFixed(3)},${(hz + .01).toFixed(3)},u.y+.30);float sun=mix(1.,mix(.42,1.08,sh),land*(1.-dark));sun*=mix(1.,.10+.06*sh,dark);
vec3 c;vec3 full=a+b;if(sky>.01){float l=dot(full,vec3(.3,.5,.2));float n=fb(u*vec2(2.2,4.)+vec2(-t*.05,t*.01));vec3 st=mix(vec3(.105,.125,.155),vec3(.30,.335,.38),smoothstep(.25,.8,n))*(.55+.6*smoothstep(.0,.46,u.y))*(.75+.35*l);vec3 s2=mix(full,st,dark*.93);c=mix(a*sun+b*mix(1.,.62,dark),s2,sky);}else c=a*sun+b*mix(1.,.62,dark);
vec3 r=normalize(vec3((u.x-AR*.5)/an.z,(.5-u.y)/an.z,1.)),q=normalize(vec3((an.x-AR*.5)/an.z,(.5-an.y)/an.z,1.));float an_=degrees(acos(clamp(dot(r,q),-1.,1.)));float x=(42.7-an_)/2.7;vec3 rb=vec3(0);if(x>0.&&x<1.)rb=spec(x);float y=(an_-50.4)/3.6;if(y>0.&&y<1.)rb+=spec(y)*.30*(.35+luck);float ins=smoothstep(42.4,34.,an_)*0.+(1.-smoothstep(39.8,40.4,an_))*.045;
float vis=max(sky,smoothstep(.66,.55,u.y)*.75)*(.72+.28*fb(u*vec2(3.,5.)+t*.02));vis*=smoothstep(.70,.60,u.y);c=mix(c,c*(1.-.12*smoothstep(42.6,44.,an_)*(1.-smoothstep(49.,50.5,an_))),bow*vis);c+=(rb*vec3(.60,.50,.62)*.62*(1.+.5*luck)+ins)*bow*vis;
if(wr>.01){float s=0.;for(int k=0;k<5;k++){float z=float(k);vec2 g=u*vec2(48.+z*34.,1.9+z*1.0)+vec2(u.y*(5.5+z*2.4),-t*(7.6-z*.45));vec2 ce=floor(g),f=fract(g);float h=hh(ce+z*13.);s+=step(.66,h)*exp(-pow((f.x-.5)*(8.5-z*.7),2.))*smoothstep(0.,.4,f.y)*smoothstep(1.,.75,f.y)*(.30-.045*z);}float hz_=(1.-exp(-3.*(1.-smoothstep(${(hz).toFixed(3)},.70,u.y))))*.0;vec3 mist=vec3(.30,.34,.38);float d=smoothstep(.68,.44,u.y)*land*.62+.10;c=mix(c,mist,d*wr*(.75+.25*fb(vec2(u.x*2.-t*.3,u.y*1.5))));c+=vec3(.62,.70,.78)*s*wr*.42;}
c*=1.+wet*land*gr*.25*smoothstep(.62,.95,vn(u*vec2(210.,150.)));
vec4 S=spr(u,0.);c=c*(1.-S.a)+S.rgb;return c+glows(u)*.8+fire(u,0.)+glowf(u)*.4;}`,
  uniforms: () => ({ S0: E.sc.bg, S1: E.sc.sk, dark: storm, bow, wr: rain, luck, wet, an: [anti[0], anti[1], F, 0] }),
  init() { hide(); at(4, () => shower(5)); },
  step(dt) {
    rain += (wr - rain) * dt * .9; storm += (wr - storm) * dt * (wr ? .75 : .45); bow += ((wb ? 1 : 0) - bow) * dt * (wb ? .45 : .16); wet += ((rain > .3 || bow > .3 ? 1 : 0) - wet) * dt * .4; luck *= Math.exp(-dt * .10); if (E.time > next) shower();
    if (cl) { cl.a = Math.min(1, cl.a + dt); if (E.time > glint) { cl.g = E.time; glint = E.time + U(7, 12); } if (cl.got) { cl.got += dt; if (cl.got > 3.2) hide(); } }
    for (let i = coins.length; i--;) { const c = coins[i]; c.age += dt; if (c.done) { c.done += dt; if (c.done > 9) coins.splice(i, 1); continue; } c.vy += 2.3 * dt; c.x += c.vx * dt; c.y += c.vy * dt; c.p += c.w * dt; if (c.y > c.g && c.vy > 0 && c.x > pot[1][0] - .05 && c.x < pot[2][0] + .05) { if (c.y > 1.1) coins.splice(i, 1); } else if (c.y > c.g && c.vy > 0) { if (c.b++ < 1) { c.vy *= -.28; c.vx *= .4; c.w *= .5; } else { c.done = .001; c.y = c.g; } } if (rnd() < dt * .8) star(c.x, c.y, 0, 0, .1, [1, .9, .6], { i: 3, w: .002, g: 0 }); }
    if (rnd() < dt * 1.3 * (1 - storm)) star(mix(pot[1][0], pot[2][0], U(.12, .88)), pot[0][1] + U(-.012, .022), 0, 0, U(.15, .3), [1, .88, .55], { i: 2.2, w: .0016, g: 0 });
  },
  draw() {
    const A_ = E.pos.atlas, br = mix(1, .34, storm);
    if (cl && A_.clover) { const near_ = clamp(1 - hyp(E.m.x - cl.q[0], E.m.y - cl.q[1]) / .12), up = cl.got ? ease(clamp(cl.got / .7)) : 0, z = mix(cl.z * (1 + .04 * Math.sin(E.time * 1.4) + near_ * .15), .075, up), a = cl.a * (cl.got > 2.4 ? clamp((3.2 - cl.got) / .8) : 1), r = cl.r + .05 * Math.sin(E.time * 1.1) + up * .6, c = Math.cos(r), s = Math.sin(r), x = cl.q[0], y = cl.q[1] - z * .3 - up * .14, k = br * (1.05 + near_ * .25 + up * .5); quad(x, y, z * c, z * s, -z * s, z * c, A_.clover, [k, k, k], a); const g = cl.g ? (E.time - cl.g) / .9 : 2; if (g < 1 && !cl.got) glow(x + z * .3, y - z * .3, .014 * Math.sin(g * Math.PI), [1, 1, .85], .9); if (cl.got) glow(x, y, z * 2.1, [1, .95, .55], .10 * a); }
    for (const c of coins) { const n = ((Math.floor(c.p) % 8) + 8) % 8, d = c.done || 0, a = d > 7.5 ? clamp((9 - d) / 1.5) : 1, cs = Math.cos(c.r), sn = Math.sin(c.r), k = br * 1.05; if (d) quad(c.x, c.y, c.z, 0, 0, c.z * .42, A_.c0, [k * .8, k * .8, k * .8], a); else quad(c.x, c.y, c.z * cs, c.z * sn, -c.z * sn, c.z * cs, A_['c' + n], [k, k, k], a); }
  },
  potAt: p => p.x > pot[1][0] - .05 && p.x < pot[2][0] + .05 && p.y > pot[0][1] - .06, clAt: p => cl && !cl.got && hyp(p.x - cl.q[0], p.y - cl.q[1] + cl.z * .3) < cl.z * 1.35,
  hot(p) { return this.potAt(p) || this.clAt(p) || E.mask(p.x, p.y)[2] > 128; },
  press(p) { if (this.clAt(p)) { cl.got = .001; found++; luck = 1.6; wr = 0; wb = 1; at(30, () => { wb = 0; }); burst(34); return 'clover'; } if (this.potAt(p)) { burst(14); return 'coins'; } if (E.mask(p.x, p.y)[2] > 128 || p.y < .60) { shower(); return 'rain'; } for (let i = 0; i < 9; i++) star(p.x + U(-.01, .01), p.y, U(-.14, .14), U(-.24, -.06), U(.3, .6), [.55, .75, .45], { i: .9, w: .001, g: 14, drag: 1 }); return 'grass'; },
  probe: () => ({ rain: +rain.toFixed(2), bow: +bow.toFixed(2), storm: +storm.toFixed(2), coins: coins.length, found, cl: cl && cl.q })
});
})();
