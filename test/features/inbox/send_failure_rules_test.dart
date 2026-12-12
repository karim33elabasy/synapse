import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';
import 'package:synapse/features/inbox/presentation/widgets/message_list.dart';

import '../../helpers/pump_app.dart';

MessageEntity _failed(String code, {String id = 'm1'}) => MessageEntity(
  id: id,
  conversationId: 'cv',
  ours: true,
  occurredAt: DateTime.utc(2026, 11, 28, 16),
  body: 'Your appointment is tomorrow',
  state: MessageState.failed,
  failureCode: code,
);

/// F36 / F9: a message Meta refused for a reason that cannot pass is never offered "Send again";
/// each code says its own reason.
void main() {
  test('only transient reasons can be retried', () {
    for (final String c in <String>[
      'send_failed',
      'needs_internet',
      'rate_limited',
      'meta_131056',
    ]) {
      expect(InboxSendFailure.retryable(c), isTrue, reason: c);
    }
    for (final String c in <String>[
      'window_closed',
      'meta_131047',
      'meta_131030',
      'no_whatsapp',
      'opted_out',
      'meta_131049',
      'meta_132000',
      'token_expired',
    ]) {
      expect(InboxSendFailure.retryable(c), isFalse, reason: c);
    }
  });

  test('each code names its own reason', () {
    expect(InboxSendFailure.keyOf('meta_131030'), InboxStrings.messageReasonTestNumber);
    expect(InboxSendFailure.keyOf('window_closed'), InboxStrings.messageReasonWindow);
    expect(InboxSendFailure.keyOf('meta_131047'), InboxStrings.messageReasonWindow);
    expect(InboxSendFailure.keyOf('meta_132000'), InboxStrings.messageReasonTemplateValues);
    expect(InboxSendFailure.keyOf('meta_99999'), InboxStrings.messageReasonOther);
  });

  test('Send again needs an open window and a reason that can pass', () {
    expect(InboxLabels.canSendAgain(_failed('send_failed'), windowOpen: true), isTrue);
    expect(InboxLabels.canSendAgain(_failed('send_failed'), windowOpen: false), isFalse);
    expect(InboxLabels.canSendAgain(_failed('meta_131030'), windowOpen: true), isFalse);
    expect(InboxLabels.canSendAgain(_failed('window_closed'), windowOpen: true), isFalse);
    expect(InboxLabels.offersTemplate(_failed('send_failed'), windowOpen: false), isTrue);
    expect(InboxLabels.offersTemplate(_failed('window_closed'), windowOpen: true), isTrue);
    expect(InboxLabels.offersTemplate(_failed('meta_131030'), windowOpen: true), isFalse);
  });

  testWidgets('a closed window shows the reason and Send a template, never Send again', (
    WidgetTester tester,
  ) async {
    int templates = 0;
    await pumpTranslatedComponent(
      tester,
      Scaffold(
        body: MessageList(
          messages: <MessageEntity>[
            _failed('send_failed'),
            _failed('meta_131030', id: 'm2'),
          ],
          now: DateTime.utc(2026, 12, 10),
          senderName: 'Karim',
          online: true,
          loadingEarlier: false,
          earlierDone: true,
          onLoadEarlier: () {},
          onSendAgain: (_) {},
          windowOpen: false,
          onSendTemplate: () => templates++,
          mediaBuilder: (_) => const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Send again'), findsNothing);
    expect(find.text('Send a template'), findsWidgets);
    expect(
      find.textContaining('this number cannot receive messages from a test WhatsApp number'),
      findsOneWidget,
    );
    await tester.tap(find.text('Send a template').first);
    expect(templates, 1);
  });
}
