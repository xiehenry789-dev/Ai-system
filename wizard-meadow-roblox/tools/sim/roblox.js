'use strict';
const { UserData, LuaTable, LuaError, ThreadStop, typeofR, truthy, isUD, fmtNum } = require('./lua');
const { tbl, arr, fn, fnA } = require('./std');
const T = require('./types');
const { V3, V2, CF, Color3, Struct, v3 } = T;
const API = require('./api.json');

// ── the API dump ──
const CLASSES = {};
for (const c of API.Classes) CLASSES[c.Name] = c;
const ENUMS = {};
for (const e of API.Enums) ENUMS[e.Name] = e;
const memberCache = {};
function members(cls) {
  if (memberCache[cls]) return memberCache[cls];
  const out = { props: {}, funcs: {}, events: {}, callbacks: {} };
  for (let c = CLASSES[cls]; c; c = CLASSES[c.Superclass]) {
    for (const m of c.Members) {
      if (m.Tags && m.Tags.includes('NotScriptable')) continue;
      const bucket = m.MemberType === 'Property' ? out.props : m.MemberType === 'Function' ? out.funcs : m.MemberType === 'Event' ? out.events : out.callbacks;
      if (!(m.Name in bucket)) bucket[m.Name] = m;
    }
  }
  return (memberCache[cls] = out);
}
function isA(cls, base) { for (let c = CLASSES[cls]; c; c = CLASSES[c.Superclass]) if (c.Name === base) return true; return false; }

class EnumItem extends UserData {
  constructor(en, name, value) { super(); this.en = en; this.name = name; this.value = value; this.typeName = 'EnumItem'; }
  index(k, I) { if (k === 'Name') return this.name; if (k === 'Value') return this.value; if (k === 'EnumType') return I.enums[this.en]; if (k === 'IsA') return fn((I, s, n) => n === this.en); throw I.err(k + ' is not a valid member of "Enum.' + this.en + '.' + this.name + '"'); }
  newindex(k, v, I) { throw I.err(k + ' cannot be assigned to'); }
  tostring() { return 'Enum.' + this.en + '.' + this.name; }
}
class EnumType extends UserData {
  constructor(name) { super(); this.name = name; this.items = {}; this.typeName = 'Enum'; for (const it of ENUMS[name].Items) { const e = new EnumItem(name, it.Name, it.Value); this.items[it.Name] = e; for (const l of it.LegacyNames || []) if (!this.items[l]) this.items[l] = e; } }
  index(k, I) { if (k === 'GetEnumItems') return fn(() => arr([...new Set(Object.values(this.items))])); if (k === 'FromName') return fn((I, s, n) => this.items[n]); if (k === 'FromValue') return fn((I, s, v) => Object.values(this.items).find(x => x.value === v)); const it = this.items[k]; if (!it) throw I.err(k + ' is not a valid member of "Enum.' + this.name + '"'); return it; }
  newindex(k, v, I) { throw I.err('cannot assign'); }
  tostring() { return this.name; }
}
class Enums extends UserData {
  constructor() { super(); this.cache = {}; this.typeName = 'Enums'; }
  index(k, I) { if (!ENUMS[k]) throw I.err(k + ' is not a valid member of "Enum"'); return this.cache[k] || (this.cache[k] = new EnumType(k)); }
  newindex(k, v, I) { throw I.err('cannot assign'); }
}

// ── signals ──
class Signal extends UserData {
  constructor(sim, name) { super(); this.sim = sim; this.name = name; this.conns = []; this.typeName = 'RBXScriptSignal'; this.waiters = 0; }
  index(k, I) {
    const self = this;
    if (k === 'Connect' || k === 'connect') return fn((I, s, f) => { if (typeof f !== 'function') throw I.err('Attempt to connect failed: Passed value is not a function'); const c = new Connection(self, f, false, I.ctx); self.conns.push(c); return c; });
    if (k === 'Once') return fn((I, s, f) => { const c = new Connection(self, f, true, I.ctx); self.conns.push(c); return c; });
    if (k === 'Wait' || k === 'wait') return fn((I) => { self.sim.waited(I, 'Signal ' + self.name + ':Wait()'); return self.last || []; });
    if (k === 'ConnectParallel') return fn((I, s, f) => { const c = new Connection(self, f, false, I.ctx); self.conns.push(c); return c; });
    throw I.err(k + ' is not a valid member of RBXScriptSignal');
  }
  newindex(k, v, I) { throw I.err('cannot assign to signal'); }
  fire(args, ctx) {
    this.last = args;
    for (const c of this.conns.slice()) {
      if (!c.connected) continue;
      if (ctx && c.ctx !== ctx) continue;
      if (c.once) c.connected = false;
      this.sim.spawn(c.f, args, 'event ' + this.name, c.ctx);
    }
  }
  tostring() { return 'Signal ' + this.name; }
}
class Connection extends UserData {
  constructor(sig, f, once, ctx) { super(); this.sig = sig; this.f = f; this.once = once; this.connected = true; this.ctx = ctx; this.typeName = 'RBXScriptConnection'; }
  index(k, I) { if (k === 'Disconnect' || k === 'disconnect') return fn(() => { this.connected = false; }); if (k === 'Connected') return this.connected; throw I.err(k + ' is not a valid member of RBXScriptConnection'); }
  newindex(k, v, I) { throw I.err('cannot assign'); }
}

// ── defaults by value type ──
const OVERRIDE = {
  'BasePart.Size': () => v3(4, 1, 2), 'Part.Size': () => v3(4, 1, 2), 'BasePart.Anchored': false, 'BasePart.CanCollide': true, 'BasePart.CanQuery': true, 'BasePart.CanTouch': true, 'BasePart.CastShadow': true, 'BasePart.Locked': false,
  'BasePart.Color': () => new Color3(163 / 255, 162 / 255, 165 / 255), 'BasePart.Material': ['Material', 'Plastic'], 'BasePart.Transparency': 0, 'BasePart.Reflectance': 0,
  'Instance.Archivable': true, 'Humanoid.Health': 100, 'Humanoid.MaxHealth': 100, 'Humanoid.WalkSpeed': 16, 'Humanoid.JumpPower': 50, 'Humanoid.JumpHeight': 7.2, 'Humanoid.UseJumpPower': true, 'Humanoid.HipHeight': 2, 'Humanoid.AutoRotate': true, 'Humanoid.RequiresNeck': true, 'Humanoid.BreakJointsOnDeath': true,
  'GuiObject.Visible': true, 'GuiObject.Active': false, 'GuiObject.Size': () => T.udim2(0, 100, 0, 100), 'GuiObject.BackgroundColor3': () => new Color3(1, 1, 1), 'GuiObject.BorderSizePixel': 1, 'GuiObject.ZIndex': 1,
  'TextLabel.TextSize': 14, 'TextButton.TextSize': 14, 'TextBox.TextSize': 14, 'TextLabel.TextColor3': () => new Color3(0, 0, 0), 'TextButton.TextColor3': () => new Color3(0, 0, 0), 'TextButton.Text': 'Button', 'TextLabel.Text': 'Label', 'TextButton.AutoButtonColor': true,
  'LayerCollector.Enabled': true, 'ScreenGui.ResetOnSpawn': true, 'Light.Enabled': true, 'Light.Brightness': 1, 'PointLight.Range': 8, 'SpotLight.Range': 16, 'SurfaceLight.Range': 16, 'Light.Color': () => new Color3(1, 1, 1),
  'Sound.Volume': 0.5, 'Sound.PlaybackSpeed': 1, 'Sound.RollOffMaxDistance': 10000, 'Sound.RollOffMinDistance': 10, 'Camera.FieldOfView': 70, 'Lighting.ClockTime': 14, 'Lighting.Brightness': 2, 'Workspace.Gravity': 196.2,
  'ProximityPrompt.MaxActivationDistance': 10, 'ProximityPrompt.RequiresLineOfSight': true, 'ProximityPrompt.Enabled': true, 'ProximityPrompt.ActionText': 'Interact', 'ProximityPrompt.KeyboardKeyCode': ['KeyCode', 'E'],
  'ParticleEmitter.Enabled': true, 'ParticleEmitter.Rate': 20, 'Fire.Enabled': true, 'Smoke.Enabled': true, 'Sparkles.Enabled': true, 'Trail.Enabled': true, 'Beam.Enabled': true, 'Attachment.Visible': false, 'Constraint.Enabled': true, 'JointInstance.Enabled': true, 'WeldConstraint.Enabled': true,
  'BillboardGui.AlwaysOnTop': false, 'UIStroke.Thickness': 1, 'UIStroke.Enabled': true, 'Highlight.Enabled': true, 'Model.LevelOfDetail': ['ModelLevelOfDetail', 'Automatic'], 'Humanoid.DisplayDistanceType': ['HumanoidDisplayDistanceType', 'Viewer'],
  'Terrain.WaterColor': () => new Color3(0.05, 0.33, 0.36), 'Atmosphere.Density': 0.3, 'Clouds.Cover': 0.5, 'Clouds.Density': 0.7, 'Clouds.Enabled': true, 'Sky.CelestialBodiesShown': true, 'Sky.StarCount': 3000,
  'TextLabel.Font': ['Font', 'Legacy'], 'TextButton.Font': ['Font', 'Legacy'], 'ImageLabel.ImageColor3': () => new Color3(1, 1, 1), 'ImageButton.ImageColor3': () => new Color3(1, 1, 1), 'TextLabel.TextScaled': false, 'TextLabel.TextWrapped': false,
  'Workspace.StreamingEnabled': false, 'Players.CharacterAutoLoads': true, 'Players.RespawnTime': 5, 'Script.Enabled': true, 'LocalScript.Enabled': true, 'BaseScript.Enabled': true, 'Seat.Disabled': false, 'SpawnLocation.Enabled': true, 'SpawnLocation.Duration': 10, 'SpawnLocation.Neutral': true,
  'UIListLayout.SortOrder': ['SortOrder', 'Name'], 'Highlight.FillTransparency': 0.5, 'Highlight.OutlineTransparency': 0, 'DepthOfFieldEffect.Enabled': true, 'PostEffect.Enabled': true, 'BloomEffect.Intensity': 0.4,
};
function defaultFor(I, cls, name, m) {
  for (let c = CLASSES[cls]; c; c = CLASSES[c.Superclass]) {
    const o = OVERRIDE[c.Name + '.' + name];
    if (o !== undefined) { if (typeof o === 'function') return o(); if (Array.isArray(o)) return I.enumItem(o[0], o[1]); return o; }
  }
  const vt = m.ValueType;
  if (vt.Category === 'Primitive') { if (vt.Name === 'bool') return false; if (vt.Name === 'string') return name === 'Name' ? cls : ''; return 0; }
  if (vt.Category === 'Enum') { const e = ENUMS[vt.Name]; return e && e.Items[0] ? I.enumItem(vt.Name, e.Items[0].Name) : undefined; }
  if (vt.Category === 'Class') return undefined;
  switch (vt.Name) {
    case 'Vector3': return v3(0, 0, 0); case 'Vector2': return new V2(0, 0); case 'CFrame': case 'CoordinateFrame': return new CF(); case 'Color3': return new Color3(1, 1, 1);
    case 'UDim2': return T.udim2(0, 0, 0, 0); case 'UDim': return T.udim(0, 0);
    case 'NumberRange': return new Struct('NumberRange', { Min: 0, Max: 0 }); case 'NumberSequence': return new Struct('NumberSequence', { Keypoints: new LuaTable() }); case 'ColorSequence': return new Struct('ColorSequence', { Keypoints: new LuaTable() });
    case 'BrickColor': return new Struct('BrickColor', { Name: 'Medium stone grey', Color: new Color3(0.64, 0.64, 0.65), Number: 194 });
    case 'Content': return new Struct('Content', { Uri: '', Object: null });
    case 'Font': return new Struct('Font', { Family: 'rbxasset://fonts/families/LegacyArial.json', Weight: null, Style: null, Bold: false });
    case 'Rect': return new Struct('Rect', { Min: new V2(0, 0), Max: new V2(0, 0), Width: 0, Height: 0 });
  }
  return undefined;
}
const PRIM = { bool: 'boolean', string: 'string', float: 'number', double: 'number', int: 'number', int64: 'number' };
function checkValue(I, inst, name, m, v) {
  const vt = m.ValueType;
  const where = () => 'Unable to assign property ' + name + '. ';
  if (vt.Category === 'Primitive') {
    const want = PRIM[vt.Name];
    if (!want) return v;
    if (want === 'number' && typeof v === 'string' && I.tonumber(v) !== undefined) return I.tonumber(v);
    if (want === 'string' && typeof v === 'number') return fmtNum(v);
    if (typeof v !== want) throw I.err(where() + vt.Name + ' expected, got ' + typeofR(v));
    if (want === 'number' && isNaN(v) && name !== 'Transparency') I.sim.note('NaN assigned to ' + inst.cls + '.' + name, I);
    return v;
  }
  if (vt.Category === 'Enum') {
    if (v instanceof EnumItem) { if (v.en !== vt.Name) throw I.err(where() + 'EnumItem of type ' + vt.Name + ' expected, got an EnumItem of type ' + v.en); return v; }
    if (typeof v === 'number') { const it = ENUMS[vt.Name].Items.find(x => x.Value === v); if (!it) throw I.err(where() + 'Invalid value ' + v + ' for enum ' + vt.Name); return I.enumItem(vt.Name, it.Name); }
    if (typeof v === 'string') { const it = ENUMS[vt.Name].Items.find(x => x.Name === v); if (!it) throw I.err(where() + 'Invalid value "' + v + '" for enum ' + vt.Name); return I.enumItem(vt.Name, it.Name); }
    throw I.err(where() + 'EnumItem expected, got ' + typeofR(v));
  }
  if (vt.Category === 'Class') {
    if (v === undefined || v === null) return undefined;
    if (!(v instanceof Inst)) throw I.err(where() + vt.Name + ' expected, got ' + typeofR(v));
    if (!isA(v.cls, vt.Name)) throw I.err(where() + vt.Name + ' expected, got ' + v.cls);
    return v;
  }
  // DataType
  const tn = vt.Name === 'CoordinateFrame' ? 'CFrame' : vt.Name;
  if (tn === 'Content') { if (typeof v === 'string') return new Struct('Content', { Uri: v, Object: null }); if (v instanceof Struct && v.typeName === 'Content') return v; throw I.err(where() + 'Content expected, got ' + typeofR(v)); }
  if (tn === 'ContentId' || tn === 'string') { if (typeof v !== 'string') throw I.err(where() + 'string expected, got ' + typeofR(v)); return v; }
  if (['Vector3', 'Vector2', 'CFrame', 'Color3', 'UDim2', 'UDim', 'NumberRange', 'NumberSequence', 'ColorSequence', 'BrickColor', 'Rect', 'Font', 'PhysicalProperties'].includes(tn)) {
    if (tn === 'PhysicalProperties' && v === undefined) return v;
    if (typeofR(v) !== tn) throw I.err(where() + tn + ' expected, got ' + typeofR(v));
  }
  return v;
}

let uid = 0;
class Inst extends UserData {
  constructor(sim, cls, I) {
    super();
    this.sim = sim; this.cls = cls; this.props = {}; this.children = []; this.parent = null; this.attrs = new Map(); this.tags = new Set(); this.signals = {}; this.id = ++uid;
    this.typeName = 'Instance';
    this.props.Name = cls;
    this.m = members(cls);
  }
  get name() { return this.props.Name; }
  sig(name) { return this.signals[name] || (this.signals[name] = new Signal(this.sim, this.cls + '.' + name)); }
  tostring() { return this.props.Name; }
  fullName() { const parts = []; for (let p = this; p && p.cls !== 'DataModel'; p = p.parent) parts.unshift(p.props.Name); return parts.join('.'); }
  isDesc(of) { for (let p = this.parent; p; p = p.parent) if (p === of) return true; return false; }
  descendants() { const out = []; const walk = n => { for (const c of n.children) { out.push(c); walk(c); } }; walk(this); return out; }
  get(k, I) {
    if (k in this.props) return this.props[k];
    const p = this.m.props[k];
    if (p) { const d = defaultFor(I, this.cls, k, p); this.props[k] = d; return d; }
    return undefined;
  }
  setParent(p, I) {
    if (p === this) throw I.err('Attempt to set ' + this.fullName() + ' as its own parent');
    if (p && p.isDesc(this)) throw I.err('Attempt to set parent of ' + this.fullName() + ' to ' + p.fullName() + ' would result in circular reference');
    if (this.destroyed && p) throw I.err('The Parent property of ' + this.props.Name + ' is locked, current parent: NULL, new parent ' + p.props.Name);
    const old = this.parent;
    if (old === p) return;
    if (old) { old.children.splice(old.children.indexOf(this), 1); old.sig('ChildRemoved').fire([this]); }
    this.parent = p || null;
    if (p) { p.children.push(this); p.sig('ChildAdded').fire([this]); for (let a = p; a; a = a.parent) { a.sig('DescendantAdded').fire([this]); } }
    this.sig('AncestryChanged').fire([this, p]);
    this.sim.onParent(this, old, p, I);
  }
  index(k, I) {
    const sim = this.sim;
    if (this.destroyed && k !== 'Parent' && k !== 'Name' && sim.strictDestroyed) { }
    // special readers
    const sp = sim.readers[k];
    if (sp) { const r = sp(this, I); if (r !== sim.PASS) return r; }
    if (k === 'Parent') return this.parent || undefined;
    if (k === 'ClassName') return this.cls;
    if (this.m.props[k]) return this.get(k, I);
    if (this.m.funcs[k] || sim.methods[k]) {
      const impl = sim.methods[k];
      if (impl && (!impl.only || impl.only.some(c => isA(this.cls, c)))) return impl.f;
      if (this.m.funcs[k]) { sim.unimpl(this.cls + ':' + k); return fn(() => undefined); }
    }
    if (this.m.events[k]) return this.sig(k);
    if (this.m.callbacks[k]) return this.props[k];
    const child = this.children.find(c => c.props.Name === k);
    if (child) return child;
    throw I.err(k + ' is not a valid member of ' + this.cls + ' "' + this.fullName() + '"');
  }
  newindex(k, v, I) {
    const sim = this.sim;
    if (k === 'Parent') { if (v !== undefined && !(v instanceof Inst)) throw I.err('Unable to assign property Parent. Instance expected, got ' + typeofR(v)); this.setParent(v, I); return; }
    const w = sim.writers[k];
    if (w && w(this, v, I) !== sim.PASS) return;
    const p = this.m.props[k];
    if (!p) {
      if (this.m.callbacks[k]) { this.props[k] = v; return; }
      throw I.err(k + ' is not a valid member of ' + this.cls + ' "' + this.fullName() + '"');
    }
    if (p.Tags && p.Tags.includes('ReadOnly')) throw I.err('Unable to assign property ' + k + '. Property is read only');
    if (p.Tags && p.Tags.includes('Deprecated')) sim.note('deprecated property ' + this.cls + '.' + k, I);
    v = checkValue(I, this, k, p, v);
    const old = this.props[k];
    this.props[k] = v;
    if (old !== v) { const s = this.signals['Prop_' + k]; if (s) s.fire([]); const ch = this.signals.Changed; if (ch) ch.fire([k]); }
    sim.afterWrite(this, k, v, I);
  }
}

module.exports = { Inst, Signal, Connection, EnumItem, Enums, members, isA, CLASSES, ENUMS };
