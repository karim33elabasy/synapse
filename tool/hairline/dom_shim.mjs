// Developer-only: a tiny fake DOM that is just enough for the original @lucasmarkes/hairline
// package (MIT, (c) 2026 Lucas Marques) to mount a figure, so `reference.mjs` can dump its
// geometry as the fixtures the Dart port is tested against. It is not part of the app.
//
// Time is virtual: `advance()` moves the clock one frame at a time and runs the animation
// frame callbacks and timers, so a run is deterministic.

export const clock = { now: 0 };
const frameQueue = [];
const timers = [];
let nextId = 1;

class ClassList {
  constructor(el) {
    this.el = el;
  }
  list() {
    return (this.el.attrs.get('class') ?? '').split(/\s+/).filter(Boolean);
  }
  toggle(name, force) {
    const l = this.list();
    const has = l.includes(name);
    const on = force === undefined ? !has : !!force;
    if (on && !has) l.push(name);
    if (!on && has) l.splice(l.indexOf(name), 1);
    this.el.attrs.set('class', l.join(' '));
    return on;
  }
}

export class El {
  constructor(tag, doc) {
    this.tagName = tag;
    this.ownerDocument = doc;
    this.nodeType = 1;
    this.attrs = new Map();
    this.children = [];
    this.parentNode = null;
    this.listeners = new Map();
    this.classList = new ClassList(this);
  }
  setAttribute(k, v) {
    this.attrs.set(k, String(v));
  }
  getAttribute(k) {
    return this.attrs.has(k) ? this.attrs.get(k) : null;
  }
  hasAttribute(k) {
    return this.attrs.has(k);
  }
  removeAttribute(k) {
    this.attrs.delete(k);
  }
  appendChild(c) {
    c.remove();
    c.parentNode = this;
    this.children.push(c);
    return c;
  }
  after(...nodes) {
    const p = this.parentNode;
    if (!p) return;
    for (const n of nodes) n.remove();
    const i = p.children.indexOf(this);
    p.children.splice(i + 1, 0, ...nodes);
    for (const n of nodes) n.parentNode = p;
  }
  before(...nodes) {
    const p = this.parentNode;
    if (!p) return;
    for (const n of nodes) n.remove();
    const i = p.children.indexOf(this);
    p.children.splice(i, 0, ...nodes);
    for (const n of nodes) n.parentNode = p;
  }
  remove() {
    const p = this.parentNode;
    if (!p) return;
    p.children.splice(p.children.indexOf(this), 1);
    this.parentNode = null;
  }
  replaceChildren() {
    for (const c of this.children) c.parentNode = null;
    this.children = [];
  }
  contains(n) {
    for (let x = n; x; x = x.parentNode) if (x === this) return true;
    return false;
  }
  matches() {
    return false;
  }
  getRootNode() {
    return this.ownerDocument;
  }
  getBoundingClientRect() {
    return { left: 0, top: 0, width: 400, height: 320, right: 400, bottom: 320 };
  }
  addEventListener(type, fn) {
    if (!this.listeners.has(type)) this.listeners.set(type, new Set());
    this.listeners.get(type).add(fn);
  }
  removeEventListener(type, fn) {
    this.listeners.get(type)?.delete(fn);
  }
  dispatch(type, ev) {
    for (const fn of [...(this.listeners.get(type) ?? [])]) fn({ pointerType: 'mouse', ...ev });
  }
  set textContent(v) {
    this._text = v;
  }
  get textContent() {
    return this._text ?? '';
  }
}

export function installShim() {
  const doc = {
    nodeType: 9,
    activeElement: null,
    createElementNS: (_ns, tag) => new El(tag, doc),
    createElement: (tag) => new El(tag, doc),
  };
  doc.documentElement = new El('html', doc);
  doc.head = new El('head', doc);
  doc.defaultView = { CSS: undefined };
  const win = {
    setTimeout: (fn, ms = 0) => {
      const id = nextId++;
      timers.push({ id, fn, due: clock.now + ms });
      return id;
    },
    clearTimeout: (id) => {
      const i = timers.findIndex((t) => t.id === id);
      if (i >= 0) timers.splice(i, 1);
    },
  };
  const def = (k, v) => Object.defineProperty(globalThis, k, { value: v, configurable: true, writable: true });
  def('document', doc);
  def('window', win);
  def('setTimeout', win.setTimeout);
  def('clearTimeout', win.clearTimeout);
  def('performance', { now: () => clock.now });
  def('requestAnimationFrame', (fn) => {
    const id = nextId++;
    frameQueue.push({ id, fn });
    return id;
  });
  def('cancelAnimationFrame', (id) => {
    const i = frameQueue.findIndex((f) => f.id === id);
    if (i >= 0) frameQueue.splice(i, 1);
  });
  // Always visible: the observer reports an intersection as soon as it is asked to watch.
  def(
    'IntersectionObserver',
    class {
      constructor(cb) {
        this.cb = cb;
      }
      observe(target) {
        this.cb([{ target, isIntersecting: true }]);
      }
      unobserve() {}
      disconnect() {}
    },
  );
  // Reduce motion off.
  def('matchMedia', () => ({ matches: false, addEventListener() {}, removeEventListener() {} }));
  return doc;
}

/// Runs every timer that is due (a mouse leave is a 0 ms timer in the original).
export function flushTimers() {
  for (;;) {
    const i = timers.findIndex((t) => t.due <= clock.now);
    if (i < 0) return;
    const [t] = timers.splice(i, 1);
    t.fn();
  }
}

/// One frame of virtual time (1/60 s): timers first, then the animation frame callbacks.
export function advanceFrame() {
  clock.now += 1000 / 60;
  flushTimers();
  const run = frameQueue.splice(0);
  for (const f of run) f.fn(clock.now);
}
