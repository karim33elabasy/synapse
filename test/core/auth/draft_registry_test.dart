import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';

void main() {
  test('only forms that hold typed text count as drafts', () {
    final DraftRegistry r = DraftRegistry();
    bool typed = false;
    final DraftHandle h = DraftHandle(hasContent: () => typed, discard: () {});
    r.add(h);
    expect(r.hasDrafts, isFalse);
    typed = true;
    expect(r.hasDrafts, isTrue);
    r.remove(h);
    expect(r.hasDrafts, isFalse);
  });

  test('discardAll closes every open form once and forgets them', () {
    final DraftRegistry r = DraftRegistry();
    final List<String> closed = <String>[];
    r.add(DraftHandle(hasContent: () => true, discard: () => closed.add('a')));
    r.add(DraftHandle(hasContent: () => false, discard: () => closed.add('b')));
    r.discardAll();
    expect(closed, <String>['a', 'b']);
    expect(r.hasDrafts, isFalse);
    r.discardAll();
    expect(closed, hasLength(2));
  });

  test('adding the same handle twice registers it once', () {
    final DraftRegistry r = DraftRegistry();
    int closed = 0;
    final DraftHandle h = DraftHandle(hasContent: () => true, discard: () => closed++);
    r.add(h);
    r.add(h);
    r.discardAll();
    expect(closed, 1);
  });
}
