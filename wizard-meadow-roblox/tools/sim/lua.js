// A small Lua 5.1/Luau interpreter: luaparse AST compiled to JS closures.
'use strict';
const luaparse = require('luaparse');

class LuaError extends Error {
  constructor(value, traceback) { super(typeof value === 'string' ? value : '(error object)'); this.value = value; this.luaTrace = traceback; }
}
class ThreadStop extends Error { constructor(m) { super(m); } }

class LuaTable {
  constructor() { this.hash = new Map(); this.mt = null; this.border = 0; }
  get(k) { if (typeof k === 'number' && k === 0) k = 0; return this.hash.get(k); }
  set(k, v) {
    if (k === undefined) throw new LuaError('table index is nil');
    if (typeof k === 'number' && isNaN(k)) throw new LuaError('table index is NaN');
    if (typeof k === 'number' && Object.is(k, -0)) k = 0;
    if (v === undefined) {
      if (this.hash.delete(k) && typeof k === 'number' && k <= this.border && k >= 1 && Number.isInteger(k)) this.border = k - 1;
      return;
    }
    if (this.frozen) throw new LuaError('attempt to modify a readonly table');
    this.hash.set(k, v);
    if (k === this.border + 1) { this.border++; while (this.hash.has(this.border + 1)) this.border++; }
  }
  length() { return this.border; }
}
class UserData { }
const isUD = v => v instanceof UserData;

function type(v) {
  if (v === undefined || v === null) return 'nil';
  const t = typeof v;
  if (t === 'boolean') return 'boolean';
  if (t === 'number') return 'number';
  if (t === 'string') return 'string';
  if (t === 'function') return 'function';
  if (v instanceof LuaTable) return 'table';
  if (v && v.isThread) return 'thread';
  if (isUD(v)) return 'userdata';
  return 'userdata';
}
function typeofR(v) {
  if (isUD(v) && v.typeName) return v.typeName;
  return type(v);
}

function fmtNum(n) {
  if (Number.isInteger(n) && Math.abs(n) < 1e16) return String(n);
  if (!isFinite(n)) return isNaN(n) ? 'nan' : (n > 0 ? 'inf' : '-inf');
  let s = n.toPrecision(14);
  if (s.includes('e')) { let [m, e] = s.split('e'); if (m.includes('.')) m = m.replace(/0+$/, '').replace(/\.$/, ''); const ex = parseInt(e, 10); return m + 'e' + (ex < 0 ? '-' : '+') + String(Math.abs(ex)).padStart(2, '0'); }
  if (s.includes('.')) s = s.replace(/0+$/, '').replace(/\.$/, '');
  return s;
}

class Interp {
  constructor() {
    this.G = new LuaTable();
    this.stack = []; // {name, file, line}
    this.line = 0; this.file = '?';
    this.callDepth = 0;
    this.stringMeta = null;
    this.onHook = null;
  }
  err(msg) { return new LuaError(this.file + ':' + this.line + ': ' + msg, this.traceback()); }
  traceback() {
    const s = this.stack.slice(-12).reverse().map(f => '  ' + f.file + ':' + f.line + ' in ' + (f.name || '?'));
    return s.join('\n');
  }
  tostring(v) {
    if (v === undefined || v === null) return 'nil';
    if (v === true) return 'true'; if (v === false) return 'false';
    if (typeof v === 'number') return fmtNum(v);
    if (typeof v === 'string') return v;
    if (v instanceof LuaTable) {
      const ts = v.mt && v.mt.get('__tostring'); if (ts) return this.call(ts, [v])[0];
      return 'table: 0x' + (v.__id || (v.__id = (Interp.idc = (Interp.idc || 0x1000) + 16)).toString(16));
    }
    if (typeof v === 'function') return 'function: 0x' + (v.__id || (v.__id = (Interp.idc = (Interp.idc || 0x1000) + 16)).toString(16));
    if (isUD(v)) return v.tostring ? v.tostring() : 'userdata';
    return String(v);
  }
  tonumber(v) {
    if (typeof v === 'number') return v;
    if (typeof v === 'string') { const s = v.trim(); if (s === '') return undefined; if (/^-?0x[0-9a-f]+$/i.test(s)) return parseInt(s, 16); const n = Number(s); return isNaN(n) ? undefined : n; }
    return undefined;
  }
  getmeta(v) {
    if (v instanceof LuaTable) return v.mt;
    if (typeof v === 'string') return this.stringMeta;
    return null;
  }
  index(o, k) {
    if (o instanceof LuaTable) {
      const v = o.hash.get(typeof k === 'number' && Object.is(k, -0) ? 0 : k);
      if (v !== undefined || !o.mt) return v;
      const h = o.mt.get('__index');
      if (h === undefined) return undefined;
      if (typeof h === 'function') return this.call(h, [o, k])[0];
      return this.index(h, k);
    }
    if (typeof o === 'string') { return this.stringMeta.get('__index').get(k); }
    if (isUD(o)) { return o.index(k, this); }
    throw this.err('attempt to index ' + type(o) + ' with ' + (typeof k === 'string' ? "'" + k + "'" : this.tostring(k)));
  }
  setindex(o, k, v) {
    if (o instanceof LuaTable) {
      if (o.mt && !o.hash.has(k)) {
        const h = o.mt.get('__newindex');
        if (h !== undefined) { if (typeof h === 'function') { this.call(h, [o, k, v]); return; } this.setindex(h, k, v); return; }
      }
      try { o.set(k, v); } catch (e) { if (e instanceof LuaError && !e.message.includes(':')) throw this.err(e.message); throw e; }
      return;
    }
    if (isUD(o)) { o.newindex(k, v, this); return; }
    throw this.err('attempt to index ' + type(o) + ' with ' + (typeof k === 'string' ? "'" + k + "'" : this.tostring(k)));
  }
  call(f, args) {
    if (typeof f === 'function') {
      if (++this.callDepth > 190) { this.callDepth = 0; throw this.err('stack overflow'); }
      try { const r = f(args, this); return r === undefined ? [] : r; } finally { this.callDepth--; }
    }
    if (f instanceof LuaTable && f.mt && f.mt.get('__call')) return this.call(f.mt.get('__call'), [f, ...args]);
    if (isUD(f) && f.call) return f.call(args, this) || [];
    throw this.err('attempt to call a ' + type(f) + ' value');
  }
  arith(op, a, b) {
    if (typeof a === 'number' && typeof b === 'number') return Interp.ops[op](a, b);
    const ev = { '+': '__add', '-': '__sub', '*': '__mul', '/': '__div', '%': '__mod', '^': '__pow', '//': '__idiv' }[op];
    if (isUD(a) && a.op) { const r = a.op(op, a, b, this); if (r !== undefined) return r; }
    if (isUD(b) && b.op) { const r = b.op(op, a, b, this); if (r !== undefined) return r; }
    const ma = this.getmeta(a), mb = this.getmeta(b);
    const h = (ma && ma.get(ev)) || (mb && mb.get(ev));
    if (h && typeof a !== 'string') return this.call(h, [a, b])[0];
    const na = this.tonumber(a), nb = this.tonumber(b);
    if (na !== undefined && nb !== undefined && (typeof a === 'string' || typeof b === 'string')) return Interp.ops[op](na, nb);
    const bad = (typeof a === 'number' || (typeof a === 'string' && na !== undefined)) ? b : a;
    throw this.err('attempt to perform arithmetic (' + ev.slice(2) + ') on ' + typeofR(a) + (bad === a ? '' : '') + ' and ' + typeofR(b));
  }
  eq(a, b) {
    if (a === b) return true;
    if (typeof a !== typeof b) return false;
    if (isUD(a) && isUD(b) && a.eq) return a.eq(b);
    if (a instanceof LuaTable && b instanceof LuaTable) {
      const h = (a.mt && a.mt.get('__eq')) || (b.mt && b.mt.get('__eq'));
      if (h) return !!this.call(h, [a, b])[0];
    }
    return false;
  }
  lt(a, b) {
    if (typeof a === 'number' && typeof b === 'number') return a < b;
    if (typeof a === 'string' && typeof b === 'string') return a < b;
    const h = (this.getmeta(a) && this.getmeta(a).get('__lt')) || (this.getmeta(b) && this.getmeta(b).get('__lt'));
    if (h) return !!this.call(h, [a, b])[0];
    throw this.err('attempt to compare ' + typeofR(a) + ' < ' + typeofR(b));
  }
  le(a, b) {
    if (typeof a === 'number' && typeof b === 'number') return a <= b;
    if (typeof a === 'string' && typeof b === 'string') return a <= b;
    const h = (this.getmeta(a) && this.getmeta(a).get('__le')) || (this.getmeta(b) && this.getmeta(b).get('__le'));
    if (h) return !!this.call(h, [a, b])[0];
    throw this.err('attempt to compare ' + typeofR(a) + ' <= ' + typeofR(b));
  }
  len(v) {
    if (typeof v === 'string') return v.length;
    if (v instanceof LuaTable) { const h = v.mt && v.mt.get('__len'); if (h) return this.call(h, [v])[0]; return v.length(); }
    throw this.err('attempt to get length of a ' + typeofR(v) + ' value');
  }
  concat(a, b) {
    const ok = v => typeof v === 'string' || typeof v === 'number';
    if (ok(a) && ok(b)) return (typeof a === 'number' ? fmtNum(a) : a) + (typeof b === 'number' ? fmtNum(b) : b);
    const h = (this.getmeta(a) && this.getmeta(a).get('__concat')) || (this.getmeta(b) && this.getmeta(b).get('__concat'));
    if (h) return this.call(h, [a, b])[0];
    throw this.err('attempt to concatenate ' + typeofR(a) + ' with ' + typeofR(b));
  }

  // ── compiler ──
  load(src, chunkname, locals) {
    let ast;
    try { ast = luaparse.parse(src, { luaVersion: '5.2', locations: true, comments: false, encodingMode: 'pseudo-latin1' }); }
    catch (e) { throw new LuaError(chunkname + ': syntax error: ' + e.message); }
    const body = this.block(ast.body, chunkname);
    const self = this;
    const fn = function (args) {
      const env = { vars: new Map(locals ? Object.entries(locals) : []), parent: null, varargs: args };
      const prevFile = self.file;
      self.stack.push({ name: 'main chunk', file: chunkname, line: 0 });
      try {
        const r = body(env);
        return r && r.t === 'ret' ? r.v : [];
      } finally { self.stack.pop(); self.file = prevFile; }
    };
    fn.luaName = chunkname;
    return fn;
  }
  block(stmts, file) {
    const cs = stmts.map(s => this.stmt(s, file));
    const n = cs.length;
    return function (env) {
      for (let i = 0; i < n; i++) { const r = cs[i](env); if (r !== undefined) return r; }
      return undefined;
    };
  }
  lookup(env, name) {
    for (let e = env; e; e = e.parent) if (e.vars.has(name)) return e;
    return null;
  }
  stmt(s, file) {
    const I = this, line = s.loc ? s.loc.start.line : 0;
    const at = () => { I.file = file; I.line = line; if (I.stack.length) I.stack[I.stack.length - 1].line = line; };
    switch (s.type) {
      case 'LocalStatement': {
        const names = s.variables.map(v => v.name), exprs = this.exprList(s.init, file);
        return function (env) {
          at();
          const vals = exprs(env);
          for (let i = 0; i < names.length; i++) env.vars.set(names[i], vals[i]);
        };
      }
      case 'AssignmentStatement': {
        const targets = s.variables.map(v => this.assigner(v, file)), exprs = this.exprList(s.init, file);
        if (targets.length === 1 && s.init.length === 1) {
          const e1 = this.expr(s.init[0], file), t1 = targets[0];
          return function (env) { at(); t1(env, e1(env)); };
        }
        return function (env) { at(); const vals = exprs(env); for (let i = 0; i < targets.length; i++) targets[i](env, vals[i]); };
      }
      case 'CallStatement': { const c = this.multi(s.expression, file); return function (env) { at(); c(env); }; }
      case 'IfStatement': {
        const clauses = s.clauses.map(c => ({ cond: c.condition ? this.expr(c.condition, file) : null, body: this.block(c.body, file) }));
        return function (env) {
          at();
          for (const c of clauses) {
            if (!c.cond || truthy(c.cond(env))) return c.body({ vars: new Map(), parent: env, varargs: env.varargs });
          }
        };
      }
      case 'WhileStatement': {
        const cond = this.expr(s.condition, file), body = this.block(s.body, file);
        return function (env) {
          at();
          while (truthy(cond(env))) {
            const r = body({ vars: new Map(), parent: env, varargs: env.varargs });
            if (r !== undefined) { if (r.t === 'brk') break; if (r.t === 'cont') continue; return r; }
          }
        };
      }
      case 'RepeatStatement': {
        const cond = this.expr(s.condition, file), body = this.block(s.body, file);
        return function (env) {
          at();
          for (;;) {
            const inner = { vars: new Map(), parent: env, varargs: env.varargs };
            const r = body(inner);
            if (r !== undefined) { if (r.t === 'brk') break; if (r.t !== 'cont') return r; }
            if (truthy(cond(inner))) break;
          }
        };
      }
      case 'ForNumericStatement': {
        const name = s.variable.name, a = this.expr(s.start, file), b = this.expr(s.end, file), c = s.step ? this.expr(s.step, file) : null, body = this.block(s.body, file);
        return function (env) {
          at();
          let i = I.tonumber(a(env)), lim = I.tonumber(b(env)), st = c ? I.tonumber(c(env)) : 1;
          if (i === undefined || lim === undefined || st === undefined) throw I.err("invalid 'for' initial value (number expected)");
          if (st === 0) throw I.err("'for' step is zero");
          for (; st > 0 ? i <= lim : i >= lim; i += st) {
            const inner = { vars: new Map([[name, i]]), parent: env, varargs: env.varargs };
            const r = body(inner);
            if (r !== undefined) { if (r.t === 'brk') break; if (r.t !== 'cont') return r; }
          }
        };
      }
      case 'ForGenericStatement': {
        const names = s.variables.map(v => v.name), exprs = this.exprList(s.iterators, file), body = this.block(s.body, file);
        return function (env) {
          at();
          let [f, st, ctl] = exprs(env);
          if (f instanceof LuaTable && !(f.mt && f.mt.get('__call'))) { const t = f; const it = I.pairsIter(t); f = it; st = t; ctl = undefined; }
          if (typeof f !== 'function' && !(f instanceof LuaTable) && !(isUD(f) && f.call)) throw I.err('attempt to iterate over a ' + typeofR(f) + ' value');
          for (;;) {
            const vals = I.call(f, [st, ctl]);
            if (vals[0] === undefined || vals[0] === null) break;
            ctl = vals[0];
            const vars = new Map();
            for (let i = 0; i < names.length; i++) vars.set(names[i], vals[i]);
            const r = body({ vars, parent: env, varargs: env.varargs });
            if (r !== undefined) { if (r.t === 'brk') break; if (r.t !== 'cont') return r; }
          }
        };
      }
      case 'FunctionDeclaration': {
        const fnc = this.func(s, file);
        if (s.isLocal) { const name = s.identifier.name; return function (env) { env.vars.set(name, undefined); env.vars.set(name, fnc(env)); }; }
        if (!s.identifier) return function () { };
        const asg = this.assigner(s.identifier, file, s);
        return function (env) { at(); asg(env, fnc(env)); };
      }
      case 'ReturnStatement': {
        const exprs = this.exprList(s.arguments, file);
        return function (env) { at(); return { t: 'ret', v: exprs(env) }; };
      }
      case 'BreakStatement': return function () { return { t: 'brk' }; };
      case 'DoStatement': { const body = this.block(s.body, file); return function (env) { return body({ vars: new Map(), parent: env, varargs: env.varargs }); }; }
      case 'GotoStatement': case 'LabelStatement': throw new LuaError(file + ':' + line + ': goto is not supported in Luau');
      default: throw new LuaError(file + ':' + line + ': unsupported statement ' + s.type);
    }
  }
  assigner(v, file, fdecl) {
    const I = this;
    if (v.type === 'Identifier') {
      const name = v.name;
      return function (env, val) { const e = I.lookup(env, name); if (e) e.vars.set(name, val); else I.G.set(name, val); };
    }
    if (v.type === 'MemberExpression') {
      const base = this.expr(v.base, file), key = v.identifier.name;
      return function (env, val) { I.setindex(base(env), key, val); };
    }
    if (v.type === 'IndexExpression') {
      const base = this.expr(v.base, file), key = this.expr(v.index, file);
      return function (env, val) { const b = base(env), k = key(env); I.setindex(b, k, val); };
    }
    throw new LuaError('cannot assign to ' + v.type);
  }
  func(node, file) {
    const I = this;
    const params = node.parameters.filter(p => p.type === 'Identifier').map(p => p.name);
    const isVar = node.parameters.some(p => p.type === 'VarargLiteral');
    const isMethod = node.identifier && node.identifier.type === 'MemberExpression' && node.identifier.indexer === ':';
    if (isMethod) params.unshift('self');
    const body = this.block(node.body, file);
    let name = 'anonymous';
    if (node.identifier) name = node.identifier.type === 'Identifier' ? node.identifier.name : (node.identifier.base.name || '?') + node.identifier.indexer + node.identifier.identifier.name;
    const line = node.loc ? node.loc.start.line : 0;
    return function (env) {
      const f = function (args) {
        const vars = new Map();
        for (let i = 0; i < params.length; i++) vars.set(params[i], args[i]);
        const inner = { vars, parent: env, varargs: isVar ? args.slice(params.length) : [] };
        const pf = I.file, pl = I.line;
        I.stack.push({ name, file, line });
        if (I.stack.length > 400) { I.stack.length = 0; throw I.err('stack overflow'); }
        try {
          const r = body(inner);
          return r && r.t === 'ret' ? r.v : [];
        } finally { I.stack.pop(); I.file = pf; I.line = pl; }
      };
      f.luaName = name; f.luaFile = file; f.luaLine = line;
      return f;
    };
  }
  exprList(list, file) {
    if (!list || list.length === 0) return () => [];
    const cs = list.map((e, i) => (i === list.length - 1 ? this.multi(e, file) : null));
    const ss = list.map((e, i) => (i < list.length - 1 ? this.expr(e, file) : null));
    const n = list.length;
    if (n === 1) return cs[0];
    return function (env) {
      const out = new Array(n - 1);
      for (let i = 0; i < n - 1; i++) out[i] = ss[i](env);
      const last = cs[n - 1](env);
      for (const v of last) out.push(v);
      return out;
    };
  }
  // an expression that may give several values (calls, ...)
  multi(e, file) {
    const I = this;
    if (e.type === 'CallExpression' || e.type === 'StringCallExpression' || e.type === 'TableCallExpression') {
      const line = e.loc ? e.loc.start.line : 0;
      const args = e.type === 'CallExpression' ? this.exprList(e.arguments, file) : e.type === 'StringCallExpression' ? (() => { const a = this.expr(e.argument, file); return env => [a(env)]; })() : (() => { const a = this.expr(e.arguments, file); return env => [a(env)]; })();
      const b = e.base;
      if (b.type === 'MemberExpression' && b.indexer === ':') {
        const obj = this.expr(b.base, file), m = b.identifier.name;
        return function (env) {
          const o = obj(env);
          I.file = file; I.line = line;
          if (o === undefined || o === null) throw I.err("attempt to index nil with '" + m + "'");
          const f = I.index(o, m);
          const a = args(env);
          I.file = file; I.line = line;
          if (f === undefined) throw I.err('attempt to call a nil value (method \'' + m + '\')');
          a.unshift(o);
          return I.call(f, a);
        };
      }
      const fn = this.expr(b, file);
      const fname = b.type === 'Identifier' ? b.name : b.type === 'MemberExpression' ? b.identifier.name : '?';
      return function (env) {
        const f = fn(env);
        const a = args(env);
        I.file = file; I.line = line;
        if (f === undefined || f === null) throw I.err("attempt to call a nil value ('" + fname + "')");
        return I.call(f, a);
      };
    }
    if (e.type === 'VarargLiteral') return env => env.varargs.slice();
    const s = this.expr(e, file);
    return env => [s(env)];
  }
  expr(e, file) {
    const I = this;
    const line = e.loc ? e.loc.start.line : 0;
    switch (e.type) {
      case 'NumericLiteral': { const v = e.value; return () => v; }
      case 'StringLiteral': { const v = e.value; return () => v; }
      case 'BooleanLiteral': { const v = e.value; return () => v; }
      case 'NilLiteral': return () => undefined;
      case 'VarargLiteral': return env => env.varargs[0];
      case 'Identifier': {
        const name = e.name;
        return function (env) {
          for (let x = env; x; x = x.parent) if (x.vars.has(name)) return x.vars.get(name);
          return I.G.get(name);
        };
      }
      case 'FunctionDeclaration': return this.func(e, file);
      case 'MemberExpression': {
        const base = this.expr(e.base, file), k = e.identifier.name;
        return function (env) { const b = base(env); I.file = file; I.line = line; if (b === undefined || b === null) throw I.err("attempt to index nil with '" + k + "'"); return I.index(b, k); };
      }
      case 'IndexExpression': {
        const base = this.expr(e.base, file), k = this.expr(e.index, file);
        return function (env) { const b = base(env), kk = k(env); I.file = file; I.line = line; if (b === undefined || b === null) throw I.err('attempt to index nil with ' + I.tostring(kk)); return I.index(b, kk); };
      }
      case 'CallExpression': case 'StringCallExpression': case 'TableCallExpression': { const m = this.multi(e, file); return env => m(env)[0]; }
      case 'TableConstructorExpression': {
        const fields = e.fields.map((f, i) => {
          if (f.type === 'TableKey') return { k: this.expr(f.key, file), v: this.expr(f.value, file) };
          if (f.type === 'TableKeyString') { const name = f.key.name; return { k: () => name, v: this.expr(f.value, file) }; }
          if (i === e.fields.length - 1) return { pos: true, m: this.multi(f.value, file) };
          return { pos: true, v: this.expr(f.value, file) };
        });
        return function (env) {
          const t = new LuaTable(); let n = 1;
          for (const f of fields) {
            if (f.pos) { if (f.m) { for (const v of f.m(env)) { if (v !== undefined) t.set(n, v); n++; } } else { const v = f.v(env); if (v !== undefined) t.set(n, v); n++; } }
            else { const k = f.k(env); I.file = file; I.line = line; if (k === undefined) throw I.err('table index is nil'); const v = f.v(env); if (v !== undefined) t.set(k, v); }
          }
          return t;
        };
      }
      case 'LogicalExpression': {
        const a = this.expr(e.left, file), b = this.expr(e.right, file);
        if (e.operator === 'and') return env => { const x = a(env); return truthy(x) ? b(env) : x; };
        return env => { const x = a(env); return truthy(x) ? x : b(env); };
      }
      case 'UnaryExpression': {
        const a = this.expr(e.argument, file);
        if (e.operator === 'not') return env => !truthy(a(env));
        if (e.operator === '#') return env => { const v = a(env); I.file = file; I.line = line; return I.len(v); };
        if (e.operator === '-') return env => {
          const v = a(env); if (typeof v === 'number') return -v;
          I.file = file; I.line = line;
          if (isUD(v) && v.op) { const r = v.op('unm', v, undefined, I); if (r !== undefined) return r; }
          const h = I.getmeta(v) && I.getmeta(v).get('__unm'); if (h) return I.call(h, [v])[0];
          const n = I.tonumber(v); if (n !== undefined) return -n;
          throw I.err('attempt to perform arithmetic (unm) on ' + typeofR(v));
        };
        throw new LuaError('unsupported unary ' + e.operator);
      }
      case 'BinaryExpression': {
        const a = this.expr(e.left, file), b = this.expr(e.right, file), op = e.operator;
        const set = () => { I.file = file; I.line = line; };
        switch (op) {
          case '+': return env => { const x = a(env), y = b(env); if (typeof x === 'number' && typeof y === 'number') return x + y; set(); return I.arith('+', x, y); };
          case '-': return env => { const x = a(env), y = b(env); if (typeof x === 'number' && typeof y === 'number') return x - y; set(); return I.arith('-', x, y); };
          case '*': return env => { const x = a(env), y = b(env); if (typeof x === 'number' && typeof y === 'number') return x * y; set(); return I.arith('*', x, y); };
          case '/': return env => { const x = a(env), y = b(env); if (typeof x === 'number' && typeof y === 'number') return x / y; set(); return I.arith('/', x, y); };
          case '%': case '^': case '//': return env => { const x = a(env), y = b(env); set(); return I.arith(op, x, y); };
          case '..': return env => { const x = a(env), y = b(env); set(); return I.concat(x, y); };
          case '==': return env => I.eq(a(env), b(env));
          case '~=': return env => !I.eq(a(env), b(env));
          case '<': return env => { const x = a(env), y = b(env); set(); return I.lt(x, y); };
          case '<=': return env => { const x = a(env), y = b(env); set(); return I.le(x, y); };
          case '>': return env => { const x = a(env), y = b(env); set(); return I.lt(y, x); };
          case '>=': return env => { const x = a(env), y = b(env); set(); return I.le(y, x); };
        }
        throw new LuaError('unsupported operator ' + op);
      }
      default: throw new LuaError(file + ':' + line + ': unsupported expression ' + e.type);
    }
  }
  pairsIter(t) {
    if (!(t instanceof LuaTable)) throw this.err('invalid argument #1 to pairs (table expected, got ' + typeofR(t) + ')');
    const keys = Array.from(t.hash.keys()); let i = 0;
    // array part first, in order, like Luau
    keys.sort((a, b) => { const an = typeof a === 'number' && Number.isInteger(a) && a >= 1, bn = typeof b === 'number' && Number.isInteger(b) && b >= 1; if (an && bn) return a - b; if (an) return -1; if (bn) return 1; return 0; });
    return () => { while (i < keys.length) { const k = keys[i++]; const v = t.hash.get(k); if (v !== undefined) return [k, v]; } return [undefined]; };
  }
}
Interp.ops = { '+': (a, b) => a + b, '-': (a, b) => a - b, '*': (a, b) => a * b, '/': (a, b) => a / b, '%': (a, b) => a - Math.floor(a / b) * b, '^': (a, b) => Math.pow(a, b), '//': (a, b) => Math.floor(a / b) };
function truthy(v) { return v !== undefined && v !== null && v !== false; }

module.exports = { Interp, LuaTable, LuaError, ThreadStop, UserData, isUD, type, typeofR, truthy, fmtNum };
