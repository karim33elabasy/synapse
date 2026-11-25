// Developer-only reference tool (specs/020 research R2). Usage:
//   node tool/hairline/reference.mjs <path to @lucasmarkes/hairline dist/index.js> <out dir>
// Loads the REAL package under the fake DOM of dom_shim.mjs, mounts terrain, vault, phone, hub
// and plot, plays a fixed pointer script against each and writes, per figure, the script and
// the geometry of every drawn element after each `record` step to <out dir>/<figure>.json.
// The Dart parity test replays the same script on the port and compares every point.
// The package is data here: install it in a scratch folder (npm pack), never into the repo.
import { mkdirSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { advanceFrame, clock, El, flushTimers, installShim } from './dom_shim.mjs';

const [, , pkgPath, outDir] = process.argv;
if (!pkgPath || !outDir) {
  console.error('usage: node reference.mjs <dist/index.js> <out dir>');
  process.exit(2);
}

const doc = installShim();
const lib = await import(pathToFileURL(resolve(pkgPath)).href);

const r4 = (n) => Math.round(n * 1e4) / 1e4;

/** "M1 2L3 4Z" -> [{c: closed, p: [[1,2],[3,4]]}] */
function parseD(d) {
  const subs = [];
  for (const m of d.matchAll(/([MLZ])([^MLZ]*)/g)) {
    const [, cmd, rest] = m;
    if (cmd === 'Z') {
      if (subs.length) subs[subs.length - 1].c = true;
      continue;
    }
    const [x, y] = rest.trim().split(/\s+/).map(Number);
    if (cmd === 'M') subs.push({ c: false, p: [[r4(x), r4(y)]] });
    else subs[subs.length - 1].p.push([r4(x), r4(y)]);
  }
  return subs;
}

const DRAWN = new Set(['path', 'ellipse', 'circle', 'polygon', 'line']);

function dump(node, out = []) {
  for (const c of node.children) {
    if (DRAWN.has(c.tagName)) {
      const e = { tag: c.tagName, cls: (c.getAttribute('class') ?? '').split(/\s+/).filter(Boolean).sort() };
      if (c.tagName === 'path') e.d = parseD(c.getAttribute('d') ?? '');
      else {
        for (const k of ['cx', 'cy', 'rx', 'ry', 'r']) if (c.hasAttribute(k)) e[k] = r4(Number(c.getAttribute(k)));
      }
      out.push(e);
    } else dump(c, out);
  }
  return out;
}

const grid = [
  [200, 166],
  [120, 130],
  [300, 210],
  [250, 80],
  [80, 250],
];
const SCRIPTS = {
  terrain: { intensity: 0.5, pos: grid, sparse: true },
  vault: { intensity: 0.7, pos: grid, sweep: true },
  phone: {
    intensity: 0.5,
    pos: [
      [100, 140],
      [250, 100],
      [320, 200],
      [200, 260],
      [60, 170],
    ],
  },
  hub: {
    intensity: 0.5,
    sparse: true,
    pos: [
      [205, 112],
      [328, 179],
      [201, 243],
      [76, 177],
      [200, 166],
    ],
  },
  plot: {
    intensity: 0.5,
    pos: [
      [90, 200],
      [160, 200],
      [230, 200],
      [300, 200],
      [210, 120],
    ],
  },
};

mkdirSync(outDir, { recursive: true });

for (const [name, cfg] of Object.entries(SCRIPTS)) {
  clock.now = 1000;
  const el = new El('div', doc);
  let caption = '';
  const fig = lib[name](el, { intensity: cfg.intensity, onRead: (t) => (caption = t) });
  const steps = [];
  const frames = [];
  const record = () => {
    steps.push({ op: 'record' });
    const svg = el.children.find((c) => c.tagName === 'svg');
    frames.push({ caption, el: dump(svg) });
  };
  const move = (x, y) => {
    steps.push({ op: 'move', x, y });
    el.dispatch('pointermove', { clientX: x, clientY: y });
  };
  const advance = (n) => {
    steps.push({ op: 'advance', n });
    for (let i = 0; i < n; i++) advanceFrame();
  };
  const leave = () => {
    steps.push({ op: 'leave' });
    el.dispatch('pointerleave', {});
    flushTimers();
  };

  record(); // as mounted
  advance(30);
  record(); // at rest
  if (cfg.sweep) {
    // A slow turn that comes to rest on the combination (40): the three bolts draw back.
    for (let k = 0; k <= 80; k++) {
      const a = (k * 2 * Math.PI) / 180;
      move(200 + 46 * Math.cos(a), 205 - 22 * Math.sin(a));
      advance(2);
      if (k % 10 === 0) record();
    }
    for (const n of [20, 40, 90]) {
      advance(n);
      record();
    }
    leave();
    advance(60);
    record();
    // Circle the dial: ~1.3 turns, one move every two frames.
    for (let k = 0; k <= 48; k++) {
      const a = (k / 36) * Math.PI * 2;
      move(200 + 46 * Math.cos(a) * 1.0, 205 - 22 * Math.sin(a));
      advance(2);
      if (k % 8 === 0) record();
    }
    advance(60);
    record();
  }
  for (const [x, y] of cfg.pos) {
    move(x, y);
    record();
    if (!cfg.sparse) {
      advance(3);
      record();
      advance(17);
    } else {
      advance(20);
    }
    record();
    advance(70);
    record();
  }
  const last = cfg.pos[cfg.pos.length - 1];
  steps.push({ op: 'intensity', v: 1 });
  fig.update({ intensity: 1 });
  advance(90);
  record();
  move(last[0] + 10, last[1] - 10);
  advance(60);
  record();
  leave();
  record();
  advance(3);
  record();
  advance(30);
  record();
  advance(90);
  record();

  const file = `${outDir}/${name}.json`;
  writeFileSync(file, JSON.stringify({ figure: name, package: '@lucasmarkes/hairline@0.5.1', intensity: cfg.intensity, steps, frames }));
  console.log(name, 'frames', frames.length, 'elements', frames[0].el.length, 'captions', [...new Set(frames.map((f) => f.caption))].slice(0, 8).join(' | '));
  fig.destroy();
}
