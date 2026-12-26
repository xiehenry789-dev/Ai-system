;(() => {
const lamps = [0, 1, 2, 3, 4, 5].map(i => ({ p: P2('lan' + i), on: 0, want: 0, f: 1, s: rnd() * 99 })), rip = []; let shootT = 14;
SCENE({ pack: PACK, focus: [.5, .55], hint: 'Click the lanterns to light them, and touch the water', far: 1, wind: 0,
  glsl: `uniform sampler2D bg,sm,l0,l1,mk;uniform float S0,S2,S3;uniform float K[6];uniform vec4 R[8];uniform vec4 lp[6];
vec3 scene(vec2 u,vec2 i){vec4 m=texture(mk,i);vec2 j=i;float pool=smoothstep(.5,.9,m.r);
if(pool>0.){float z=.30/max(u.y-.52,.02);vec2 w=vec2((u.x-AR*.5)*z*2.2,z*3.);vec2 n=vec2(vn(w*3.+vec2(t*.25,t*.4))+.5*vn(w*7.-vec2(t*.5,t*.3)),vn(w*3.4+vec2(9.-t*.3,t*.35))+.5*vn(w*8.+vec2(t*.4,2.)))-.75;n*=.0016;
for(int k=0;k<8;k++){if(R[k].w<=0.)continue;vec2 d=(u-R[k].xy)*vec2(1.,2.4+(.9-u.y)*3.);float l=length(d),a=R[k].z,f=l-a*.17;float q=sin(f*150.)*exp(-f*f*900.)*exp(-a*1.1)*R[k].w;n+=d/max(l,.004)*q*.0062;}
vec2 g=i+n*vec2(.75,1.3);if(texture(mk,g).r>.5)j=g;else j=i+n*vec2(.2,.35);}
vec3 c=L(bg,j)*S0*1.35;vec3 a=L(l0,j)*S2,b=L(l1,j)*S3;
c+=hue(sm,j)*(a.r*K[0]+a.g*K[1]+a.b*K[2]+b.r*K[3]+b.g*K[4]+b.b*K[5]);
if(m.b>.5)c+=stars(u,.055)*vec3(.9,.95,1.1)*.55*smoothstep(.42,.05,u.y);
c+=fire(u,0.)*(m.b)+glowf(u)*.6;return c;}`,
  uniforms: () => ({ S0: E.sc.bg, S2: E.sc.l0, S3: E.sc.l1, K: Float32Array.from(lamps.map(l => l.on * l.f * 9.5)), R: Array.from({ length: 8 }, (_, i) => rip[i] ? [rip[i].x, rip[i].y, rip[i].a, rip[i].w] : [0, 0, 0, 0]) }),
  init() { lamps.forEach((l, i) => at(1.2 + i * .9, () => { l.want = 1; })); },
  step(dt) {
    for (const l of lamps) { l.on += (l.want - l.on) * Math.min(1, dt * (l.want ? 2.2 : 5)); l.f = 1 + .05 * Math.sin(E.time * 7.3 + l.s) + .05 * Math.sin(E.time * 11.9 + l.s * 3) + .03 * Math.sin(E.time * 3.1 + l.s); }
    for (let i = rip.length; i--;) if ((rip[i].a += dt) > 5) rip.splice(i, 1); if (E.time > shootT) { const x = U(.2, 1.5), d = rnd() < .5 ? 1 : -1; star(x, U(.02, .10), d * U(.5, .8), U(.10, .2), .7, [.9, .95, 1], { i: 3, drag: .2, g: 0, em: 90, el: .4, ec: [.7, .8, 1], ei: .5 }); shootT = E.time + U(18, 45); }
    if (rnd() < dt * .16) { const y = U(.70, .96); rip.push({ x: AR / 2 + U(-.1, .1) * (y - .4) * 4, y, a: 0, w: .35 }); if (rip.length > 8) rip.shift(); }
  },
  move(p, ox, oy) { if (this.water(p) && hyp(p.x - (this.lx || 0), p.y - (this.ly || 0)) > .035) { this.lx = p.x; this.ly = p.y; rip.push({ x: p.x, y: p.y, a: 0, w: .4 }); if (rip.length > 8) rip.shift(); } },
  water: p => E.mask(p.x, p.y)[0] > 128, lamp: p => lamps.find(l => near(p, l.p[0], Math.max(.05, hyp(l.p[2][0] - l.p[1][0], l.p[2][1] - l.p[1][1]) * .62))),
  hot(p) { return this.lamp(p) || this.water(p); },
  press(p) { const l = this.lamp(p); if (l) { l.want = l.want ? 0 : 1; return 'lamp'; } if (this.water(p)) { rip.push({ x: p.x, y: p.y, a: 0, w: 1.4 }); if (rip.length > 8) rip.shift(); return 'water'; } const [r, g, b] = E.mask(p.x, p.y); if (b > 128) { const d = p.x > .9 ? -1 : 1; star(p.x, p.y, d * .7, .16, .8, [.9, .95, 1], { i: 3.4, drag: .2, g: 0, em: 90, el: .4, ec: [.7, .8, 1], ei: .5 }); return 'sky'; } const any = lamps.some(l => l.want); lamps.forEach((l, i) => at(i * .25, () => { l.want = any ? 0 : 1; })); return 'all'; }
});
})();
