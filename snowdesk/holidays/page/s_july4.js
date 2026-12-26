;(() => {
const hz = P2('hz')[0][1], fl = P2('flag'), pole = P2('pole')[0], far = P2('far')[0][1], trail = []; let next = 2.5, lamps = 1, lampW = 1, spark = 0, sq = 0;
LOOK = [['willow'], ['chrys', 'gold', 'red'], ['chrys', 'silver', 'blue'], ['peony', 'red', 'silver'], ['peony', 'blue', 'silver'], ['peony', 'silver', 'red'], ['palm'], ['crackle'], ['strobe'], ['ring', 'red'], ['ring', 'blue'], ['willow']]; Object.assign(FW, { y0: far - .010, size: 1.05, spread: .8 });
SCENE({ pack: PACK, focus: [.5, .5], hint: 'Move the mouse to draw with a sparkler. Click the sky for fireworks', wind: .0042, linger: .15,
  glsl: `uniform sampler2D bg,lp,bu,sp4,mk;uniform float S0,S1,S2,S3,lampk,spk;uniform vec3 F;uniform vec4 FA;uniform vec2 FB;
float star5(vec2 p){float a=atan(p.x,-p.y),r=length(p),k=1.2566371;a=mod(a+k*.5,k)-k*.5;vec2 q=r*vec2(cos(a),abs(sin(a)));vec2 A=vec2(1.,0.),B=.382*vec2(cos(k*.5),sin(k*.5));vec2 e=B-A,w=q-A;return e.x*w.y-e.y*w.x;}
vec4 flag(vec2 u){vec2 p=(u-FA.xy)/FA.zw;if(p.x<-.02||p.x>1.05||p.y<-.35||p.y>1.4)return vec4(0);float x=p.x;float sw=t*4.2,a=.062*smoothstep(0.,.5,x)+.03*x;float ph=x*7.5-sw+p.y*.9;float wv=a*sin(ph)+a*.4*sin(ph*1.9+1.3)+.10*x*x;float sl=a*7.5*cos(ph)+a*.76*7.5*cos(ph*1.9+1.3);x*=1.+.05*sin(sw*.6);
float y=p.y-wv;if(x<0.||x>1.||y<0.||y>1.)return vec4(0);float ax=.0016/FA.z,ay=.0016/FA.w;float s=fract(y*6.5);vec3 c=mix(vec3(.40,.016,.028),vec3(.74,.71,.66),smoothstep(.5-ay*6.5,.5+ay*6.5,s)*(1.-smoothstep(1.-ay*6.5,1.,s)));
if(x<.4&&y<.53846){c=vec3(.016,.028,.115);vec2 g=vec2(x/.4*12.,y/.53846*10.);vec2 n=floor(g+.5);if(mod(n.x+n.y,2.)<.5&&n.x>.5&&n.x<11.5&&n.y>.5&&n.y<9.5){vec2 d=(g-n)*vec2(1.,1.)/.80;float e=star5(d);c=mix(c,vec3(.74,.71,.66),smoothstep(-.05,.22,e)*step(length(d),1.));}}
c*=1.+.35*(vn(p*vec2(160.,90.))-.5)*.4;float lit=.72+.34*sl*1.1;return vec4(c*clamp(lit,.25,1.5),smoothstep(0.,ax,x)*smoothstep(0.,ax,1.-x)*smoothstep(0.,ay,y)*smoothstep(0.,ay,1.-y));}
vec3 lit(vec2 j,vec2 u){vec3 c=L(bg,j)*S0*1.25+L(lp,j)*S1*lampk+L(bu,j)*S2*F*.55;float d=length(u-mo.xy);c+=L(sp4,j)*S3*spk*1.6/(1.+d*d*9.);return c;}
vec3 scene(vec2 u,vec2 i){vec4 m=texture(mk,i);float water=smoothstep(.4,.6,m.r),sky=m.b;vec2 nn=vec2(0),j=i;
if(water>0.){float z=1./max(u.y-${hz.toFixed(4)},.012);vec2 w=vec2((u.x-AR*.5)*z,z)*vec2(1.5,2.2);nn=vec2(vn(w+vec2(t*.3,t*.6))+.5*vn(w*2.7-vec2(t*.5,-t*.8)),vn(w*1.2+vec2(7.-t*.35,t*.7))+.5*vn(w*3.1+vec2(t*.6,3.)))-.75;float k=smoothstep(${far.toFixed(4)},.95,u.y);vec2 g=i+nn*vec2(.0014+.005*k,.003+.012*k);if(texture(mk,g).r>.6)j=g;}
vec3 c=lit(j,u);if(sky>.5)c+=stars(u,.035)*vec3(.9,.95,1.1)*.30*smoothstep(.40,.0,u.y);
float vis=sky;vec4 S=spr(u,0.);c=c*(1.-S.a*vis)+S.rgb*vis;vec3 X=fire(u,0.)*max(vis,mo.w);X+=glowf(u)*(.35+.65*sky)+c*soft(u,7.)*9.*sky;
if(water>0.){vec3 r=vec3(0);float W=0.;for(int k=0;k<11;k++){float d=float(k)*.055+hh(gl_FragCoord.xy+fract(t))*.05,wt=exp(-d*3.6);vec2 p=vec2(u.x+nn.x*(.02+d*.10),2.*${far.toFixed(4)}-u.y-d*.9+nn.y*.02);r+=fire(p,2.2+d*2.)*wt;W+=wt;}float gli=smoothstep(.30,.95,nn.y+.72+nn.x*.35);X+=r/W*(.75+2.5*gli)*water;}
vec4 f=flag(u);if(f.a>0.){vec3 li=vec3(.135,.125,.135)+vec3(.20,.12,.06)*lampk*.35+F*.26+vec3(.5,.34,.18)*spk*.12/(1.+dot(u-mo.xy,u-mo.xy)*9.);c=mix(c,f.rgb*li*1.5,f.a);X*=1.-f.a*.8;}
c+=X;c+=fire(u,0.)*0.;return c;}`,
  uniforms: () => ({ S0: E.sc.bg, S1: E.sc.lp, S2: E.sc.bu, S3: E.sc.sp4, lampk: lampW * (1 + .02 * Math.sin(E.time * 9)), spk: spark * (1 + .25 * (rnd() - .5)), F: burstLight(), FA: [fl[0][0] + .002, fl[0][1], fl[2][0] - fl[0][0], fl[1][1] - fl[0][1]], mo: [E.m.x, E.m.y, 1, 1] }),
  step(dt) {
    if (E.time > next) { shoot(U(.12, .92) * AR, U(.10, .34)); if (rnd() < .3) at(U(.2, .6), () => shoot(U(.12, .92) * AR, U(.10, .34), U(.55, .8))); next = E.time + U(3.5, 8); } stepShells(dt); lampW += (lamps - lampW) * Math.min(1, dt * 6);
    const m = E.m, live = m.in && E.time - m.moved < 2.5; spark += ((live ? 1 : 0) - spark) * Math.min(1, dt * (live ? 9 : 2.2)); if (spark > .03) { sq += dt * 420 * spark; while (sq > 1) { sq--; const a = rnd() * TAU, v = U(.10, .52), q = rnd() < .1; star(m.x, m.y, Math.cos(a) * v, Math.sin(a) * v, U(.08, .34), rnd() < .5 ? [1, .72, .34] : [1, .88, .62], { i: U(1.6, 4.5), w: .0007, drag: 2.4, g: 2.2, pop: 0, sp: q }); } }
    for (let i = trail.length; i--;) if ((trail[i].a += dt) > 2.6) trail.splice(i, 1);
  },
  move(p, ox, oy) { if (hyp(p.x - ox, p.y - oy) > .0008 && trail.length < 900) trail.push({ x0: ox, y0: oy, x1: p.x, y1: p.y, a: 0, c: rnd() }); },
  sparks(put, I) { for (const s of trail) { const k = Math.exp(-s.a * 1.15) * (1 - s.a / 2.6); put(s.x0, s.y0, s.x1, s.y1, [1, .62 + .12 * s.c, .26], 2.1 * k * I, .0021); } if (spark > .03) put(E.m.x, E.m.y, E.m.x, E.m.y, [1, .92, .76], 9 * spark * I, .0042); },
  hot: () => true, press(p) { if (p.x > fl[0][0] - .02 && p.x < fl[2][0] && p.y > fl[0][1] - .05 && p.y < fl[1][1] + .06) { [['peony', 'red', 'silver'], ['peony', 'silver'], ['peony', 'blue', 'silver']].forEach((l, i) => at(i * .35, () => shoot((.2 + i * .28) * AR, .2, .95, l))); return 'flag'; } const s = E.mask(p.x, p.y); if (s[2] > 128 || p.y < far) { shoot(p.x, Math.min(p.y, far - .14)); return 'sky'; } if (s[0] > 128) { shoot(p.x, U(.12, .3)); return 'water'; } lamps = lamps ? 0 : 1; return 'lamps'; }
});
})();
