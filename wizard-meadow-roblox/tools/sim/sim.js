'use strict';
const fs = require('fs'), path = require('path');
const { Interp, LuaTable, LuaError, ThreadStop, UserData, typeofR, truthy, isUD } = require('./lua');
const { makeStd, tbl, arr, fn, fnA } = require('./std');
const T = require('./types');
const { V3, V2, CF, Color3, Struct, v3 } = T;
const R = require('./roblox');
const { Inst, Signal, EnumItem, Enums, members, isA, CLASSES } = R;

const PASS = Symbol('pass');

class Sim {
  constructor(opts) {
    this.opts = opts || {};
    this.I = new Interp();
    this.I.sim = this;
    this.now = 0;
    this.queue = [];
    this.logs = [];
    this.seen = new Map();
    this.unimplSet = new Map();
    this.PASS = PASS;
    this.readers = {}; this.writers = {}; this.methods = {};
    this.requireCache = { server: new Map(), client: new Map() };
    this.thread = null;
    this.renderSteps = [];
    this.players = [];
    this.tagged = new Map();
    this.tagSignals = {};
    this.keysDown = new Set();
    this.mouseDown = new Set();
    const I = this.I;
    const t0 = process.hrtime.bigint(); I.clock = () => this.now + 1000 + Number(process.hrtime.bigint() - t0) / 1e9 / 50;
    I.ctx = 'server';
    const enums = new Enums();
    I.enums = enums;
    I.enumItem = (en, name) => enums.index(en, I).index(name, I);
    makeStd(I, (kind, msg) => this.log(kind, msg));
    T.install(I, I.G);
    this.setupGlobals();
    this.setupMembers();
  }
  log(kind, msg) {
    const ctx = this.I.ctx;
    if (kind === 'print' && !this.opts.prints) { this.logs.push({ kind, msg, ctx, t: this.now }); return; }
    const key = kind + msg.replace(/\d+(\.\d+)?/g, '#');
    const n = (this.seen.get(key) || 0) + 1; this.seen.set(key, n);
    this.logs.push({ kind, msg, ctx, t: this.now });
    if (n <= 1 || this.opts.verbose) console.log('[' + ctx + ' ' + this.now.toFixed(1) + 's ' + kind + '] ' + msg.replace(/[\x80-\xff]+/g, s => { try { return Buffer.from(s, 'latin1').toString('utf8'); } catch (e) { return s; } }));
  }
  note(msg, I) { this.log('note', msg + ' @ ' + I.file + ':' + I.line); }
  unimpl(name) { const n = (this.unimplSet.get(name) || 0) + 1; this.unimplSet.set(name, n); }
  inst(cls, I, check) {
    I = I || this.I;
    const c = CLASSES[cls];
    if (!c) throw I.err('Unable to create an Instance of type "' + cls + '"');
    if (check && c.Tags && (c.Tags.includes('NotCreatable') || c.Tags.includes('Service')) && !['EditableMesh', 'EditableImage'].includes(cls)) throw I.err('Unable to create an Instance of type "' + cls + '"');
    const o = new Inst(this, cls, I);
    if (isA(cls, 'BasePart')) o.props.CFrame = new CF();
    return o;
  }
  // ── threads ──
  spawn(f, args, label, ctx) {
    const I = this.I;
    const prevT = this.thread, prevCtx = I.ctx, depth = I.stack.length, cd = I.callDepth, pf = I.file, pl = I.line;
    this.thread = { waits: 0, label, limit: this.threadLimit || 3000 };
    if (ctx) I.ctx = ctx;
    try { I.call(f, args || []); }
    catch (e) { this.report(e, label); }
    finally { this.thread = prevT; I.ctx = prevCtx; I.stack.length = depth; I.callDepth = cd; I.file = pf; I.line = pl; }
  }
  report(e, label) {
    if (e instanceof ThreadStop) { this.log('stop', e.message + ' [' + label + ']'); return; }
    if (e instanceof LuaError) { this.log('ERROR', this.I.tostring(e.value) + '\n' + (e.luaTrace || '') + '\n  (' + label + ')'); return; }
    this.log('JSERROR', String(e && e.stack).split('\n').slice(0, 6).join('\n') + ' (' + label + ')');
  }
  waited(I, what) {
    const t = this.thread;
    if (!t) return;
    t.waits++;
    if (t.waits > t.limit) throw new ThreadStop('thread kept waiting (' + what + ') at ' + I.file + ':' + I.line);
  }
  schedule(delay, f, args, label) { this.queue.push({ t: this.now + Math.max(0, delay || 0), f, args, label, ctx: this.I.ctx }); }
  runQueue() {
    for (let guard = 0; guard < 5000; guard++) {
      let best = -1;
      for (let i = 0; i < this.queue.length; i++) if (this.queue[i].t <= this.now && (best < 0 || this.queue[i].t < this.queue[best].t)) best = i;
      if (best < 0) return;
      const q = this.queue.splice(best, 1)[0];
      this.spawn(q.f, q.args, q.label, q.ctx);
    }
  }
  // ── tree ──
  onParent(o, old, p, I) {
    if (p && o.tags.size) for (const t of o.tags) this.tagFire(t, 'add', o);
  }
  afterWrite(o, k, v, I) {
    if (k === 'Health' && o.cls === 'Humanoid') {
      const mx = o.get('MaxHealth', I);
      if (v > mx) o.props.Health = mx;
      if (v <= 0 && !o.dead) { o.dead = true; o.sig('Died').fire([]); }
      o.sig('HealthChanged').fire([o.props.Health]);
    }
  }
  tagFire(tag, kind, o) { const s = this.tagSignals[kind + tag]; if (s) s.fire([o]); }
  clone(o, I) {
    if (o.props.Archivable === false) return undefined;
    const c = new Inst(this, o.cls, I);
    for (const k in o.props) { const v = o.props[k]; c.props[k] = v instanceof LuaTable ? v : v; }
    c.attrs = new Map(o.attrs); c.tags = new Set(o.tags);
    for (const t of c.tags) { const set = this.tagged.get(t); if (set) set.add(c); }
    for (const ch of o.children) { const cc = this.clone(ch, I); if (cc) { cc.parent = c; c.children.push(cc); } }
    if (o.source !== undefined) c.source = o.source;
    return c;
  }
  destroy(o, I) {
    for (const ch of o.children.slice()) this.destroy(ch, I);
    if (o.parent) o.setParent(null, I);
    o.destroyed = true;
    for (const k in o.signals) for (const c of o.signals[k].conns) c.connected = false;
    o.sig('Destroying');
  }
  // ── globals ──
  setupGlobals() {
    const I = this.I, G = I.G, sim = this;
    G.set('Enum', I.enums);
    G.set('Instance', tbl({
      new: fn((I, cls, parent) => {
        if (typeof cls !== 'string') throw I.err('invalid argument #1 to \'new\' (string expected, got ' + typeofR(cls) + ')');
        const o = sim.inst(cls, I, true);
        if (cls === 'Model') o.props.WorldPivot = new CF();
        if (parent !== undefined) { if (!(parent instanceof Inst)) throw I.err('invalid argument #2 to \'new\' (Instance expected, got ' + typeofR(parent) + ')'); o.setParent(parent, I); }
        return o;
      }),
      fromExisting: fn((I, o) => sim.clone(o, I)),
    }));
    G.set('wait', fn((I, t) => { sim.waited(I, 'wait'); sim.now += t || 0.03; return [t || 0.03, sim.now]; }));
    G.set('delay', fn((I, t, f) => sim.schedule(t, f, [], 'delay')));
    G.set('spawn', fn((I, f) => sim.schedule(0, f, [], 'spawn')));
    G.set('tick', fn(() => sim.now + 1.7e9));
    G.set('time', fn(() => sim.now));
    G.set('elapsedTime', fn(() => sim.now));
    G.set('task', tbl({
      wait: fn((I, t) => { sim.waited(I, 'task.wait'); const d = t || 1 / 60; sim.now += Math.min(d, 0.5); return d; }),
      spawn: fnA((I, a) => { const f = a[0]; if (typeof f !== 'function' && !(f && f.isThread)) throw I.err('invalid argument #1 to \'spawn\' (function or thread expected, got ' + typeofR(f) + ')'); sim.spawn(f.isThread ? f.f : f, a.slice(1), 'task.spawn ' + (f.luaName || '') + ' ' + (f.luaFile || '') + ':' + (f.luaLine || ''), I.ctx); return [{ isThread: true }]; }),
      defer: fnA((I, a) => { if (typeof a[0] !== 'function') throw I.err('invalid argument #1 to \'defer\' (function expected, got ' + typeofR(a[0]) + ')'); sim.schedule(0, a[0], a.slice(1), 'task.defer ' + (a[0].luaFile || '') + ':' + (a[0].luaLine || '')); return [{ isThread: true }]; }),
      delay: fnA((I, a) => { if (typeof a[0] !== 'number' && a[0] !== undefined) throw I.err('invalid argument #1 to \'delay\' (number expected, got ' + typeofR(a[0]) + ')'); if (typeof a[1] !== 'function') throw I.err('invalid argument #2 to \'delay\' (function expected, got ' + typeofR(a[1]) + ')'); sim.schedule(a[0] || 0, a[1], a.slice(2), 'task.delay ' + (a[1].luaFile || '') + ':' + (a[1].luaLine || '')); return [{ isThread: true }]; }),
      cancel: fn(() => { }), synchronize: fn(() => { }), desynchronize: fn(() => { }),
    }));
    G.set('settings', fn(() => tbl({})));
    G.set('UserSettings', fn(() => tbl({ GetService: fn(() => tbl({ SavedQualityLevel: 5 })) })));
    G.set('require', fn((I, m) => sim.require(m, I)));
    G.set('shared', new LuaTable());
  }
  require(m, I) {
    if (!(m instanceof Inst) || m.cls !== 'ModuleScript') throw I.err('Attempted to call require with invalid argument(s).');
    const cache = this.requireCache[I.ctx];
    if (cache.has(m)) { const c = cache.get(m); if (c.loading) throw I.err('Recursive requires detected: ' + m.fullName()); return c.value; }
    const entry = { loading: true }; cache.set(m, entry);
    const f = I.load(m.source, m.fullName(), { script: m });
    const prev = I.G.get('script');
    const env = this.scriptEnv(m);
    const r = this.withScript(m, () => I.call(f, []));
    entry.loading = false;
    if (r.length !== 1 || r[0] === undefined) throw I.err('Module code did not return exactly one value: ' + m.fullName());
    entry.value = r[0];
    return r[0];
  }
  scriptEnv() { }
  withScript(s, f) { const I = this.I, prev = I.G.get('script'); I.G.set('script', s); try { return f(); } finally { I.G.set('script', prev); } }
  runScript(s, ctx) {
    const I = this.I;
    I.ctx = ctx;
    let f;
    try { f = I.load(s.source, s.fullName(), { script: s }); } catch (e) { this.report(e, 'load ' + s.fullName()); return; }
    // each script keeps its own `script`
    const wrapped = (args) => this.withScript(s, () => I.call(f, args));
    this.spawn(wrapped, [], 'script ' + s.fullName(), ctx);
  }
  service(name) { return this.services[name]; }
  setupMembers() {
    const sim = this, I = this.I;
    const M = (names, f, only) => { for (const n of [].concat(names)) { if (sim.methods[n] && only) { const prev = sim.methods[n]; sim.methods[n] = { f: (args, I) => { const self = args[0]; if (only.some(c => isA(self.cls, c))) return f(args, I); return prev.f(args, I); }, only: null }; } else sim.methods[n] = { f, only: null }; } };
    const F = (f) => fnA(f);
    const self = (I, a, n) => { if (!(a[0] instanceof Inst)) throw I.err('Expected \':\' not \'.\' calling member function ' + n); return a[0]; };
    // Instance
    M('FindFirstChild', F((I, a) => { const o = self(I, a, 'FindFirstChild'); if (typeof a[1] !== 'string') throw I.err('Argument 1 missing or nil'); if (a[2]) return [o.descendants().find(c => c.props.Name === a[1])]; return [o.children.find(c => c.props.Name === a[1])]; }));
    M('FindFirstChildOfClass', F((I, a) => [self(I, a, 'FindFirstChildOfClass').children.find(c => c.cls === a[1])]));
    M('FindFirstChildWhichIsA', F((I, a) => { const o = self(I, a); const list = a[2] ? o.descendants() : o.children; return [list.find(c => isA(c.cls, a[1]))]; }));
    M('FindFirstDescendant', F((I, a) => [self(I, a).descendants().find(c => c.props.Name === a[1])]));
    M('FindFirstAncestor', F((I, a) => { for (let p = self(I, a).parent; p; p = p.parent) if (p.props.Name === a[1]) return [p]; return []; }));
    M('FindFirstAncestorOfClass', F((I, a) => { for (let p = self(I, a).parent; p; p = p.parent) if (p.cls === a[1]) return [p]; return []; }));
    M('FindFirstAncestorWhichIsA', F((I, a) => { for (let p = self(I, a).parent; p; p = p.parent) if (isA(p.cls, a[1])) return [p]; return []; }));
    M('WaitForChild', F((I, a) => {
      const o = self(I, a, 'WaitForChild'); if (typeof a[1] !== 'string') throw I.err('Argument 1 missing or nil');
      let c = o.children.find(x => x.props.Name === a[1]);
      if (!c) { sim.runQueue(); c = o.children.find(x => x.props.Name === a[1]); }
      if (c) return [c];
      if (a[2] !== undefined) { sim.log('note', 'WaitForChild timed out: ' + o.fullName() + '.' + a[1] + ' @ ' + I.file + ':' + I.line); return []; }
      throw new ThreadStop('Infinite yield possible on ' + o.fullName() + ':WaitForChild("' + a[1] + '") @ ' + I.file + ':' + I.line);
    }));
    M('GetChildren', F((I, a) => [arr(self(I, a, 'GetChildren').children.slice())]));
    M('GetDescendants', F((I, a) => [arr(self(I, a, 'GetDescendants').descendants())]));
    M('IsA', F((I, a) => { if (typeof a[1] !== 'string') throw I.err('Argument 1 missing or nil'); return [isA(self(I, a).cls, a[1])]; }));
    M('IsDescendantOf', F((I, a) => [!!a[1] && self(I, a).isDesc(a[1])]));
    M('IsAncestorOf', F((I, a) => [!!a[1] && a[1].isDesc(self(I, a))]));
    M('Clone', F((I, a) => [sim.clone(self(I, a, 'Clone'), I)]));
    M('Destroy', F((I, a) => { sim.destroy(self(I, a, 'Destroy'), I); return []; }));
    M('Remove', F((I, a) => { self(I, a).setParent(null, I); return []; }));
    M('ClearAllChildren', F((I, a) => { for (const c of self(I, a).children.slice()) sim.destroy(c, I); return []; }));
    M('GetFullName', F((I, a) => [self(I, a).fullName()]));
    M('GetDebugId', F((I, a) => [String(self(I, a).id)]));
    M('SetAttribute', F((I, a) => {
      const o = self(I, a, 'SetAttribute'); const v = a[2], t = typeofR(v);
      if (typeof a[1] !== 'string' || !/^[A-Za-z0-9_]{1,100}$/.test(a[1])) throw I.err('Attribute name "' + a[1] + '" contains invalid characters or is too long');
      if (v !== undefined && !['string', 'boolean', 'number', 'UDim', 'UDim2', 'BrickColor', 'Color3', 'Vector2', 'Vector3', 'CFrame', 'NumberSequence', 'ColorSequence', 'NumberRange', 'Rect', 'Font', 'EnumItem'].includes(t)) throw I.err(t + ' is not a supported attribute type');
      const old = o.attrs.get(a[1]); if (v === undefined) o.attrs.delete(a[1]); else o.attrs.set(a[1], v);
      if (old !== v) { const s = o.signals['Attr_' + a[1]]; if (s) s.fire([]); const ac = o.signals.AttributeChanged; if (ac) ac.fire([a[1]]); }
      return [];
    }));
    M('GetAttribute', F((I, a) => [self(I, a, 'GetAttribute').attrs.get(a[1])]));
    M('GetAttributes', F((I, a) => { const t = new LuaTable(); for (const [k, v] of self(I, a).attrs) t.set(k, v); return [t]; }));
    M('GetAttributeChangedSignal', F((I, a) => { const o = self(I, a); return [o.signals['Attr_' + a[1]] || (o.signals['Attr_' + a[1]] = new Signal(sim, 'Attr ' + a[1]))]; }));
    M('GetPropertyChangedSignal', F((I, a) => { const o = self(I, a); if (!o.m.props[a[1]]) throw I.err(a[1] + ' is not a valid property name.'); return [o.signals['Prop_' + a[1]] || (o.signals['Prop_' + a[1]] = new Signal(sim, 'Prop ' + a[1]))]; }));
    const addTag = (o, t) => { if (o.tags.has(t)) return; o.tags.add(t); if (!sim.tagged.has(t)) sim.tagged.set(t, new Set()); sim.tagged.get(t).add(o); sim.tagFire(t, 'add', o); };
    const rmTag = (o, t) => { if (!o.tags.delete(t)) return; sim.tagged.get(t).delete(o); sim.tagFire(t, 'rm', o); };
    M('AddTag', F((I, a) => { if (a[0].cls === 'CollectionService') addTag(a[1], a[2]); else addTag(a[0], a[1]); return []; }));
    M('RemoveTag', F((I, a) => { if (a[0].cls === 'CollectionService') rmTag(a[1], a[2]); else rmTag(a[0], a[1]); return []; }));
    M('HasTag', F((I, a) => [a[0].cls === 'CollectionService' ? a[1].tags.has(a[2]) : a[0].tags.has(a[1])]));
    M('GetTags', F((I, a) => [arr([...(a[0].cls === 'CollectionService' ? a[1] : a[0]).tags])]));
    M('GetTagged', F((I, a) => [arr([...(sim.tagged.get(a[1]) || [])].filter(o => !o.destroyed && sim.inWorld(o)))]));
    M('GetInstanceAddedSignal', F((I, a) => [sim.tagSignals['add' + a[1]] || (sim.tagSignals['add' + a[1]] = new Signal(sim, 'TagAdded ' + a[1]))]));
    M('GetInstanceRemovedSignal', F((I, a) => [sim.tagSignals['rm' + a[1]] || (sim.tagSignals['rm' + a[1]] = new Signal(sim, 'TagRemoved ' + a[1]))]));
    M('GetActor', F(() => []));
    M('GetService', F((I, a) => { const s = sim.services[a[1]]; if (!s) throw I.err("'" + a[1] + "' is not a valid Service name"); return [s]; }));
    M('FindService', F((I, a) => [sim.services[a[1]]]));
    // parts and models
    M('GetPivot', F((I, a) => { const o = a[0]; if (isA(o.cls, 'BasePart')) return [o.get('CFrame', I)]; const pp = o.get('PrimaryPart', I); if (pp) return [pp.get('CFrame', I)]; const p = o.descendants().find(d => isA(d.cls, 'BasePart')); return [p ? new CF(p.get('CFrame', I).p.slice()) : (o.props.WorldPivot || new CF())]; }));
    M('PivotTo', F((I, a) => {
      const o = a[0], cf = a[1]; if (!(cf instanceof CF)) throw I.err('Unable to cast value to CoordinateFrame');
      if (isA(o.cls, 'BasePart')) { o.props.CFrame = cf; return []; }
      const cur = sim.methods.GetPivot.f([o], I)[0]; const d = cf.mul(cur.inv());
      for (const p of o.descendants()) if (isA(p.cls, 'BasePart')) p.props.CFrame = d.mul(p.get('CFrame', I));
      o.props.WorldPivot = cf; return [];
    }));
    M('SetPrimaryPartCFrame', F((I, a) => { const o = a[0]; if (!o.get('PrimaryPart', I)) throw I.err('Model:SetPrimaryPartCFrame() failed because no PrimaryPart has been set'); return sim.methods.PivotTo.f(a, I); }));
    M('GetPrimaryPartCFrame', F((I, a) => { const pp = a[0].get('PrimaryPart', I); return [pp ? pp.get('CFrame', I) : new CF()]; }));
    M('GetBoundingBox', F((I, a) => [sim.methods.GetPivot.f([a[0]], I)[0], v3(4, 4, 4)]));
    M('GetExtentsSize', F(() => [v3(4, 4, 4)]));
    M('MoveTo', F((I, a) => {
      const o = a[0];
      if (o.cls === 'Humanoid') { if (!(a[1] instanceof V3)) throw I.err('Unable to cast to Vector3'); o.moveTarget = a[1]; sim.schedule(0.5, fn(() => o.sig('MoveToFinished').fire([true])), [], 'MoveToFinished'); return []; }
      if (!(a[1] instanceof V3)) throw I.err('Unable to cast to Vector3');
      const cur = sim.methods.GetPivot.f([o], I)[0]; return sim.methods.PivotTo.f([o, new CF([a[1].x, a[1].y, a[1].z], cur.m.slice())], I);
    }));
    M('ScaleTo', F(() => [])); M('GetScale', F(() => [1])); M('TranslateBy', F(() => []));
    M('GetMass', F((I, a) => { const s = a[0].get('Size', I); return [s.x * s.y * s.z * 0.7]; }));
    M('GetConnectedParts', F(() => [new LuaTable()])); M('GetTouchingParts', F(() => [new LuaTable()]));
    M(['ApplyImpulse', 'ApplyAngularImpulse', 'ApplyImpulseAtPosition', 'BreakJoints', 'MakeJoints', 'SetNetworkOwnershipAuto'], F((I, a) => { if (a[0].get('Anchored', I) === false || true) return []; }));
    M('SetNetworkOwner', F((I, a) => { const o = a[0]; if (I.ctx !== 'server') throw I.err('Network Ownership API can only be called from the server'); if (o.get('Anchored', I)) throw I.err('Network Ownership API cannot be called on Anchored parts or parts welded to Anchored parts.'); if (!sim.inWorld(o)) throw I.err('Can only call Network Ownership API on a part that is descendent of Workspace'); return []; }));
    M('GetNetworkOwner', F(() => [])); M('CanSetNetworkOwnership', F(() => [true]));
    M('GetVelocityAtPosition', F(() => [v3(0, 0, 0)]));
    M('Resize', F(() => [true]));
    // Humanoid
    M('TakeDamage', F((I, a) => { const h = a[0]; if (typeof a[1] !== 'number') throw I.err('invalid argument to TakeDamage'); h.newindex('Health', Math.max(0, h.get('Health', I) - a[1]), I); return []; }));
    M('ChangeState', F(() => [])); M('SetStateEnabled', F((I, a) => { if (!(a[1] instanceof EnumItem) || a[1].en !== 'HumanoidStateType') throw I.err('Unable to cast to HumanoidStateType'); return []; }));
    M('GetState', F((I, a) => [I.enumItem('HumanoidStateType', 'Running')]));
    M('GetStateEnabled', F(() => [true]));
    M('LoadAnimation', F((I, a) => [sim.track(I)]));
    M(['EquipTool', 'UnequipTools', 'ApplyDescription', 'BuildRigFromAttachments', 'Move', 'AddAccessory', 'RemoveAccessories'], F(() => []));
    M('GetAppliedDescription', F((I) => [sim.inst('HumanoidDescription', I)]));
    M('GetPlayingAnimationTracks', F(() => [new LuaTable()]));
    M('GetLimb', F(() => [I.enumItem('Limb', 'Unknown')]));
    // players
    M('GetPlayers', F(() => [arr(sim.players.slice())]));
    M('GetPlayerFromCharacter', F((I, a) => [sim.players.find(p => p.props.Character === a[1])]));
    M('GetPlayerByUserId', F((I, a) => [sim.players.find(p => p.props.UserId === a[1])]));
    M('GetUserThumbnailAsync', F(() => ['rbxasset://x', true]));
    M('GetNameFromUserIdAsync', F(() => ['Player']));
    M('Kick', F((I, a) => { sim.log('warn', 'Player kicked: ' + I.tostring(a[1])); return []; }));
    M('LoadCharacter', F((I, a) => { if (I.ctx !== 'server') throw I.err('LoadCharacter can only be called by the backend server'); sim.spawnCharacter(a[0]); return []; }));
    M('GetMouse', F((I, a) => [sim.mouse()]));
    M(['IsInGroup'], F(() => [false])); M('GetRankInGroup', F(() => [0])); M('HasAppearanceLoaded', F(() => [true])); M('GetFriendsOnline', F(() => [new LuaTable()]));
    M('GetNetworkPing', F(() => [0.05]));
    M('RequestStreamAroundAsync', F(() => []));
    // remotes
    M('FireServer', F((I, a) => { if (I.ctx !== 'client') throw I.err('FireServer can only be called from the client'); sim.checkRemoteArgs(I, a.slice(1)); a[0].sig('OnServerEvent').fire([sim.player, ...a.slice(1)], 'server'); return []; }));
    M('FireClient', F((I, a) => { if (I.ctx !== 'server') throw I.err('FireClient can only be called from the server'); if (!(a[1] instanceof Inst) || a[1].cls !== 'Player') throw I.err('FireClient: player argument must be a Player object'); sim.checkRemoteArgs(I, a.slice(2)); a[0].sig('OnClientEvent').fire(a.slice(2), 'client'); return []; }));
    M('FireAllClients', F((I, a) => { if (I.ctx !== 'server') throw I.err('FireAllClients can only be called from the server'); a[0].sig('OnClientEvent').fire(a.slice(1), 'client'); return []; }));
    M('InvokeServer', F((I, a) => {
      if (I.ctx !== 'client') throw I.err('InvokeServer can only be called from the client');
      const cb = a[0].props.OnServerInvoke; if (!cb) throw new ThreadStop('InvokeServer on ' + a[0].fullName() + ' with no OnServerInvoke (would yield forever) @ ' + I.file + ':' + I.line);
      const prev = I.ctx; I.ctx = 'server';
      try { return I.call(cb, [sim.player, ...a.slice(1)]); } finally { I.ctx = prev; }
    }));
    M('InvokeClient', F((I, a) => { const cb = a[0].props.OnClientInvoke; if (!cb) return []; const prev = I.ctx; I.ctx = 'client'; try { return I.call(cb, a.slice(2)); } finally { I.ctx = prev; } }));
    M('Fire', F((I, a) => { a[0].sig('Event').fire(a.slice(1)); return []; }));
    M('Invoke', F((I, a) => { const cb = a[0].props.OnInvoke; return cb ? I.call(cb, a.slice(1)) : []; }));
    // workspace
    M('Raycast', F((I, a) => {
      if (!(a[1] instanceof V3) || !(a[2] instanceof V3)) throw I.err('Unable to cast to Vector3');
      if (a[3] !== undefined && !(a[3] instanceof Struct && a[3].typeName === 'RaycastParams')) throw I.err('Unable to cast to RaycastParams');
      return [sim.raycast(a[1], a[2], a[3], I)];
    }));
    M(['Spherecast', 'Blockcast', 'Shapecast'], F(() => []));
    M('BulkMoveTo', F((I, a) => { const ps = a[1], cs = a[2]; if (!(ps instanceof LuaTable) || !(cs instanceof LuaTable)) throw I.err('BulkMoveTo: tables of parts and CFrames expected'); const n = ps.length(); if (cs.length() !== n) throw I.err('BulkMoveTo: the two tables must be the same length'); for (let i = 1; i <= n; i++) { const p = ps.get(i), c = cs.get(i); if (!p || !p.cls || !isA(p.cls, 'BasePart')) throw I.err('BulkMoveTo: entry ' + i + ' is not a BasePart'); if (!(c instanceof T.CF)) throw I.err('BulkMoveTo: entry ' + i + ' is not a CFrame'); p.newindex('CFrame', c, I); } return []; }));
    M(['GetPartBoundsInRadius', 'GetPartBoundsInBox', 'GetPartsInPart'], F((I, a) => {
      if (a[0].cls !== 'Workspace') throw I.err('wrong self');
      if (a[3] !== undefined && !(a[3] instanceof Struct && a[3].typeName === 'OverlapParams')) throw I.err('Unable to cast to OverlapParams');
      return [new LuaTable()];
    }));
    M('GetServerTimeNow', F(() => [sim.now + 1.7e9]));
    M('FindPartOnRay', F(() => [undefined, v3(0, 0, 0)]));
    M('ArePartsTouchingOthers', F(() => [false]));
    M('GetRealPhysicsFPS', F(() => [60]));
    // terrain
    const terrain = (n) => M(n, F((I, a) => { sim.terrainOps++; sim.checkTerrain(n, a, I); return []; }));
    ['FillBlock', 'FillBall', 'FillCylinder', 'FillWedge', 'FillRegion', 'Clear', 'ReplaceMaterial', 'SetMaterialColor', 'WriteVoxels', 'WriteVoxelChannels', 'PasteRegion', 'FillRegion'].forEach(terrain);
    M('GetMaterialColor', F(() => [new Color3(0.5, 0.5, 0.5)]));
    M('ReadVoxels', F((I, a) => [new LuaTable(), new LuaTable()]));
    M('CellCenterToWorld', F((I, a) => [v3(a[1] * 4 + 2, a[2] * 4 + 2, a[3] * 4 + 2)]));
    M(['WorldToCell', 'WorldToCellPreferSolid', 'WorldToCellPreferEmpty'], F((I, a) => [v3(Math.floor(a[1].x / 4), Math.floor(a[1].y / 4), Math.floor(a[1].z / 4))]));
    // camera
    const rayFrom = (I, cam, x, y) => { const cf = cam.get('CFrame', I); const fov = cam.get('FieldOfView', I) * Math.PI / 180; const vs = cam.get('ViewportSize', I); const t = Math.tan(fov / 2); const nx = (x / vs.x * 2 - 1) * t * vs.x / vs.y, ny = -(y / vs.y * 2 - 1) * t; const d = cf.rotV([nx, ny, -1]); const l = Math.hypot(...d); return new Struct('Ray', { Origin: v3(...cf.p), Direction: v3(d[0] / l, d[1] / l, d[2] / l) }); };
    M(['ScreenPointToRay', 'ViewportPointToRay'], F((I, a) => { if (typeof a[1] !== 'number' || typeof a[2] !== 'number') throw I.err('invalid argument to ScreenPointToRay (number expected)'); return [rayFrom(I, a[0], a[1], a[2])]; }));
    M(['WorldToViewportPoint', 'WorldToScreenPoint'], F((I, a) => {
      if (!(a[1] instanceof V3)) throw I.err('Unable to cast to Vector3');
      const cam = a[0], cf = cam.get('CFrame', I), l = cf.inv().mulV([a[1].x, a[1].y, a[1].z]); const vs = cam.get('ViewportSize', I); const t = Math.tan(cam.get('FieldOfView', I) * Math.PI / 360);
      const z = -l[2]; const x = (l[0] / (z * t * vs.x / vs.y) + 1) / 2 * vs.x, y = (1 - l[1] / (z * t)) / 2 * vs.y; return [v3(x, y, z), z > 0];
    }));
    M('GetPartsObscuringTarget', F(() => [new LuaTable()]));
    M('ZoomToExtents', F(() => []));
    // run service
    M('IsServer', F((I) => [I.ctx === 'server'])); M('IsClient', F((I) => [I.ctx === 'client'])); M('IsStudio', F(() => [true])); M('IsRunning', F(() => [true])); M('IsRunMode', F(() => [false])); M('IsEdit', F(() => [false]));
    M('BindToRenderStep', F((I, a) => { if (I.ctx !== 'client') throw I.err('BindToRenderStep can only be called from local scripts'); if (typeof a[1] !== 'string' || typeof a[2] !== 'number' || typeof a[3] !== 'function') throw I.err('BindToRenderStep: bad arguments (' + typeofR(a[1]) + ', ' + typeofR(a[2]) + ', ' + typeofR(a[3]) + ')'); sim.renderSteps = sim.renderSteps.filter(r => r.name !== a[1]); sim.renderSteps.push({ name: a[1], prio: a[2], f: a[3] }); sim.renderSteps.sort((x, y) => x.prio - y.prio); return []; }));
    M('UnbindFromRenderStep', F((I, a) => { sim.renderSteps = sim.renderSteps.filter(r => r.name !== a[1]); return []; }));
    // tweens
    M('Create', F((I, a) => {
      if (a[0].cls === 'TweenService') {
        const o = a[1], info = a[2], goal = a[3];
        if (!(o instanceof Inst)) throw I.err('TweenService:Create: argument #1 must be an Instance, got ' + typeofR(o));
        if (!(info instanceof Struct) || info.typeName !== 'TweenInfo') throw I.err('Unable to cast to TweenInfo');
        if (!(goal instanceof LuaTable)) throw I.err('Unable to cast to Dictionary');
        for (const [k, v] of goal.hash) { const p = o.m.props[k]; if (!p) throw I.err('TweenService:Create property named \'' + k + '\' cannot be tweened due to type mismatch (property is a \'nil\', but given type is \'' + typeofR(v) + '\')'); const tn = { float: 'number', double: 'number', int: 'number' }[p.ValueType.Name] || p.ValueType.Name; if (!['Vector3', 'CFrame', 'Color3', 'UDim2', 'UDim', 'Vector2', 'number', 'Rect', 'NumberRange', 'CoordinateFrame', 'bool'].includes(tn)) throw I.err('TweenService:Create no tweenable property ' + k); if (tn !== 'bool' && typeofR(v) !== (tn === 'CoordinateFrame' ? 'CFrame' : tn)) throw I.err('TweenService:Create property named \'' + k + '\' cannot be tweened due to type mismatch (property is a \'' + tn + '\', but given type is \'' + typeofR(v) + '\')'); }
        const tw = sim.inst('Tween', I); tw.target = o; tw.goal = goal; tw.time = info.f.Time;
        return [tw];
      }
      if (a[0].cls === 'Players') return [];
      sim.unimpl(a[0].cls + ':Create'); return [];
    }));
    M('Play', F((I, a) => {
      const o = a[0];
      if (o.cls === 'Tween') { for (const [k, v] of o.goal.hash) o.target.newindex(k, v, I); sim.schedule(o.time, fn(() => o.sig('Completed').fire([I.enumItem('PlaybackState', 'Completed')])), [], 'tween done'); return []; }
      return [];
    }));
    M(['Cancel', 'Pause', 'Stop', 'Resume', 'Emit', 'Clear', 'AdjustSpeed', 'AdjustWeight'], F(() => []));
    M('GetValue', F((I, a) => [a[1]]));
    // input
    M('IsKeyDown', F((I, a) => [sim.keysDown.has(a[1] && a[1].name)]));
    M('IsMouseButtonPressed', F((I, a) => [sim.mouseDown.has(a[1] && a[1].name)]));
    M('GetMouseLocation', F(() => [new V2(640, 360)])); M('GetMouseDelta', F(() => [new V2(0, 0)]));
    M('IsGamepadButtonDown', F((I, a) => { if (!(a[1] instanceof EnumItem) || a[1].en !== 'UserInputType') throw I.err('IsGamepadButtonDown: argument #1 must be a UserInputType (Gamepad1...), got ' + I.tostring(a[1])); if (!(a[2] instanceof EnumItem) || a[2].en !== 'KeyCode') throw I.err('IsGamepadButtonDown: argument #2 must be a KeyCode'); return [false]; }));
    M(['GetConnectedGamepads', 'GetNavigationGamepads', 'GetKeysPressed', 'GetMouseButtonsPressed', 'GetSupportedGamepadKeyCodes'], F(() => [new LuaTable()]));
    M('GetLastInputType', F((I) => [I.enumItem('UserInputType', 'MouseMovement')]));
    M('GetGamepadConnected', F(() => [false])); M('GetFocusedTextBox', F(() => []));
    M(['BindAction', 'BindActionAtPriority', 'UnbindAction', 'SetTitle', 'SetImage', 'SetPosition', 'SetDescription'], F(() => [])); M('GetButton', F(() => []));
    M('SetCoreGuiEnabled', F((I, a) => { if (!(a[1] instanceof EnumItem)) throw I.err('SetCoreGuiEnabled: argument #1 must be CoreGuiType'); return []; }));
    M('SetCore', F((I, a) => { throw I.err('SetCore: ' + a[1] + ' has not been registered by the CoreScripts'); }));
    M('GetCore', F(() => [])); M('GetCoreGuiEnabled', F(() => [true]));
    // data
    M(['GetDataStore', 'GetOrderedDataStore', 'GetGlobalDataStore'], F((I, a) => { const store = new Map(); return [tbl({
      GetAsync: fn((I, s, k) => store.get(k)), SetAsync: fn((I, s, k, v) => { sim.checkSavable(I, v, k); store.set(k, v); }), RemoveAsync: fn((I, s, k) => { store.delete(k); }),
      UpdateAsync: fn((I, s, k, f) => { const v = I.call(f, [store.get(k)])[0]; if (v !== undefined) { sim.checkSavable(I, v, k); store.set(k, v); } return v; }), IncrementAsync: fn((I, s, k, n) => { store.set(k, (store.get(k) || 0) + (n || 1)); return store.get(k); }),
    })]; }));
    M('JSONEncode', F((I, a) => [JSON.stringify(sim.toJS(a[1], I))]));
    M('JSONDecode', F((I, a) => [sim.fromJS(JSON.parse(a[1]))]));
    M('GenerateGUID', F(() => ['{' + Math.random().toString(16).slice(2, 10) + '}'])); M('UrlEncode', F((I, a) => [encodeURIComponent(a[1])]));
    M('AddItem', F((I, a) => { if (!(a[1] instanceof Inst)) throw I.err('Debris:AddItem expects an Instance'); sim.schedule(a[2] || 10, fn((I) => { if (!a[1].destroyed) sim.destroy(a[1], I); }), [], 'Debris'); return []; }));
    M('CreatePath', F((I) => { const p = sim.inst('Path', I); return [p]; }));
    M('ComputeAsync', F((I, a) => { if (!(a[1] instanceof V3) || !(a[2] instanceof V3)) throw I.err('ComputeAsync: Vector3 expected'); return []; }));
    M('GetWaypoints', F(() => [new LuaTable()]));
    M('FindPathAsync', F((I) => [sim.inst('Path', I)]));
    M(['RegisterCollisionGroup', 'CollisionGroupSetCollidable', 'CreateCollisionGroup', 'SetPartCollisionGroup', 'UnregisterCollisionGroup'], F(() => []));
    M('IsCollisionGroupRegistered', F(() => [false])); M('CollisionGroupsAreCollidable', F(() => [true]));
    // assets
    M('CreateEditableMesh', F((I) => [sim.editable('EditableMesh', I)]));
    M('CreateEditableImage', F((I, a) => [sim.editable('EditableImage', I, a[1])]));
    M('CreateMeshPartAsync', F((I, a) => {
      if (!(a[1] instanceof Struct) || a[1].typeName !== 'Content') throw I.err('CreateMeshPartAsync: Content expected, got ' + typeofR(a[1]));
      const em = a[1].f.Object; if (!em || em.kind !== 'EditableMesh') throw I.err('CreateMeshPartAsync: bad content');
      if (em.tris === 0) throw I.err('CreateMeshPartAsync: mesh has no triangles');
      if (em.tris > 20000 && !sim.opts.bigMeshOk) sim.log('note', 'EditableMesh with ' + em.tris + ' triangles');
      sim.meshParts = (sim.meshParts || 0) + 1; sim.meshTris = (sim.meshTris || 0) + em.tris;
      const p = sim.inst('MeshPart', I); p.props.Size = v3(em.size || 1, em.size || 1, em.size || 1); return [p];
    }));
    M('RemoveDefaultLoadingScreen', F(() => []));
    M('GetGuiInset', F(() => [new V2(0, 58), new V2(0, 0)]));
    M(['GetSunDirection', 'GetMoonDirection'], F(() => [v3(0.3, 0.8, 0.3)]));
    M('GetMinutesAfterMidnight', F((I, a) => [a[0].get('ClockTime', I) * 60])); M('SetMinutesAfterMidnight', F((I, a) => { a[0].props.ClockTime = a[1] / 60; return []; }));
    M('PlayLocalSound', F(() => []));
    M('GetTextSize', F((I, a) => [new V2(String(a[1]).length * a[2] * 0.5, a[2])]));
    M(['TweenPosition', 'TweenSize', 'TweenSizeAndPosition'], F(() => [true]));
    M('GetGuiObjectsAtPosition', F(() => [new LuaTable()]));
    M('DisplayBubble', F(() => [])); M('Chat', F(() => []));
    M(['PromptProductPurchase', 'PromptGamePassPurchase'], F(() => [])); M('UserOwnsGamePassAsync', F(() => [false]));
    M('GetProductInfo', F(() => [new LuaTable()]));
    M('Teleport', F(() => []));
    M('SetPartCollisionGroup', F(() => []));
    M('GetPlayingSounds', F(() => [new LuaTable()]));
    M('GetChildrenWithTag', F(() => [new LuaTable()]));
    M('GetGuiObjectsAtPosition', F(() => [new LuaTable()]));
    M('GetEnumItems', F(() => [new LuaTable()]));
    M('IsLoaded', F(() => [true]));
    M('InputHoldBegin', F((I, a) => { const pr = a[0]; if (I.ctx !== 'client') throw I.err('InputHoldBegin can only be called from the client'); if (pr.get('HoldDuration', I) <= 0 || true) { pr.sig('Triggered').fire([sim.player], 'server'); sim.services.ProximityPromptService.sig('PromptTriggered').fire([pr, sim.player], 'client'); } return []; }));
    M('InputHoldEnd', F(() => []));
    M('BindToClose', F(() => []));
    M('CreateHumanoidModelFromDescription', F((I, a) => { if (!a[1] || a[1].cls !== 'HumanoidDescription') throw I.err('CreateHumanoidModelFromDescription: HumanoidDescription expected'); if (!(a[2] instanceof EnumItem) || a[2].en !== 'HumanoidRigType') throw I.err('CreateHumanoidModelFromDescription: rig type expected'); return [sim.rig(I)]; }));
    M('CreateHumanoidModelFromDescriptionAsync', F((I, a) => { if (!a[1] || a[1].cls !== 'HumanoidDescription') throw I.err('CreateHumanoidModelFromDescriptionAsync: HumanoidDescription expected'); return [sim.rig(I)]; }));
    M('Connect', F(() => []));
    // readers
    const rd = sim.readers, wr = sim.writers;
    rd.Position = (o, I) => { if (isA(o.cls, 'BasePart')) return v3(...o.get('CFrame', I).p); if (o.cls === 'Attachment') return o.props.Position || v3(0, 0, 0); return PASS; };
    wr.Position = (o, v, I) => { if (isA(o.cls, 'BasePart')) { if (!(v instanceof V3)) throw I.err('Unable to assign property Position. Vector3 expected, got ' + typeofR(v)); const cf = o.get('CFrame', I); o.props.CFrame = new CF([v.x, v.y, v.z], cf.m.slice()); return; } return PASS; };
    wr.CFrame = (o, v, I) => { if (isA(o.cls, 'BasePart') || o.cls === 'Camera' || o.cls === 'Attachment') { if (!(v instanceof CF)) throw I.err('Unable to assign property CFrame. CFrame expected, got ' + typeofR(v)); if (v.p.some(isNaN) || v.m.some(isNaN)) sim.note('NaN CFrame on ' + o.fullName(), I); o.props.CFrame = v; if (o.cls === 'Camera') { const s = o.signals.Prop_CFrame; if (s) s.fire([]); } return; } return PASS; };
    rd.Orientation = (o, I) => { if (!isA(o.cls, 'BasePart')) return PASS; return v3(0, 0, 0); };
    wr.Orientation = (o, v, I) => { if (!isA(o.cls, 'BasePart')) return PASS; if (!(v instanceof V3)) throw I.err('Orientation expects Vector3'); const cf = o.get('CFrame', I); const r = T.rotY(v.y * Math.PI / 180); o.props.CFrame = new CF(cf.p.slice(), r); return; };
    wr.Size = (o, v, I) => { if (isA(o.cls, 'BasePart')) { if (!(v instanceof V3)) throw I.err('Unable to assign property Size. Vector3 expected, got ' + typeofR(v)); if ([v.x, v.y, v.z].some(n => isNaN(n))) sim.note('NaN Size on ' + o.fullName(), I); o.props.Size = v3(Math.max(0.001, v.x), Math.max(0.001, v.y), Math.max(0.001, v.z)); return; } return PASS; };
    rd.CurrentCamera = (o, I) => o.cls === 'Workspace' ? sim.camera : PASS;
    rd.Terrain = (o, I) => o.cls === 'Workspace' ? sim.terrain : PASS;
    rd.LocalPlayer = (o, I) => o.cls === 'Players' ? (I.ctx === 'client' ? sim.player : undefined) : PASS;
    rd.ViewportSize = (o, I) => o.cls === 'Camera' ? new V2(1280, 720) : PASS;
    rd.RootPart = (o, I) => o.cls === 'Humanoid' ? (o.parent && o.parent.children.find(c => c.props.Name === 'HumanoidRootPart')) : PASS;
    rd.AbsoluteSize = (o, I) => { if (!isA(o.cls, 'GuiBase2d')) return PASS; return sim.absSize(o, I); };
    rd.AbsolutePosition = (o, I) => isA(o.cls, 'GuiBase2d') ? new V2(0, 0) : PASS;
    rd.TextBounds = (o, I) => isA(o.cls, 'GuiObject') ? new V2(String(o.get('Text', I)).length * 7, o.get('TextSize', I)) : PASS;
    rd.AbsoluteContentSize = (o, I) => new V2(100, 100);
    rd.PlayerGui = (o, I) => o.cls === 'Player' ? o.children.find(c => c.cls === 'PlayerGui') : PASS;
    rd.Backpack = (o, I) => o.cls === 'Player' ? o.children.find(c => c.cls === 'Backpack') : PASS;
    rd.PlayerScripts = (o, I) => o.cls === 'Player' ? o.children.find(c => c.cls === 'PlayerScripts') : PASS;
    rd.MoveDirection = (o, I) => o.cls === 'Humanoid' ? v3(0, 0, -1) : PASS;
    rd.FloorMaterial = (o, I) => o.cls === 'Humanoid' ? I.enumItem('Material', 'Grass') : PASS;
    rd.Mass = (o, I) => isA(o.cls, 'BasePart') ? 1 : PASS;
    rd.AssemblyMass = (o, I) => isA(o.cls, 'BasePart') ? 10 : PASS;
    rd.Source = (o, I) => { throw I.err('The current thread cannot read \'Source\' (lacking capability PluginSecurity)'); };
  }
  absSize(o, I) {
    if (o.cls === 'ScreenGui' || o.cls === 'PlayerGui' || o.cls === 'BillboardGui' || o.cls === 'SurfaceGui') return new V2(1280, 720);
    const ps = o.parent && isA(o.parent.cls, 'GuiBase2d') ? this.absSize(o.parent, I) : new V2(1280, 720);
    const s = o.get('Size', I); if (!s || !s.f) return new V2(100, 100);
    return new V2(ps.x * s.f.X.f.Scale + s.f.X.f.Offset, ps.y * s.f.Y.f.Scale + s.f.Y.f.Offset);
  }
  track(I) {
    const t = new Struct('AnimationTrack', { IsPlaying: false, Length: 1, Speed: 1, TimePosition: 0, Looped: false, Priority: I.enumItem('AnimationPriority', 'Core') }, { Play: fn(() => { }), Stop: fn(() => { }), AdjustSpeed: fn(() => { }), AdjustWeight: fn(() => { }), GetMarkerReachedSignal: fn(() => new Signal(this, 'marker')) });
    t.extra.Stopped = new Signal(this, 'Stopped'); t.extra.Ended = new Signal(this, 'Ended');
    t.typeName = 'Instance';
    return t;
  }
  editable(kind, I, size) {
    const sim = this;
    const ed = new Struct(kind, {}, {}); ed.isEditable = true; ed.kind = kind; ed.typeName = 'Object'; ed.tris = 0; ed.verts = 0; ed.vertSet = new Set(); ed.normals = 0; ed.colors = 0; ed.faces = new Set();
    const vid = () => 'v' + (++ed.verts);
    const e = ed.extra;
    if (kind === 'EditableMesh') {
      e.AddVertex = fn((I, s, p) => { if (!(p instanceof V3)) throw I.err('AddVertex expects Vector3'); if (ed.verts >= 60000) throw I.err('EditableMesh: too many vertices (limit 60000)'); const id = vid(); ed.vertSet.add(id); return id; });
      e.AddTriangle = fn((I, s, a, b, c) => { for (const v of [a, b, c]) if (!ed.vertSet.has(v)) throw I.err('AddTriangle: invalid vertex id ' + I.tostring(v)); if (a === b || b === c || a === c) throw I.err('AddTriangle: degenerate triangle'); ed.tris++; if (ed.tris > 20000) throw I.err('EditableMesh: too many triangles (limit 20000)'); const id = 'f' + ed.tris; ed.faces.add(id); return id; });
      e.AddNormal = fn((I, s, n) => { if (n !== undefined && !(n instanceof V3)) throw I.err('AddNormal expects Vector3'); return 'n' + (++ed.normals); });
      e.AddColor = fn((I, s, c, a) => { if (!(c instanceof Color3)) throw I.err('AddColor expects Color3, got ' + typeofR(c)); if (typeof a !== 'number') throw I.err('AddColor: argument #2 (alpha) number expected'); return 'c' + (++ed.colors); });
      e.AddUV = fn(() => 'u1');
      const setF = (what, pre) => fn((I, s, f, ids) => { if (!ed.faces.has(f)) throw I.err(what + ': invalid face id'); if (!(ids instanceof LuaTable) || ids.length() !== 3) throw I.err(what + ': expects 3 ids'); for (let i = 1; i <= 3; i++) if (typeof ids.get(i) !== 'string' || ids.get(i)[0] !== pre) throw I.err(what + ': bad id ' + I.tostring(ids.get(i))); });
      e.SetFaceNormals = setF('SetFaceNormals', 'n'); e.SetFaceColors = setF('SetFaceColors', 'c'); e.SetFaceUVs = setF('SetFaceUVs', 'u');
      e.Destroy = fn(() => { }); e.GetVertices = fn(() => new LuaTable());
      e.SetPosition = fn(() => { }); e.GetPosition = fn(() => v3(0, 0, 0));
    } else {
      ed.size = size || new V2(512, 512);
      if (size && (size.x > 1024 || size.y > 1024)) throw I.err('CreateEditableImage: size must be at most 1024x1024');
      e.WritePixelsBuffer = fn((I, s, pos, sz, buf) => { if (!(pos instanceof V2) || !(sz instanceof V2)) throw I.err('WritePixelsBuffer expects Vector2'); if (!buf || buf.typeName !== 'buffer') throw I.err('WritePixelsBuffer expects buffer'); if (buf.b.length !== sz.x * sz.y * 4) throw I.err('WritePixelsBuffer: buffer size ' + buf.b.length + ' does not match ' + sz.x + 'x' + sz.y + 'x4'); });
      e.DrawRectangle = fn(() => { }); e.DrawCircle = fn(() => { }); e.DrawLine = fn(() => { }); e.Destroy = fn(() => { });
      e.ReadPixelsBuffer = fn((I, s, p, sz) => { const b = new (require('./lua').UserData)(); return b; });
      ed.f.Size = ed.size;
    }
    return ed;
  }
  checkTerrain(n, a, I) {
    if (n === 'WriteVoxels') {
      const [, region, res, mats, occ] = a;
      if (!region || !region.min) throw I.err('WriteVoxels: Region3 expected');
      if (res !== 4) throw I.err('WriteVoxels: resolution must be 4');
      const sx = (region.max.x - region.min.x) / 4, sy = (region.max.y - region.min.y) / 4, sz = (region.max.z - region.min.z) / 4;
      const chk = (t, name) => {
        if (!(t instanceof LuaTable)) throw I.err('WriteVoxels: ' + name + ' must be a table');
        if (t.length() !== sx) throw I.err('WriteVoxels: ' + name + ' size X ' + t.length() + ' does not match region ' + sx);
        const y = t.get(1); if (!(y instanceof LuaTable) || y.length() !== sy) throw I.err('WriteVoxels: ' + name + ' size Y ' + (y && y.length && y.length()) + ' does not match region ' + sy);
        const z = y.get(1); if (!(z instanceof LuaTable) || z.length() !== sz) throw I.err('WriteVoxels: ' + name + ' size Z ' + (z && z.length && z.length()) + ' does not match region ' + sz);
        const v = z.get(1); if (name === 'materials' && !(v instanceof EnumItem && v.en === 'Material')) throw I.err('WriteVoxels: materials must be Enum.Material, got ' + I.tostring(v));
        if (name === 'occupancy' && typeof v !== 'number') throw I.err('WriteVoxels: occupancy must be numbers');
      };
      chk(mats, 'materials'); chk(occ, 'occupancy');
      if (sx * sy * sz > 4194304) throw I.err('WriteVoxels: region too large');
      if (region.min.x % 4 || region.min.y % 4 || region.min.z % 4) throw I.err('WriteVoxels: region not aligned to the voxel grid');
      this.voxels = (this.voxels || 0) + sx * sy * sz;
    }
    if (['FillBlock', 'FillBall', 'FillCylinder', 'FillWedge'].includes(n)) {
      const mat = a[n === 'FillBall' ? 3 : n === 'FillCylinder' ? 4 : 3];
      if (!(mat instanceof EnumItem) || mat.en !== 'Material') throw I.err(n + ': material must be Enum.Material, got ' + I.tostring(mat));
      if (n === 'FillBlock' && (!(a[1] instanceof CF) || !(a[2] instanceof V3))) throw I.err('FillBlock(CFrame, Vector3, Material) expected');
      if (n === 'FillBall' && (!(a[1] instanceof V3) || typeof a[2] !== 'number')) throw I.err('FillBall(Vector3, number, Material) expected');
      if (n === 'FillCylinder' && (!(a[1] instanceof CF) || typeof a[2] !== 'number' || typeof a[3] !== 'number')) throw I.err('FillCylinder(CFrame, height, radius, Material) expected');
    }
    if (n === 'SetMaterialColor') { if (!(a[1] instanceof EnumItem) || !(a[2] instanceof Color3)) throw I.err('SetMaterialColor(Material, Color3) expected'); }
  }
  checkRemoteArgs(I, args) {
    const walk = (v, d) => { if (d > 30) return; if (typeof v === 'function') throw I.err('Remote: functions cannot be sent'); if (v instanceof LuaTable) { let num = false, str = false; for (const [k, x] of v.hash) { if (typeof k === 'number') num = true; else str = true; walk(x, d + 1); } if (num && str) this.note('Remote: table with mixed keys loses data', I); } };
    args.forEach(a => walk(a, 0));
  }
  checkSavable(I, v, k) {
    const walk = (v, d) => { if (v instanceof LuaTable) { for (const [kk, x] of v.hash) { if (typeof kk !== 'string' && typeof kk !== 'number') throw I.err('DataStore: invalid key type'); walk(x, d + 1); } return; } if (isUD(v)) throw I.err('104: Cannot store ' + typeofR(v) + ' in data store. Data stores can only accept valid UTF-8 characters.'); if (typeof v === 'function') throw I.err('Cannot store function in data store'); };
    walk(v, 0);
  }
  toJS(v, I) { if (v instanceof LuaTable) { if (v.length() > 0) { const a = []; for (let i = 1; i <= v.length(); i++) a.push(this.toJS(v.get(i), I)); return a; } const o = {}; for (const [k, x] of v.hash) o[k] = this.toJS(x, I); return o; } if (isUD(v)) throw I.err('Can\'t convert to JSON'); return v; }
  fromJS(v) { if (Array.isArray(v)) return arr(v.map(x => this.fromJS(x))); if (v && typeof v === 'object') { const t = new LuaTable(); for (const k in v) t.set(k, this.fromJS(v[k])); return t; } return v === null ? undefined : v; }
  inWorld(o) { return o.isDesc(this.game); }
  raycast(origin, dir, params, I) {
    // only the ground: a flat plane at the height the game's Ground module gives (if loaded), else y=0
    if (dir.y >= -1e-6) return undefined;
    let gy = 0;
    if (this.groundFn) { try { gy = this.groundFn(origin.x, origin.z); } catch (e) { gy = 0; } }
    const t = (gy - origin.y) / dir.y; if (t < 0 || t > 1) return undefined;
    const pos = v3(origin.x + dir.x * t, gy, origin.z + dir.z * t);
    return new Struct('RaycastResult', { Position: pos, Normal: v3(0, 1, 0), Instance: this.terrain, Material: I.enumItem('Material', 'Grass'), Distance: t * dir.mag });
  }
  mouse() {
    if (this._mouse) return this._mouse;
    const m = new Struct('Mouse', { Hit: new CF(), Target: undefined, X: 640, Y: 360, Icon: '', UnitRay: undefined, Origin: new CF(), TargetFilter: undefined }, {});
    m.newindex = (k, v) => { m.f[k] = v; };
    for (const e of ['Button1Down', 'Button1Up', 'Button2Down', 'Button2Up', 'Move', 'WheelForward', 'WheelBackward', 'Idle']) m.extra[e] = new Signal(this, 'Mouse.' + e);
    return (this._mouse = m);
  }
  // ── the world ──
  build(projectDir) {
    const I = this.I;
    const game = this.inst('DataModel', I); game.props.Name = 'Game'; this.game = game;
    I.G.set('game', game);
    this.services = {};
    const svc = (cls, name) => { const s = this.inst(cls, I); s.props.Name = name || cls; s.setParent(game, I); this.services[cls] = s; return s; };
    const ws = svc('Workspace'); I.G.set('workspace', ws); I.G.set('Workspace', ws);
    for (const n of ['Players', 'Lighting', 'ReplicatedStorage', 'ReplicatedFirst', 'ServerScriptService', 'ServerStorage', 'StarterGui', 'StarterPack', 'StarterPlayer', 'SoundService', 'Teams', 'Chat', 'TextChatService', 'RunService', 'UserInputService', 'TweenService', 'CollectionService', 'HttpService', 'DataStoreService', 'Debris', 'PathfindingService', 'PhysicsService', 'ContextActionService', 'GuiService', 'MarketplaceService', 'TeleportService', 'AssetService', 'ProximityPromptService', 'TextService', 'LocalizationService', 'BadgeService', 'GroupService', 'SocialService', 'VRService', 'HapticService', 'ContentProvider', 'Selection', 'StarterGui', 'MaterialService', 'AvatarEditorService', 'PolicyService', 'MessagingService', 'MemoryStoreService', 'AnalyticsService'].filter((x, i, a) => a.indexOf(x) === i)) {
      if (CLASSES[n]) svc(n);
    }
    const sp = this.services.StarterPlayer;
    const sps = this.inst('StarterPlayerScripts', I); sps.setParent(sp, I);
    const scs = this.inst('StarterCharacterScripts', I); scs.setParent(sp, I);
    this.terrain = this.inst('Terrain', I); this.terrain.setParent(ws, I);
    this.camera = this.inst('Camera', I); this.camera.setParent(ws, I); this.camera.props.CFrame = new CF([0, 20, 20]);
    ws.props.CurrentCamera = this.camera;
    const proj = JSON.parse(fs.readFileSync(path.join(projectDir, 'default.project.json'), 'utf8'));
    const fromPath = (name, p, parent) => {
      const full = path.join(projectDir, p);
      if (fs.statSync(full).isDirectory()) {
        const f = this.inst('Folder', I); f.props.Name = name || path.basename(full); f.setParent(parent, I);
        for (const e of fs.readdirSync(full).sort()) fromPath(null, path.join(p, e), f);
        return f;
      }
      for (const [suf, cls] of [['.server.luau', 'Script'], ['.client.luau', 'LocalScript'], ['.luau', 'ModuleScript']]) {
        if (full.endsWith(suf)) { const s = this.inst(cls, I); s.props.Name = name || path.basename(full).slice(0, -suf.length); s.source = fs.readFileSync(full, 'latin1'); s.setParent(parent, I); return s; }
      }
    };
    const node = (name, spec, parent) => {
      let o;
      if (spec.$path) o = fromPath(name, spec.$path, parent);
      else if (spec.$className || this.services[name]) { o = this.services[name] || (() => { const x = this.inst(spec.$className, I); x.props.Name = name; x.setParent(parent, I); return x; })(); }
      else { o = parent.children.find(c => c.props.Name === name); }
      if (spec.$properties) for (const k in spec.$properties) { let v = spec.$properties[k]; if (typeof v === 'string' && o.m.props[k] && o.m.props[k].ValueType.Category === 'Enum') v = I.enumItem(o.m.props[k].ValueType.Name, v); o.props[k] = v; }
      for (const k in spec) if (!k.startsWith('$')) node(k, spec[k], o);
      return o;
    };
    for (const k in proj.tree) if (!k.startsWith('$')) node(k, proj.tree[k], game);
    return game;
  }
  addPlayer() {
    const I = this.I;
    const p = this.inst('Player', I); p.props.Name = 'Tester'; p.props.DisplayName = 'Tester'; p.props.UserId = 1;
    for (const c of ['PlayerGui', 'Backpack', 'PlayerScripts']) { const x = this.inst(c, I); x.setParent(p, I); }
    this.player = p; this.players = [p];
    p.setParent(this.services.Players, I);
    this.services.Players.sig('PlayerAdded').fire([p], 'server');
    return p;
  }
  spawnCharacter(p) {
    const I = this.I;
    const old = p.props.Character; if (old) this.destroy(old, I);
    const ch = this.rig(I, p.props.Name);
    p.props.Character = ch;
    const hum = ch.children.find(c => c.cls === 'Humanoid');
    hum.sig('Died').conns.push(new (require('./roblox').Connection)(hum.sig('Died'), () => { this.schedule(5, () => { if (p.props.Character === ch) { const prev = this.I.ctx; this.I.ctx = 'server'; this.spawnCharacter(p); this.I.ctx = prev; } return []; }, [], 'respawn'); return []; }, false, 'server'));
    ch.setParent(this.services.Workspace, I);
    p.sig('CharacterAdded').fire([ch]);
    // the player's own scripts
    return ch;
  }
  rig(I, name) {
    const ch = this.inst('Model', I); ch.props.Name = name || 'Rig';
    const part = (n, size, y) => { const x = this.inst('Part', I); x.props.Name = n; x.props.Size = v3(...size); x.props.CFrame = new CF([3, y + 6, 93]); x.setParent(ch, I); return x; };
    const root = part('HumanoidRootPart', [2, 2, 1], 3); root.props.Transparency = 1;
    part('Head', [2, 1, 1], 4.5); part('UpperTorso', [2, 1.6, 1], 3); part('LowerTorso', [2, 0.4, 1], 2);
    for (const n of ['LeftUpperArm', 'RightUpperArm', 'LeftLowerArm', 'RightLowerArm', 'LeftHand', 'RightHand', 'LeftUpperLeg', 'RightUpperLeg', 'LeftLowerLeg', 'RightLowerLeg', 'LeftFoot', 'RightFoot']) part(n, [1, 1, 1], 1);
    ch.props.PrimaryPart = root;
    const h = this.inst('Humanoid', I); h.setParent(ch, I);
    const an = this.inst('Animator', I); an.setParent(h, I);
    return ch;
  }
  // a frame of the game
  frame(dt) {
    const I = this.I;
    this.now += dt;
    this.runQueue();
    const RS = this.services.RunService;
    RS.sig('Stepped').fire([this.now, dt]);
    RS.sig('Heartbeat').fire([dt]);
    if (this.clientStarted) {
      for (const r of this.renderSteps.slice()) this.spawn(r.f, [dt], 'renderstep ' + r.name, 'client');
      RS.sig('RenderStepped').fire([dt], 'client');
      RS.sig('PreRender').fire([dt], 'client');
    }
  }
}

module.exports = { Sim };
