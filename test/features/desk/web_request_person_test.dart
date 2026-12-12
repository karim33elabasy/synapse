import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';

/// specs/030: a website request names the person the visitor typed, and carries who the phone belongs to.
void main() {
  final DateTime at = DateTime.utc(2026, 12, 9, 10);

  test('the Desk line shows the typed name, not the matched file name', () {
    final List<DoNowItem> items = webRequestItems(
      MessageDuties(
        webRequests: <WebRequestDuty>[
          WebRequestDuty(
            taskId: 't1',
            contactId: 'parent',
            name: 'أحمد علي',
            typedName: 'ليلى أحمد',
            createdAt: at,
            phone: '+201001234567',
            person: 'patient',
            fileName: 'أحمد علي',
            nameDiffers: true,
            samePhone: 2,
            repeat: 3,
            upcomingDate: '2026-12-12',
          ),
        ],
      ),
    );
    expect(items.single.label, 'ليلى أحمد');
    expect(items.single.web?.nameDiffers, isTrue);
    expect(items.single.web?.fileName, 'أحمد علي');
    expect(items.single.web?.repeat, 3);
    expect(items.single.action, DoNowAction.webRequestBook);
  });

  test('an older request without the new fields keeps the file name', () {
    final List<DoNowItem> items = webRequestItems(
      MessageDuties(
        webRequests: <WebRequestDuty>[
          WebRequestDuty(taskId: 't2', contactId: 'c', name: 'منى', createdAt: at),
        ],
      ),
    );
    expect(items.single.label, 'منى');
    expect(items.single.web?.person, isNull);
  });
}
