;(() => {
const C = [0, 1, 2, 3, 4, 5, 6, 7, 8].map(i => ({ q: P2('c' + i), on: 0, want: 0, s: rnd() * 99, f: 1 })), night = window.NIGHT || 8, dr = P2('dr'), sp = PACK.pos.spin; let D = { mode: 'lie', t: 0, face: 3, a: 0, v: 0 };
const light = i => { C[i].want = 1; }, kindle = () => { light(0); for (let k = night; k >= 1; k--) at(1.4 + (night - k) * .75, () => light(k)); };
function smokeAt(c) { for (let i = 0; i < 5; i++) at(i * .2, () => puff(c.q[0][0], c.q[0][1] - .012, .006, .15, U(-.005, .005), -.05, { c: [.15, .15, .17], up: .035, life: 4 })); }
SCENE({ pack: PACK, focus: [.5, .45], hint: 'Click a candle to light it or blow it out. Click the dreidel to spin it', wind: 0,
  glsl: `uniform sampler2D bg,rm,sm,l0,l1,l2,mk;uniform float S0,S1,S2,S3,S4;uniform float K[9];uniform vec4 R;uniform vec2 fr;uniform vec4 dw;
#ifdef H_s0
uniform sampler2D s0,s1,s2;uniform float A0,A1,A2,sumk;
vec2 cell(vec2 q,float n){return (vec2(mod(n,8.),floor(n/8.))+clamp(q,.004,.996))/vec2(8.,7.);}
vec3 frame(vec2 q,float n,float k){vec2 c=cell(q,n);return L(s0,c)*A0*.9+L(s1,c)*A1+L(s2,c)*A2*6.*k;}
#endif
float flakes(vec2 u){float r=0.;for(int k=0;k<5;k++){float z=float(k),sc=5.+z*z*2.6;vec2 p=u*sc+vec2(sin(t*.31+z*2.)*.35+t*(.10+.03*z),-t*(1.05+z*.42)*(1.+.08*sin(z*7.)));vec2 c=floor(p),f=fract(p);float h=hh(c+z*31.);if(h<.52){vec2 o=vec2(.5)+vec2(hh(c+5.)-.5+.18*sin(t*(.8+h)+h*40.),hh(c+9.)-.5)*.55;float d=length(f-o),R2=.055+.085*hh(c+2.)*(k==0?1.4:1.);r+=smoothstep(R2,R2*.55,d)*(.30+.7*hh(c+4.))*(k==0?.34:k==1?.55:.9);}}return r;}
vec3 scene(vec2 u,vec2 i){vec3 c=L(bg,i)*S0*.9+L(rm,i)*S1;vec3 a=L(l0,i)*S2,b=L(l1,i)*S3,d=L(l2,i)*S4;float all=a.r*K[0]+a.g*K[1]+a.b*K[2]+b.r*K[3]+b.g*K[4]+b.b*K[5]+d.r*K[6]+d.g*K[7]+d.b*K[8];c+=hue(sm,i)*all*6.;
float pane=smoothstep(.4,.6,texture(mk,i).r);if(pane>0.){float s=flakes(u);c+=s*vec3(.30,.36,.50)*.42*pane*smoothstep(0.,.05,u.y);}
#ifdef H_s0
vec2 q=(i-R.xy)/(R.zw-R.xy);if(q.x>0.&&q.x<1.&&q.y>0.&&q.y<1.){vec3 e=mix(frame(q+dw.xy,fr.x,sumk),frame(q+dw.xy,mod(fr.x,24.)==23.&&fr.x<24.?0.:min(fr.x+1.,dw.w),sumk),fr.y);vec2 g=smoothstep(vec2(0.),vec2(.09),q)*smoothstep(vec2(1.),vec2(.91),q);c=mix(c,e,g.x*g.y);}
#endif
vec4 S=spr(u,0.);c=c*(1.-S.a)+S.rgb;return c+glows(u)*vec3(1.,.80,.58)*.85;}`,
  uniforms: () => { const K = Float32Array.from(C.map(c => c.on * c.f)); return { S0: E.sc.bg, S1: E.sc.rm, S2: E.sc.l0, S3: E.sc.l1, S4: E.sc.l2, K, R: sp || [0, 0, 1, 1], A0: E.sc.s0 || 1, A1: E.sc.s1 || 1, A2: E.sc.s2 || 1, sumk: K.reduce((a, b) => a + b, 0) / 9, fr: [Math.floor(D.fr || 0), (D.fr || 0) % 1], dw: [D.wx || 0, 0, 0, D.last || 0] }; },
  init() { D.fr = D.last = 24 + D.face * 7 + 6; at(1, kindle); },
  step(dt) {
    const gust = Math.max(0, Math.sin(E.time * .43) * Math.sin(E.time * .17)) * .06; for (const c of C) { c.on += (c.want - c.on) * Math.min(1, dt * (c.want ? 2.6 : 9)); c.f = 1 + (.035 + gust) * Math.sin(E.time * 8.1 + c.s) + .035 * Math.sin(E.time * 13.3 + c.s * 2) + .025 * Math.sin(E.time * 2.9 + c.s); }
    if (D.mode === 'spin') { D.t += dt; D.v = 62 * Math.exp(-D.t * .24); D.a = (D.a + D.v * dt) % 24; D.fr = D.a; D.last = 23; D.wx = Math.sin(D.t * 1.3) * .02 + Math.sin(D.t * 9) * .004 * Math.min(1, D.t / 5); if (D.t > D.len) { D.mode = 'fall'; D.t = 0; } } if (D.mode === 'fall') { D.t += dt; D.wx *= Math.exp(-dt * 6); const k = Math.min(6, D.t * 13); D.last = 24 + D.face * 7 + 6; D.fr = 24 + D.face * 7 + k; if (k >= 6) { D.mode = 'lie'; D.wx = 0; } }
  },
  draw() { for (let i = 0; i < 9; i++) { const c = C[i]; if (c.on > .04) flame(c.q[0][0], c.q[0][1] + .008, (i ? .074 : .078) * (.3 + .7 * c.on), i + 1, Math.min(1, c.on * 1.5)); } },
  spin() { D = { mode: 'spin', t: 0, a: 0, v: 0, face: rnd() * 4 | 0, len: U(4.5, 7), wx: 0, last: 23 }; },
  candle: p => { let b = -1, bd = .046; C.forEach((c, i) => { const d = Math.abs(p.x - c.q[0][0]); if (d < bd && p.y > c.q[1][1] - .05 && p.y < c.q[2][1] + .03) { bd = d; b = i; } }); return b; }, top: p => p.x > dr[0][0] - .10 && p.x < dr[0][0] + .10 && p.y > dr[1][1] - .02 && p.y < dr[0][1] + .05,
  hot(p) { return this.candle(p) >= 0 || this.top(p); },
  press(p) { const i = this.candle(p); if (i >= 0) { const c = C[i]; if (c.want) { c.want = 0; smokeAt(c); return 'out'; } if (i && !C[0].want) { light(0); at(.9, () => light(i)); } else light(i); return 'lit'; } if (this.top(p)) { this.spin(); return 'spin'; } if (C.some(c => c.want)) { C.forEach((c, k) => at(k * .09, () => { if (c.want) { c.want = 0; smokeAt(c); } })); return 'all out'; } kindle(); return 'kindle'; }
});
})();
