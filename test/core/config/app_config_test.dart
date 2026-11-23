import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/config/app_config.dart';

void main() {
  test('the clinic row wins over the global row; a missing switch is on', () {
    final AppConfig c = AppConfig.fromRows(<Map<String, Object?>>[
      <String, Object?>{
        'org_id': null,
        'switches': '{"inbox": false, "tags": false}',
        'min_version': '1.0.0',
        'message_en': 'Global',
      },
      <String, Object?>{
        'org_id': 'o1',
        'switches': '{"tags": true}',
        'min_version': null,
        'message_en': null,
      },
    ]);
    expect(c.isOn(AppConfig.inbox), isFalse);
    expect(c.isOn(AppConfig.tags), isTrue);
    expect(c.isOn(AppConfig.whatsappSend), isTrue);
    expect(c.minVersion, '1.0.0');
    expect(c.message(arabic: true), 'Global');
  });

  test('versions compare by number, not text', () {
    expect(AppConfig.compareVersions('0.10.0', '0.9.9'), greaterThan(0));
    expect(AppConfig.compareVersions('1.2', '1.2.0'), 0);
    expect(AppConfig.compareVersions('1.2.3+45', '1.2.4'), lessThan(0));
    expect(const AppConfig(minVersion: '0.3.0').needsUpdate('0.2.9'), isTrue);
    expect(const AppConfig().needsUpdate('0.0.1'), isFalse);
  });

  test('a broken switches value switches nothing off', () {
    expect(
      AppConfig.fromRows(<Map<String, Object?>>[
        <String, Object?>{'org_id': null, 'switches': 'not json'},
      ]).isOn('inbox'),
      isTrue,
    );
  });
}
