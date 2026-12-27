// one good moment from each scene, as it looks on the real page
const { chromium } = require('playwright'), fs = require('fs'), L = `for(const l of ['lan0','lan3'])0;`; const T = {
 newyear: `ny.run(1,.05);ny.press(420,150);ny.press(760,250);ny.press(1180,180);ny.run(1.5,1/30);ny.press(600,140);ny.run(1.1,1/30)`,
 lunar: `hol.run(1,.05);hol.press(300,560);hol.press(560,570);hol.press(720,610);hol.run(7,.1);hol.press(1210,300);hol.run(1.1,1/30)`,
 valentine: `hol.run(2.8,1/30)`,
 patrick: `hol.run(1,.1);hol.press(300,100);hol.run(11,.1);`,
 easter: `hol.run(1,.1);for(const [x,c] of [[195,285],[415,820],[640,115],[860,645]]){hol.press(c,632);hol.moveTo(x,440,10);hol.press(x,445);hol.press(x,415);}hol.press(400,100);hol.run(1.5,.05)`,
 eid: `hol.run(9,.1);const q=P2('lan2');hol.press(...hol.toPage(q[0][0],q[0][1]));hol.press(640,650);hol.run(1,.05)`,
 july4: `hol.run(1,.05);hol.press(250,110);hol.press(520,150);hol.run(2.35,1/30)`,
 halloween: `hol.run(1,.05);hol.moveTo(560,330,10);hol.run(1.5,1/30);hol.press(600,110);hol.run(.6,1/30)`,
 diwali: `hol.run(7,.1);hol.press(700,560);hol.run(9,.1)`,
 thanksgiving: `hol.run(3,.05);hol.press(300,60);hol.run(1.6,1/30)`,
 hanukkah: `hol.run(16,.1);hol.press(904,616);hol.run(1.2,1/30)`,
 christmas: `hol.run(8.2,1/30);let n=0;while(n++<400&&!(snow.santa&&snow.santa.x>innerWidth*.30&&snow.santa.x<innerWidth*.80))hol.step(1/30);hol.run(.1,1/30)` };
(async () => { const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--allow-file-access-from-files'] }); for (const id of process.argv.slice(2)) { const p = await b.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1.5 }); p.on('pageerror', e => console.log(id, 'ERR', String(e.stack || e).slice(0, 400))); await p.goto('file://' + __dirname + '/dist/index.html#' + id + ',test'); await p.waitForFunction('window.READY && READY() && (window.hol || window.ny)', null, { timeout: 25000 }); await p.evaluate(T[id]); const d = await p.evaluate(`(()=>{(window.hol||window.ny).compose();const a=document.querySelectorAll('canvas'),k=document.createElement('canvas');k.width=1920;k.height=1080;const g=k.getContext('2d');g.imageSmoothingQuality='high';for(const c of a)g.drawImage(c,0,0,1920,1080);return k.toDataURL('image/jpeg',.94)})()`); fs.writeFileSync(__dirname + '/shot/' + id + '.jpg', Buffer.from(d.split(',')[1], 'base64')); console.log(id); await p.close(); } await b.close(); })();
