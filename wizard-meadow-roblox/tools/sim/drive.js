'use strict';
// Plays the game in the simulator: New game, walk round, cast, fight, use every prompt, open menus.
process.argv[3] = '0';
const { sim, I, p } = require('./run');
const { Struct, v3, V3, V2, CF } = require('./types');
const { LuaTable } = require('./lua');
const { isA } = require('./roblox');
const { fn } = require('./std');
const step = (s) => { for (let i = 0; i < s * 30; i++) sim.frame(1 / 30); };
const UIS = sim.services.UserInputService;
const input = (type, key, pos) => { const o = new Struct('InputObject', { UserInputType: I.enumItem('UserInputType', type), KeyCode: key ? I.enumItem('KeyCode', key) : I.enumItem('KeyCode', 'Unknown'.replace('Unknown','Space')), Position: pos || v3(640, 360, 0), Delta: v3(0, 0, 0), UserInputState: I.enumItem('UserInputState', 'Begin') }); o.typeName = 'Instance'; return o; };
const press = (key) => { I.ctx = 'client'; sim.keysDown.add(key); UIS.sig('InputBegan').fire([input('Keyboard', key), false], 'client'); step(0.1); sim.keysDown.delete(key); UIS.sig('InputEnded').fire([input('Keyboard', key), false], 'client'); step(0.2); };
const click = (hold) => { I.ctx = 'client'; sim.mouseDown.add('MouseButton1'); UIS.sig('InputBegan').fire([input('MouseButton1'), false], 'client'); step(hold || 0.1); sim.mouseDown.delete('MouseButton1'); UIS.sig('InputEnded').fire([input('MouseButton1'), false], 'client'); step(0.1); };
const gui = () => p.children.find(c => c.cls === 'PlayerGui');
const findButton = (text) => gui().descendants().find(b => (b.cls === 'TextButton' || b.cls === 'ImageButton') && (b.props.Text === text || b.descendants().some(l => l.props.Text === text)));
const activate = (b) => { I.ctx = 'client'; b.sig('Activated').fire([input('MouseButton1'), 1], 'client'); b.sig('MouseButton1Click').fire([], 'client'); step(0.3); };
const root = () => p.props.Character && p.props.Character.children.find(c => c.props.Name === 'HumanoidRootPart');
const moveTo = (pos) => { const r = root(); if (r) r.props.CFrame = new CF([pos.x, pos.y + 4, pos.z]); };
const phase = (name) => console.log('=== ' + name + ' (sim ' + sim.now.toFixed(0) + 's)');

const { Connection } = require('./roblox');
const remotes = sim.services.ReplicatedStorage.children.find(c => c.props.Name === 'Remotes');
const seenMsg = new Map();
for (const r of remotes.children) if (r.cls === 'RemoteEvent') {
  r.sig('OnClientEvent').conns.push(new Connection(r.sig('OnClientEvent'), (args, I) => { const s = r.props.Name + ': ' + args.map(a => { try { return I.tostring(a); } catch (e) { return '?'; } }).join(' | ').slice(0, 160); const k = s.replace(/\d+/g, '#'); seenMsg.set(k, (seenMsg.get(k) || 0) + 1); if (seenMsg.get(k) <= 1) console.log('  <-', Buffer.from(s, 'latin1').toString('utf8')); return []; }, false, 'client'));
  r.sig('OnServerEvent').conns.push(new Connection(r.sig('OnServerEvent'), (args, I) => { const s = r.props.Name + ': ' + args.slice(1).map(a => { try { return I.tostring(a); } catch (e) { return '?'; } }).join(' | ').slice(0, 100); const k = '>' + s.replace(/[\d.-]+/g, '#'); seenMsg.set(k, (seenMsg.get(k) || 0) + 1); if (seenMsg.get(k) <= 1) console.log('  ->', s); return []; }, false, 'server'));
}
step(3);
phase('title screen');
const b = findButton('New game');
if (!b) console.log('!! no New game button'); else activate(b);
step(15);
phase('playing: cast with every slot');
for (const k of ['One', 'Two', 'Three', 'Four', 'Five']) { press(k); click(1.2); }
press('Q'); press('H');
phase('use what you look at');
{ const shownSig = sim.services.ProximityPromptService.sig('PromptShown'); const near = sim.services.Workspace.descendants().filter(d => d.cls === 'ProximityPrompt').slice(0, 30); I.ctx = 'client'; for (const pr of near) shownSig.fire([pr], 'client'); step(0.2); press('E'); step(0.5); }
phase('bag and buttons');
press('B'); step(0.5);
{ const shade = gui().descendants().find(d => d.props.Name === 'BagShade'); console.log('bag open:', shade && shade.props.Visible, 'tiles:', shade ? shade.descendants().filter(d => d.cls === 'TextButton').length : 0); }
press('B');
{ const hudb = gui().descendants().filter(d => d.cls === 'TextButton' && d.descendants().some(l => l.props.Text === 'Bag' || l.props.Text === 'Book' || l.props.Text === 'Map')); console.log('menu buttons:', hudb.length); for (const b of hudb) { activate(b); step(0.3); } press('M'); }
phase('grimoire');
press('K'); step(1);
for (const t of ['Learn', 'Study', 'Equip', 'Next', 'Prev', '>', '<', 'Close']) { const bt = findButton(t); if (bt) activate(bt); }
press('K'); step(1);
press('M'); step(1); press('M');
phase('every prompt in the world');
const prompts = sim.services.Workspace.descendants().filter(d => d.cls === 'ProximityPrompt');
console.log('prompts:', prompts.length);
for (const pr of prompts) {
  const host = pr.parent; const hp = host && isA(host.cls, 'BasePart') ? host.get('CFrame', I).p : null;
  if (hp) moveTo({ x: hp[0], y: hp[1], z: hp[2] + 4 });
  I.ctx = 'server'; pr.sig('Triggered').fire([p], 'server'); pr.sig('TriggerEnded').fire([p], 'server');
  I.ctx = 'client'; sim.services.ProximityPromptService.sig('PromptTriggered').fire([pr, p], 'client');
  step(0.3);
  // answer any dialog with the first button
  for (const t of ['Accept', 'Yes', 'Continue', 'OK', 'Close', 'Buy', 'Goodbye', 'Bye', 'Leave']) { const bt = findButton(t); if (bt && bt.parent) { activate(bt); break; } }
  if (!root() && !globalThis.__lostChar) { globalThis.__lostChar = 1; const h = p.props.Character && p.props.Character.children.find(c => c.cls === 'Humanoid'); const ch = p.props.Character; console.log('!! char', ch ? ch.props.Name + ' parent=' + (ch.parent && ch.parent.fullName()) + ' destroyed=' + ch.destroyed + ' kids=' + ch.children.map(c => c.props.Name).join('|') : 'nil'); console.log('!! character gone after prompt', pr.get('ObjectText', I), pr.get('ActionText', I), 'at', host && host.fullName(), 'health', h && h.props.Health); }
}
step(2);
phase('world map and travel');
press('M'); step(1);
const mapGui = gui().children.find(c => c.props.Name === 'WorldMap');
console.log('map open:', mapGui && mapGui.props.Enabled);
const wayButtons = mapGui ? mapGui.descendants().filter(d => d.cls === 'TextButton' && d.props.Text === '\u00e2\u0097\u0086') : [];
console.log('waystone buttons on map:', wayButtons.length);
console.log('character:', p.props.Character ? p.props.Character.props.Name + ' parent=' + (p.props.Character.parent && p.props.Character.parent.props.Name) + ' kids=' + p.props.Character.children.length : 'none');
if (!root()) { I.ctx = 'server'; sim.spawnCharacter(p); step(1); }
if (wayButtons[5]) { activate(wayButtons[5]); step(2); const r = root(); console.log('after travel, player at', r && r.get('CFrame', I).p.map(v => v.toFixed(0)).join(',')); }
press('M');
phase('wake camps across the world');
I.ctx = 'server';
const W = sim.require(sim.game.descendants().find(d => d.props.Name === 'WorldData'), I);
const Enemies = sim.require(sim.game.descendants().find(d => d.props.Name === 'Enemies' && d.cls === 'ModuleScript'), I);
const Config = sim.require(sim.game.descendants().find(d => d.props.Name === 'Config' && d.cls === 'ModuleScript'), I);
const camps = W.get('camps');
const count = () => sim.services.Workspace.descendants().filter(d => d.cls === 'Humanoid').length;
const { LuaTable: LT } = require('./lua');
for (let i = 1; i <= camps.length(); i++) {
  const c = camps.get(i); const pos = c.get('pos');
  if (!root()) { sim.spawnCharacter(p); }
  moveTo({ x: pos.x + 20, y: pos.y, z: pos.z });
  const crew = new LT(); const web = c.get('crew'); for (let k = 1; k <= web.length(); k++) crew.set(k, I.call(I.index(Config, 'kindOf'), [web.get(k)])[0]);
  const opts = new LT(); opts.set('crew', crew); opts.set('name', c.get('name'));
  const n0 = count();
  I.ctx = 'server';
  sim.spawn((args) => I.call(I.index(Enemies, 'camp'), [crew.get(1), pos, crew.length(), 12, opts]), [], 'test camp ' + c.get('name'), 'server');
  step(1);
  console.log('  ' + c.get('name').padEnd(24), 'spawned', count() - n0, 'of', crew.length());
}
// and every guardian
const gs = I.index(Config, 'Guardians');
for (let i = 1; i <= gs.length(); i++) {
  const g = gs.get(i); const pos = g.get('pos');
  if (!root()) sim.spawnCharacter(p);
  moveTo({ x: pos.x + 30, y: pos.y, z: pos.z });
  const n0 = count();
  sim.spawn(() => I.call(I.index(Enemies, 'guardianLair'), [g, pos]), [], 'test lair', 'server');
  step(1);
  console.log('  guardian ' + g.get('name').padEnd(20), 'spawned', count() - n0);
}
phase('visit every monster and fight');
const hums = () => sim.services.Workspace.descendants().filter(d => d.cls === 'Humanoid' && d.parent !== p.props.Character);
console.log('humanoids:', hums().length);
const enemies = sim.services.Workspace.descendants().filter(d => d.cls === 'Model' && d.children.some(c => c.cls === 'Humanoid') && !sim.players.some(pl => pl.props.Character === d) && d.attrs.size >= 0);
let n = 0;
for (const e of enemies.slice(0, 400)) {
  const r = e.children.find(c => c.props.Name === 'HumanoidRootPart'); if (!r || e.destroyed) continue;
  const pos = r.get('CFrame', I).p; moveTo({ x: pos[0] + 12, y: pos[1], z: pos[2] });
  step(0.5); click(0.5);
  I.ctx = 'server';
  const h = e.children.find(c => c.cls === 'Humanoid');
  if (h && !h.destroyed && e.parent && sim.services.Workspace.descendants().includes(e) && e.parent.props.Name !== 'People') { h.newindex('Health', 0, I); }
  step(0.3); n++;
}
console.log('fought', n);
{ const looks = sim.services.Workspace.children.find(c => c.props.Name === 'OriginalLooks'); console.log('monster rig parts on screen:', looks ? looks.children.filter(c => /~/.test(c.props.Name)).length : 0); }
step(5);
phase('dying and coming back');
I.ctx = 'server';
const ph = p.props.Character && p.props.Character.children.find(c => c.cls === 'Humanoid');
if (ph) ph.newindex('Health', 0, I);
step(6);
sim.spawnCharacter(p);
step(5);
phase('a long while');
step(60);
console.log('--- done. errors:', sim.logs.filter(l => l.kind === 'ERROR' || l.kind === 'JSERROR').length, 'unique lines', sim.seen.size);
console.log('unimplemented:', [...sim.unimplSet.entries()].map(([k, v]) => k + 'x' + v).join(', '));
