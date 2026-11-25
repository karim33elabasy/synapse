// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/core/stage.ts and
// src/mount.ts): the drawing a figure keeps up to date, as an ordered tree of marks.

import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';

/// What a mark draws.
enum HairlineMarkKind { path, ellipse, circle }

/// Which of the four stroke colours a mark uses.
enum HairlineStroke { mid, edge, hi, lo }

abstract class HairlineNode {
  HairlineGroup? parent;

  /// Moves [other] to just after this node among its siblings (the DOM's `after`).
  void after(HairlineNode other) {
    final HairlineGroup? p = parent;
    if (p == null) return;
    other.parent?.children.remove(other);
    other.parent = p;
    p.children.insert(p.children.indexOf(this) + 1, other);
  }
}

/// A `g` element: only its position among the siblings matters (drawing is back to front).
class HairlineGroup extends HairlineNode {
  final List<HairlineNode> children = <HairlineNode>[];
}

/// A `path`, `ellipse` or `circle`: its class set decides how it is painted (the original's
/// style sheet), its geometry what is drawn.
class HairlineMark extends HairlineNode {
  HairlineMark(this._scene, this.kind, String cls) {
    setClasses(cls, init: true);
  }

  final HairlineScene _scene;
  final HairlineMarkKind kind;
  final Set<String> classes = <String>{};

  /// A path's geometry.
  HlPath d = HlPath.empty;

  /// An ellipse's or circle's centre and radii.
  double cx = 0;
  double cy = 0;
  double rx = 0;
  double ry = 0;
  double r = 0;

  HairlineStroke? _fadeFrom;
  double _fadeStart = -1e9;
  HairlineStroke _role = HairlineStroke.mid;

  /// The colour role of the stroke now (path) or the fill (dot): lo over hi over edge over mid,
  /// the order of the original's style sheet.
  HairlineStroke get role {
    if (classes.contains('dot')) {
      if (classes.contains('off')) return HairlineStroke.lo;
      if (classes.contains('m')) return HairlineStroke.edge;
      return HairlineStroke.hi;
    }
    if (classes.contains('lo')) return HairlineStroke.lo;
    if (classes.contains('hi')) return HairlineStroke.hi;
    if (classes.contains('sil')) return HairlineStroke.edge;
    return HairlineStroke.mid;
  }

  bool get isDot => classes.contains('dot');
  bool get noFill => classes.contains('nf');
  bool get dashed => classes.contains('dash');

  /// No stroke: `.dot`, or `.fo` without a stroke colour class.
  bool get noStroke =>
      isDot ||
      (classes.contains('fo') &&
          !classes.contains('sil') &&
          !classes.contains('hi') &&
          !classes.contains('lo'));

  void _noteRole() {
    final HairlineStroke now = role;
    if (now != _role) {
      _fadeFrom = _role;
      _fadeStart = _scene.timeMs();
      _role = now;
    }
  }

  void toggle(String name, bool on) {
    if (on ? classes.add(name) : classes.remove(name)) {
      _noteRole();
    }
  }

  /// Replaces the whole class attribute (`"nf hi"`).
  void setClasses(String cls, {bool init = false}) {
    classes
      ..clear()
      ..addAll(cls.split(' ').where((String s) => s.isNotEmpty));
    if (init) {
      _role = role;
    } else {
      _noteRole();
    }
  }

  /// The colour to paint with at [now] given the palette: moves from the old role's colour to
  /// the new one over 260 ms on the stroke curve (the CSS transition of the original).
  ({HairlineStroke from, HairlineStroke to, double t}) fadeAt(double now) {
    final HairlineStroke? from = _fadeFrom;
    final double p = (now - _fadeStart) / strokeFadeMs;
    if (from == null || p >= 1) {
      return (from: _role, to: _role, t: 1);
    }
    return (from: from, to: _role, t: easeStroke(clampD(p, 0, 1)));
  }

  bool fadingAt(double now) => _fadeFrom != null && now - _fadeStart < strokeFadeMs;
}

/// One solid: a group holding its silhouette and its crease.
class HlSolid {
  HlSolid(this.g, this.sil, this.cr);

  final HairlineGroup g;
  final HairlineMark sil;
  final HairlineMark cr;
}

/// The drawing of one figure and the caption its engine keeps current. Painters listen to it.
class HairlineScene extends ChangeNotifier {
  HairlineScene({required this.timeMs});

  /// The current time in milliseconds (the same clock the engines use).
  final double Function() timeMs;

  final HairlineGroup root = HairlineGroup();

  /// The figure's caption (`rest`, `dial 40 · open`, `tile 3` ...).
  String caption = 'rest';

  HairlineGroup g(HairlineGroup parent) {
    final HairlineGroup n = HairlineGroup()..parent = parent;
    parent.children.add(n);
    return n;
  }

  HairlineMark _mk(HairlineMarkKind kind, String cls, HairlineGroup parent) {
    final HairlineMark m = HairlineMark(this, kind, cls)..parent = parent;
    parent.children.add(m);
    return m;
  }

  HairlineMark path(HairlineGroup parent, {String cls = '', HlPath d = HlPath.empty}) =>
      _mk(HairlineMarkKind.path, cls, parent)..d = d;

  HairlineMark circle(HairlineGroup parent, {required double r, String cls = ''}) =>
      _mk(HairlineMarkKind.circle, cls, parent)..r = r;

  HairlineMark ellipse(
    HairlineGroup parent, {
    required double rx,
    required double ry,
    String cls = '',
  }) => _mk(HairlineMarkKind.ellipse, cls, parent)
    ..rx = rx
    ..ry = ry;

  HlSolid solid(HairlineGroup parent) {
    final HairlineGroup grp = g(parent);
    return HlSolid(grp, path(grp, cls: 'sil'), path(grp, cls: 'nf lo'));
  }

  void put(HlSolid el, HlShape s) {
    el.sil.d = s.sil;
    el.cr.d = s.crease;
  }

  HairlineMark flatDot(HairlineGroup parent, HairlineCamera cam, double r, String cls) =>
      ellipse(parent, rx: r2(r * cam.s), ry: r2(r * cam.s * cam.k), cls: cls);

  void place(HairlineMark el, Offset q) {
    el
      ..cx = r2(q.dx)
      ..cy = r2(q.dy);
  }

  /// Every drawn mark, back to front.
  List<HairlineMark> marks() {
    final List<HairlineMark> out = <HairlineMark>[];
    void walk(HairlineGroup g) {
      for (final HairlineNode n in g.children) {
        if (n is HairlineMark) {
          out.add(n);
        } else if (n is HairlineGroup) {
          walk(n);
        }
      }
    }

    walk(root);
    return out;
  }

  bool fading(double now) => marks().any((HairlineMark m) => m.fadingAt(now));

  /// Tells the painter the drawing changed.
  void changed() => notifyListeners();
}
