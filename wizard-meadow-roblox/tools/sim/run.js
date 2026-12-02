'use strict';
// node run.js <projectDir> [seconds] [--verbose]
const { Sim } = require('./sim');
const { isA } = require('./roblox');
const { fn } = require('./std');
const dir = process.argv[2] || require('path').join(__dirname, '..', '..');
const secs = +(process.argv[3] || 20);
const sim = new Sim({ verbose: process.argv.includes('--verbose'), prints: process.argv.includes('--prints') });
const I = sim.I;
const t0 = Date.now();
sim.build(dir);
// the simulator is slow: build only part of the land, the map and the scenery (the game code is otherwise untouched)
const patch = (name, from, to) => { const m = sim.game.descendants().find(d => d.props.Name === name && d.cls === 'ModuleScript'); if (m && m.source.includes(from)) m.source = m.source.replace(from, to); else if (m) console.log('(patch not applied to ' + name + ')'); };
patch('Land', 'Land.chunks = #list', 'while #list > 30 do table.remove(list) end Land.chunks = #list');
patch('Land', 'Land.buildNear(', 'Land.buildNear(');
patch('WorldMap', 'local RES = 256', 'local RES = 24');
patch('LandView', 'LandView.total = #list', 'while #list > 8 do table.remove(list) end LandView.total = #list');
const scripts = (root, cls) => root.descendants().filter(d => d.cls === cls && d.props.Enabled !== false);
// the server
sim.threadLimit = 3000;
for (const s of scripts(sim.services.ServerScriptService, 'Script')) sim.runScript(s, 'server');
for (const s of scripts(sim.services.Workspace, 'Script')) sim.runScript(s, 'server');
console.log('--- server started in', Date.now() - t0, 'ms; sim time', sim.now.toFixed(1));
for (let i = 0; i < 30; i++) sim.frame(1 / 30);
// a player joins
I.ctx = 'server';
const p = sim.addPlayer();
if (sim.services.Players.get('CharacterAutoLoads', I) !== false) sim.spawnCharacter(p);
for (let i = 0; i < 10; i++) sim.frame(1 / 30);
// their scripts
I.ctx = 'client';
for (const g of sim.services.StarterGui.children) { const c = sim.clone(g, I); c.setParent(p.children.find(x => x.cls === 'PlayerGui'), I); }
for (const s of scripts(sim.services.ReplicatedFirst, 'LocalScript')) sim.runScript(s, 'client');
const ps = p.children.find(x => x.cls === 'PlayerScripts');
for (const s of sim.services.StarterPlayer.children.find(c => c.cls === 'StarterPlayerScripts').children) { const c = sim.clone(s, I); c.setParent(ps, I); }
sim.clientStarted = true;
for (const s of scripts(ps, 'LocalScript')) sim.runScript(s, 'client');
console.log('--- client started; sim time', sim.now.toFixed(1));
module.exports = { sim, I, p };
if (require.main === module) {
  for (let i = 0; i < secs * 30; i++) sim.frame(1 / 30);
  console.log('--- ran', secs, 's of frames in', Date.now() - t0, 'ms');
  const errs = sim.logs.filter(l => l.kind === 'ERROR' || l.kind === 'JSERROR').length;
  console.log('errors:', errs, ' unique log lines:', sim.seen.size);
  console.log('unimplemented methods used:', [...sim.unimplSet.entries()].map(([k, v]) => k + 'x' + v).join(', '));
  if (sim.meshParts) console.log('mesh parts built:', sim.meshParts, 'triangles:', sim.meshTris);
  if (sim.voxels) console.log('voxels written:', sim.voxels);
}
