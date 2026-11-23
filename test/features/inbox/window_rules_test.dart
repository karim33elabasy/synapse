import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/inbox/domain/rules/window_rules.dart';

void main() {
  final DateTime now = DateTime.utc(2026, 11, 23, 12);

  test('open, closing soon, closed', () {
    expect(
      WindowRules.at(
        now: now,
        windowEndsAt: now.add(const Duration(hours: 5)),
        freeEndsAt: null,
      ).tone,
      ReplyWindowTone.open,
    );
    expect(
      WindowRules.at(
        now: now,
        windowEndsAt: now.add(const Duration(minutes: 59)),
        freeEndsAt: null,
      ).tone,
      ReplyWindowTone.closingSoon,
    );
    final WindowState closed = WindowRules.at(now: now, windowEndsAt: now, freeEndsAt: null);
    expect(closed.tone, ReplyWindowTone.closed);
    expect(closed.canReply, isFalse);
    expect(
      WindowRules.at(now: now, windowEndsAt: null, freeEndsAt: null).tone,
      ReplyWindowTone.closed,
    );
  });

  test('the free window shows only while it lasts', () {
    expect(
      WindowRules.at(
        now: now,
        windowEndsAt: null,
        freeEndsAt: now.add(const Duration(days: 2, hours: 4)),
      ).freeLeft,
      const Duration(days: 2, hours: 4),
    );
    expect(WindowRules.at(now: now, windowEndsAt: null, freeEndsAt: now).freeLeft, isNull);
  });

  test('parts round down to whole minutes', () {
    expect(WindowRules.parts(const Duration(hours: 5, minutes: 12, seconds: 59)), (0, 5, 12));
    expect(WindowRules.parts(const Duration(days: 2, hours: 4)), (2, 4, 0));
    expect(WindowRules.parts(const Duration(seconds: -5)), (0, 0, 0));
  });
}
