// Hairline figures for the console's empty states (specs/020 T083). A classic script that loads the vendored
// package (admin/vendor/hairline/index.js, MIT, see LICENSE beside it) and mounts a figure into every
// element that carries data-figure="phone|hub|plot|terrain|vault". Empty states are rebuilt by the page's own
// code, so a MutationObserver mounts new elements and destroys the ones that left the page.
// Browsers do not load ES modules from file://, so a double-clicked copy shows the words only; a hosted copy
// shows the figures. Nothing here touches the page's data or behaviour.
(function () {
  'use strict';
  if (location.protocol === 'file:') return;
  import('./vendor/hairline/index.js').then(function (lib) {
    var mounted = new Map();
    function theme() { return document.documentElement.dataset.theme === 'light' ? 'light' : 'dark'; }
    function mount(el) {
      if (mounted.has(el)) return;
      var make = lib[el.dataset.figure];
      if (typeof make !== 'function') return;
      var opts = { play: true, intensity: 0.5, theme: theme() };
      if (el.dataset.label) opts.label = el.dataset.label;
      mounted.set(el, make(el, opts));
    }
    function scan(root) {
      if (root.nodeType !== 1) return;
      if (root.matches('[data-figure]')) mount(root);
      root.querySelectorAll('[data-figure]').forEach(mount);
    }
    function sweep() {
      mounted.forEach(function (fig, el) {
        if (!el.isConnected) { try { fig.destroy(); } catch (_) {} mounted.delete(el); }
      });
    }
    new MutationObserver(function (list) {
      list.forEach(function (m) { m.addedNodes.forEach(scan); });
      sweep();
    }).observe(document.body, { childList: true, subtree: true });
    scan(document.body);
    document.addEventListener('synapse-theme', function () {
      mounted.forEach(function (fig) { try { fig.update({ theme: theme() }); } catch (_) {} });
    });
  }).catch(function () { /* the words are enough */ });
})();
