import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/inbox/data/inbox_sql.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';

void main() {
  test('channel and unread filters narrow the list and count as filters', () {
    const InboxFilter f = InboxFilter(
      channels: <InboxChannel>{InboxChannel.messenger, InboxChannel.instagram},
      unreadOnly: true,
    );
    expect(f.activeCount, 2);
    final (String sql, List<Object?> args) = InboxSql.where(f, memberId: 'm');
    expect(sql, contains('i.channel IN (?, ?)'));
    expect(sql, contains('unread_count'));
    expect(args, <Object?>['messenger', 'instagram']);
    expect(f.cleared().activeCount, 0);
  });

  test('no channel and not unread-only adds nothing', () {
    final (String sql, List<Object?> args) = InboxSql.where(const InboxFilter(), memberId: 'm');
    expect(sql.contains('i.channel IN'), isFalse);
    expect(sql.contains('unread_count'), isFalse);
    expect(args, isEmpty);
  });
}
