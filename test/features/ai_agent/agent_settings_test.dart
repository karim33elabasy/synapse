import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/ai_agent/domain/agent_settings.dart';

void main() {
  test('defaults before the clinic saved anything', () {
    const AgentSettings s = AgentSettings.empty;
    expect(s.enabled, isFalse);
    expect(s.replyMode, 'always');
    expect(s.pauseMinutes, 60);
    expect(s.autoPause, isTrue);
    expect(s.commentsHide, isTrue);
    expect(s.bookingMode, 'needs_confirmation');
    expect(s.sharePrices, isFalse);
  });

  test('merge shows a change at once and keeps the rest', () {
    final AgentSettings s = const AgentSettings(<String, dynamic>{
      'agent_name': 'Dahab',
      'pause_minutes': 60,
    }).merge(<String, Object?>{'pause_minutes': 120});
    expect(s.agentName, 'Dahab');
    expect(s.pauseMinutes, 120);
  });

  test('durations, zones and daily ranges', () {
    expect(AgentLabels.duration(60), (hours: 1, minutes: 0));
    expect(AgentLabels.duration(90), (hours: 1, minutes: 30));
    expect(AgentLabels.zone('Africa/Cairo'), 'GMT+2');
    expect(AgentLabels.zone(null), 'GMT+2');
    expect(AgentLabels.zone('Europe/Paris'), 'Europe/Paris');
    final Map<String, List<List<String>>>? sch = AgentLabels.parseDailyRange(' 9:00 - 21:30 ');
    expect(sch?['0'], <List<String>>[
      <String>['09:00', '21:30'],
    ]);
    expect(sch?.length, 7);
    expect(AgentLabels.dailyRange(sch!), '09:00-21:30');
    expect(AgentLabels.parseDailyRange('25:00-10:00'), isNull);
    expect(AgentLabels.parseDailyRange('10:00-10:00'), isNull);
    expect(AgentLabels.parseDailyRange('morning'), isNull);
  });

  test('saved-reply variables: known filled, unknown or empty kept for the member to fix', () {
    expect(
      AgentLabels.fillVariables(
        'Hi {{name}}, {{clinic}} on {{ branch_phone }} {{x}}',
        <String, String?>{'name': 'Mona', 'clinic': 'Dahab', 'branch_phone': ''},
      ),
      'Hi Mona, Dahab on {{ branch_phone }} {{x}}',
    );
  });

  test('quota share', () {
    expect(AgentLabels.used(800, 1000), 0.8);
    expect(AgentLabels.used(1500, 1000), 1.0);
    expect(AgentLabels.used(5, null), isNull);
  });
}
