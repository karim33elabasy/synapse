/// A release version of three whole numbers (`2.3.0`), compared as numbers (`2.10.0` > `2.9.9`).
/// Anything else counts as `0.0.0`, the twin of `public._semver_cmp` (migration 20270512010000).
abstract final class AppSemver {
  static final RegExp _shape = RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,6}$');

  static bool isValid(String? v) => v != null && _shape.hasMatch(v.trim());

  /// -1, 0 or 1.
  static int compare(String? a, String? b) {
    final List<int> x = _parts(a);
    final List<int> y = _parts(b);
    for (int i = 0; i < 3; i++) {
      if (x[i] != y[i]) {
        return x[i] < y[i] ? -1 : 1;
      }
    }
    return 0;
  }

  static bool isBelow(String? a, String? b) => compare(a, b) < 0;

  static List<int> _parts(String? v) {
    if (!isValid(v)) {
      return const <int>[0, 0, 0];
    }
    return v!.trim().split('.').map(int.parse).toList();
  }
}
