// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/core/iso.ts and
// src/slab.ts). The licence text is bundled as assets/licenses/hairline-LICENSE.txt.

import 'dart:math' as math;
import 'dart:ui' show Offset;

/// A point on the outline of a footprint: position (u, v) and the outward normal (nu, nv).
class HlRing {
  const HlRing(this.u, this.v, this.nu, this.nv);

  final double u;
  final double v;
  final double nu;
  final double nv;

  HlRing shifted(double du, double dv) => HlRing(u + du, v + dv, nu, nv);
}

/// One straight-line piece of a drawing: `M … L … [Z]`.
class HlSub {
  const HlSub(this.pts, {this.closed = false});

  final List<Offset> pts;
  final bool closed;
}

/// The geometry of one `path` element: a list of `M … L … [Z]` pieces, every point rounded to
/// two decimals as the original rounds the numbers of its `d` attribute.
class HlPath {
  const HlPath(this.subs);

  static const HlPath empty = HlPath(<HlSub>[]);

  final List<HlSub> subs;

  bool get isEmpty => subs.isEmpty;

  HlPath operator +(HlPath other) => HlPath(<HlSub>[...subs, ...other.subs]);
}

/// The silhouette of a solid and the crease drawn on its lit face.
class HlShape {
  const HlShape(this.sil, this.crease);

  final HlPath sil;
  final HlPath crease;
}

double clampD(double v, double a, double b) => math.max(a, math.min(b, v));

double lerpD(double a, double b, double t) => a + (b - a) * t;

double rad(double d) => d * math.pi / 180;

/// JavaScript's `Math.round(n * 100) / 100`.
double r2(double n) => (n * 100 + 0.5).floorToDouble() / 100;

Offset _r(Offset p) => Offset(r2(p.dx), r2(p.dy));

/// A closed polygon (`M … L … Z`).
HlPath poly(List<Offset> pts) => HlPath(<HlSub>[HlSub(pts.map(_r).toList(), closed: true)]);

/// A single segment.
HlPath seg(Offset a, Offset b) => HlPath(<HlSub>[
  HlSub(<Offset>[_r(a), _r(b)]),
]);

/// An open polyline; fewer than two points draw nothing.
HlPath open(List<Offset> pts) =>
    pts.length < 2 ? HlPath.empty : HlPath(<HlSub>[HlSub(pts.map(_r).toList())]);

/// The isometric camera: azimuth, the squash `k` of the ground plane, a scale and an origin.
class HairlineCamera {
  HairlineCamera(double azDeg, this.k, this.s) : az = rad(azDeg);

  final double az;
  final double k;
  final double s;
  double ox = 0;
  double oy = 0;

  Offset project(double x, double y, double z) {
    final double c = math.cos(az);
    final double sn = math.sin(az);
    final double zf = math.sqrt(1 - k * k);
    final double bx = x * c - y * sn;
    final double by = x * sn + y * c;
    return Offset(ox + s * bx, oy + s * (by * k - z * zf));
  }

  /// The ground point (x, y) that projects to the screen point at height [z].
  (double, double) unproject(double sx, double sy, double z) {
    final double c = math.cos(az);
    final double sn = math.sin(az);
    final double zf = math.sqrt(1 - k * k);
    final double bx = (sx - ox) / s;
    final double by = ((sy - oy) / s + z * zf) / k;
    return (bx * c + by * sn, -bx * sn + by * c);
  }

  /// Centres the projected [pts] (x, y, z) on the screen point ([cx], [cy]).
  void fit(List<List<double>> pts, double cx, double cy) {
    ox = 0;
    oy = 0;
    double a = 1e9;
    double b = -1e9;
    double c = 1e9;
    double d = -1e9;
    for (final List<double> p in pts) {
      final Offset q = project(p[0], p[1], p[2]);
      a = math.min(a, q.dx);
      b = math.max(b, q.dx);
      c = math.min(c, q.dy);
      d = math.max(d, q.dy);
    }
    ox = cx - (a + b) / 2;
    oy = cy - (c + d) / 2;
  }
}

/// A rounded rectangle as a ring of [n] steps per corner.
List<HlRing> rrect(double u0, double v0, double u1, double v1, double r, [int n = 4]) {
  final double rr = math.max(0, math.min(r, math.min((u1 - u0) / 2, (v1 - v0) / 2)));
  final List<HlRing> out = <HlRing>[];
  final List<(double, double, double)> corners = <(double, double, double)>[
    (u1 - rr, v1 - rr, 0),
    (u0 + rr, v1 - rr, 90),
    (u0 + rr, v0 + rr, 180),
    (u1 - rr, v0 + rr, 270),
  ];
  for (final (double cu, double cv, double a0) in corners) {
    for (int k = 0; k <= n; k++) {
      final double a = rad(a0 + 90 * k / n);
      final double ca = math.cos(a);
      final double sa = math.sin(a);
      out.add(HlRing(cu + rr * ca, cv + rr * sa, ca, sa));
    }
  }
  return out;
}

/// A circle of radius [r9] as a ring of [n] points.
List<HlRing> circ(double r9, [int n = 96]) {
  final List<HlRing> out = <HlRing>[];
  for (int k = 0; k < n; k++) {
    final double a = k / n * math.pi * 2;
    final double ca = math.cos(a);
    final double sa = math.sin(a);
    out.add(HlRing(r9 * ca, r9 * sa, ca, sa));
  }
  return out;
}

/// The convex hull of [input] (monotone chain), counter-clockwise from the leftmost point.
List<Offset> hull(List<Offset> input) {
  final List<Offset> pts = List<Offset>.of(input)
    ..sort((Offset a, Offset b) {
      final double dx = a.dx - b.dx;
      return dx != 0 ? dx.sign.toInt() : (a.dy - b.dy).sign.toInt();
    });
  double x(Offset o, Offset a, Offset b) =>
      (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
  final List<Offset> lo = <Offset>[];
  final List<Offset> up = <Offset>[];
  for (final Offset p in pts) {
    while (lo.length > 1 && x(lo[lo.length - 2], lo[lo.length - 1], p) <= 0) {
      lo.removeLast();
    }
    lo.add(p);
  }
  for (int i = pts.length - 1; i >= 0; i--) {
    final Offset p = pts[i];
    while (up.length > 1 && x(up[up.length - 2], up[up.length - 1], p) <= 0) {
      up.removeLast();
    }
    up.add(p);
  }
  if (lo.isNotEmpty) lo.removeLast();
  if (up.isNotEmpty) up.removeLast();
  return <Offset>[...lo, ...up];
}

typedef Projector = Offset Function(double x, double y, double z);
typedef RingTest = bool Function(HlRing q);

List<Offset> ringAt(Projector p, List<HlRing> ring, double z) =>
    ring.map((HlRing q) => p(q.u, q.v, z)).toList();

/// The part of a ring that faces the viewer.
RingTest facing(HairlineCamera c) {
  final double s = math.sin(c.az);
  final double co = math.cos(c.az);
  return (HlRing q) => q.nu * s + q.nv * co >= -1e-6;
}

/// The longest run of consecutive ring points that satisfy [keep], starting where it begins.
List<HlRing> run(List<HlRing> ring, RingTest keep) {
  final int n = ring.length;
  int s = -1;
  for (int i = 0; i < n; i++) {
    if (keep(ring[i]) && !keep(ring[(i + n - 1) % n])) {
      s = i;
      break;
    }
  }
  if (s < 0) {
    return keep(ring[0]) ? ring.toList() : <HlRing>[];
  }
  final List<HlRing> out = <HlRing>[];
  for (int k = 0; k < n && keep(ring[(s + k) % n]); k++) {
    out.add(ring[(s + k) % n]);
  }
  return out;
}

/// An extruded footprint: the hull of its two outlines and the crease on the lit face.
HlShape prism(
  Projector p,
  RingTest front,
  List<HlRing> ring,
  List<HlRing>? inner,
  double z0,
  double z1,
) {
  return HlShape(
    poly(hull(<Offset>[...ringAt(p, ring, z1), ...ringAt(p, ring, z0)])),
    inner != null ? open(ringAt(p, run(inner, front), z1)) : HlPath.empty,
  );
}

/// A slab: like [prism] but the silhouette also keeps the visible top edge.
HlShape slab3(
  Projector p,
  RingTest front,
  List<HlRing> ring,
  List<HlRing>? inner,
  double z0,
  double z1,
) {
  return HlShape(
    poly(hull(<Offset>[...ringAt(p, ring, z1), ...ringAt(p, ring, z0)])) +
        open(ringAt(p, run(ring, front), z1)),
    inner != null ? poly(ringAt(p, inner, z1)) : HlPath.empty,
  );
}

/// An outer ring and one inset by [b].
(List<HlRing>, List<HlRing>) rings(
  double x0,
  double y0,
  double x1,
  double y1,
  double r,
  double b,
) => (rrect(x0, y0, x1, y1, r), rrect(x0 + b, y0 + b, x1 - b, y1 - b, math.max(0.3, r - b)));

/// The leftmost, rightmost and lowest points of a ring on screen.
List<HlRing> extremes(Projector p, List<HlRing> ring) {
  final List<Offset> pr = ring.map((HlRing q) => p(q.u, q.v, 0)).toList();
  int a = 0;
  int b = 0;
  int c = 0;
  for (int k = 0; k < pr.length; k++) {
    if (pr[k].dx < pr[a].dx) a = k;
    if (pr[k].dx > pr[b].dx) b = k;
    if (pr[k].dy > pr[c].dy) c = k;
  }
  return <HlRing>[ring[a], ring[b], ring[c]];
}

/// Rounds the corners of a closed polygon with quadratic curves of [rs] per corner.
List<Offset> fillet(List<Offset> pts, List<double> rs, [int n = 4]) {
  final int m = pts.length;
  final List<Offset> out = <Offset>[];
  for (int i = 0; i < m; i++) {
    final Offset a = pts[(i + m - 1) % m];
    final Offset p = pts[i];
    final Offset b = pts[(i + 1) % m];
    final double la = (a - p).distance;
    final double lb = (b - p).distance;
    final double t = math.min(rs[i], math.min(la / 2, lb / 2));
    final Offset p1 = Offset(p.dx + (a.dx - p.dx) / la * t, p.dy + (a.dy - p.dy) / la * t);
    final Offset p2 = Offset(p.dx + (b.dx - p.dx) / lb * t, p.dy + (b.dy - p.dy) / lb * t);
    for (int k = 0; k <= n; k++) {
      final double s = k / n;
      final double w = 1 - s;
      out.add(
        Offset(
          w * w * p1.dx + 2 * w * s * p.dx + s * s * p2.dx,
          w * w * p1.dy + 2 * w * s * p.dy + s * s * p2.dy,
        ),
      );
    }
  }
  return out;
}

/// The reflection of a ring's front below it: the path and its vertical extent.
({HlPath d, double y0, double y1}) ghost(
  Projector p,
  RingTest front,
  List<HlRing> ring,
  double z0,
  double depth,
) {
  final List<HlRing> f = run(ring, front);
  final List<Offset> lowP = ringAt(p, f, z0 - depth);
  HlPath d = open(lowP);
  for (final HlRing q in <HlRing>[f.first, f.last]) {
    d = d + seg(p(q.u, q.v, z0), p(q.u, q.v, z0 - depth));
  }
  return (
    d: d,
    y0: ringAt(p, f, z0).map((Offset o) => o.dy).reduce(math.min),
    y1: lowP.map((Offset o) => o.dy).reduce(math.max) + 2,
  );
}

/// [ring] moved inwards by [d] (with [m] of rounding margin), as `inset` of the original.
List<HlRing> inset(HairlineCamera cam, List<HlRing> ring, double d, [double m = 1]) {
  final double c = math.cos(cam.az);
  final double s = math.sin(cam.az);
  final double k = cam.k;
  final double e = d + m;
  final List<HlRing> out = <HlRing>[];
  void put2(double x, double y, double a, double b) {
    final double nu = c * a + k * s * b;
    final double nv = k * c * b - s * a;
    final double l = math.sqrt(nu * nu + nv * nv);
    out.add(HlRing(x * c + y / k * s, y / k * c - x * s, nu / l, nv / l));
  }

  final List<List<double>> v = ring.map((HlRing q) {
    final double a = q.nu * c - q.nv * s;
    final double b = (q.nu * s + q.nv * c) / k;
    final double l = math.sqrt(a * a + b * b);
    return <double>[q.u * c - q.v * s, (q.u * s + q.v * c) * k, a / l, b / l];
  }).toList();
  final List<List<double>> w = v
      .map((List<double> q) => <double>[q[0] - e * q[2], q[1] - e * q[3], q[2], q[3]])
      .where(
        (List<double> q) =>
            v.every((List<double> o) => (q[0] - o[0]) * o[2] + (q[1] - o[1]) * o[3] < 1e-6 - e),
      )
      .toList();
  for (int i = 0; i < w.length; i++) {
    final double x = w[i][0];
    final double y = w[i][1];
    final double a = w[i][2];
    final double b = w[i][3];
    final List<double> nx = w[(i + 1) % w.length];
    final double xx = nx[0];
    final double yy = nx[1];
    final double aa = nx[2];
    final double bb = nx[3];
    final double t = math.atan2(a * bb - b * aa, a * aa + b * bb);
    put2(x + m * a, y + m * b, a, b);
    if (t.abs() < 0.1) {
      continue;
    }
    final double h = x * a + y * b;
    final double hh = xx * aa + yy * bb;
    final double dd = a * bb - b * aa;
    final double px = (h * bb - hh * b) / dd;
    final double py = (a * hh - aa * h) / dd;
    final int n = (t.abs() / 0.2).ceil();
    for (int j = 0; j <= n; j++) {
      final double r = math.atan2(b, a) + t * j / n;
      final double ca = math.cos(r);
      final double sa = math.sin(r);
      put2(px + m * ca, py + m * sa, ca, sa);
    }
  }
  return out;
}
