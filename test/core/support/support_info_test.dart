import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/data/licence_local_datasource.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/features/support/domain/params/open_support_params.dart';
import 'package:synapse/features/support/domain/usecases/support_usecases.dart';

/// Made-up numbers, addresses and links only.
const Map<String, Object?> _full = <String, Object?>{
  'phones': <Object?>[
    <String, Object?>{'label': 'Sales', 'number': '+201001234567'},
    <String, Object?>{'label': 'Hotline', 'number': '19999'},
    <String, Object?>{'label': 'Bad', 'number': '01001234567'},
  ],
  'whatsapp': <Object?>[
    <String, Object?>{'label': 'Support', 'number': '+201112223334'},
    <String, Object?>{'label': 'Landline', 'number': '+20223456789'},
  ],
  'emails': <Object?>[
    <String, Object?>{'label': '', 'address': 'support@example.com'},
    <String, Object?>{'label': '', 'address': 'nope'},
  ],
  'availability_en': 'Sat to Thu, 9 am to 6 pm',
  'availability_ar': '',
  'message_en': '',
  'message_ar': 'إجازة يوم الجمعة',
  'social': <String, Object?>{
    'facebook': 'https://www.facebook.com/example',
    'instagram': 'https://example.com/not-instagram',
    'x': 'http://x.com/example',
    'website': 'https://example.com',
  },
};

void main() {
  group('SupportRules', () {
    test('phones: +20 mobiles and landlines, Gulf numbers, a 5-digit hotline', () {
      for (final String ok in <String>[
        '+201001234567',
        '+201512345678',
        '+20223456789',
        '+966501234567',
        '+9668001234567',
        '+971501234567',
        '+96550123456',
        '+97412345678',
        '+97317123456',
        '+96824123456',
        '19999',
        '+447700900123',
      ]) {
        expect(SupportRules.numberOk(ok, whatsapp: false), isTrue, reason: ok);
      }
      for (final String bad in <String>[
        '01001234567',
        '+20100123456',
        '+201301234567',
        '+9665012',
        '+96550123',
        '1999',
        '',
      ]) {
        expect(SupportRules.numberOk(bad, whatsapp: false), isFalse, reason: bad);
      }
    });

    test('WhatsApp: no landline in Egypt and no hotline', () {
      expect(SupportRules.numberOk('+201001234567', whatsapp: true), isTrue);
      expect(SupportRules.numberOk('+20223456789', whatsapp: true), isFalse);
      expect(SupportRules.numberOk('19999', whatsapp: true), isFalse);
    });

    test('links are https on the network host', () {
      expect(SupportRules.linkOk(SupportNetwork.youtube, 'https://youtu.be/abc'), isTrue);
      expect(SupportRules.linkOk(SupportNetwork.x, 'https://twitter.com/example'), isTrue);
      expect(SupportRules.linkOk(SupportNetwork.facebook, 'https://evilfacebook.com/x'), isFalse);
      expect(SupportRules.linkOk(SupportNetwork.website, 'http://example.com'), isFalse);
      expect(SupportRules.linkOk(SupportNetwork.website, 'https://example.com/a?b=c'), isTrue);
    });
  });

  group('SupportInfo.fromJson', () {
    test('keeps what passes the rules and drops the rest', () {
      final SupportInfo s = SupportInfo.fromJson(_full);
      expect(s.phones.map((SupportContact c) => c.value), <String>['+201001234567', '19999']);
      expect(s.whatsapp.map((SupportContact c) => c.value), <String>['+201112223334']);
      expect(s.emails.map((SupportContact c) => c.value), <String>['support@example.com']);
      expect(s.social.keys, <SupportNetwork>[SupportNetwork.facebook, SupportNetwork.website]);
      // A text in one language stands in for the other.
      expect(s.availability(arabic: true), 'Sat to Thu, 9 am to 6 pm');
      expect(s.message(arabic: false), 'إجازة يوم الجمعة');
      expect(s.isEmpty, isFalse);
    });

    test('nothing set, or not a map, is empty', () {
      expect(SupportInfo.fromJson(null).isEmpty, isTrue);
      expect(SupportInfo.fromJson('x').isEmpty, isTrue);
      expect(
        SupportInfo.fromJson(<String, Object?>{
          'phones': <Object?>[],
          'social': <String, Object?>{},
        }).isEmpty,
        isTrue,
      );
    });
  });

  group('renewal contact', () {
    const LicenceContact old = LicenceContact(
      phone: '+201000000001',
      whatsapp: '+201000000002',
      hoursEn: 'Old hours',
      hoursAr: 'مواعيد قديمة',
      methods: <PaymentMethod>[
        PaymentMethod(kind: 'instapay', labelEn: 'InstaPay', labelAr: 'إنستا باي', detail: 'x@y'),
      ],
    );

    test('without support details the old single number stays', () {
      expect(old.withSupport(SupportInfo.empty), old);
    });

    test('the first support phone, WhatsApp and hours win; the ways to pay stay', () {
      final LicenceContact c = old.withSupport(SupportInfo.fromJson(_full));
      expect(c.phone, '+201001234567');
      expect(c.whatsapp, '+201112223334');
      expect(c.hoursEn, 'Sat to Thu, 9 am to 6 pm');
      expect(c.hoursAr, 'Sat to Thu, 9 am to 6 pm');
      expect(c.methods, old.methods);
    });

    test('a mobile support phone stands in for WhatsApp; a hotline does not', () {
      final LicenceContact mobile = old.withSupport(
        const SupportInfo(
          phones: <SupportContact>[SupportContact(label: '', value: '+201551234567')],
        ),
      );
      expect(mobile.whatsapp, '+201551234567');
      final LicenceContact hotline = old.withSupport(
        const SupportInfo(
          phones: <SupportContact>[SupportContact(label: '', value: '19999')],
        ),
      );
      expect(hotline.phone, '19999');
      expect(hotline.whatsapp, old.whatsapp);
    });

    test('the synced rows: licence_contact alone, then with support_contact on top', () {
      final Map<String, Object?> licence = <String, Object?>{
        'id': 'licence_contact',
        'value': jsonEncode(<String, Object?>{
          'phone': '+201000000001',
          'whatsapp': '+201000000002',
          'hours_en': 'Old hours',
          'hours_ar': 'مواعيد قديمة',
          'methods': <Object?>[],
        }),
      };
      expect(
        LicenceLocalDatasource.contactFromRows(<Map<String, Object?>>[licence]).phone,
        '+201000000001',
      );
      final LicenceContact both = LicenceLocalDatasource.contactFromRows(<Map<String, Object?>>[
        <String, Object?>{'id': 'support_contact', 'value': jsonEncode(_full)},
        licence,
      ]);
      expect(both.phone, '+201001234567');
      expect(both.whatsapp, '+201112223334');
      // No rows at all: the built-in contact.
      expect(
        LicenceLocalDatasource.contactFromRows(<Map<String, Object?>>[]),
        LicenceContact.builtIn,
      );
    });
  });

  group('OpenSupportUsecase.linkFor', () {
    test('tel, WhatsApp Web, mailto and https only', () {
      expect(
        OpenSupportUsecase.linkFor(
          const OpenSupportParams(channel: SupportChannel.call, value: '19999'),
        ).toString(),
        'tel:19999',
      );
      final Uri wa = OpenSupportUsecase.linkFor(
        const OpenSupportParams(
          channel: SupportChannel.whatsapp,
          value: '+201112223334',
          message: 'Hi',
        ),
      )!;
      expect(wa.host, 'web.whatsapp.com');
      expect(wa.queryParameters['phone'], '201112223334');
      expect(
        OpenSupportUsecase.linkFor(
          const OpenSupportParams(channel: SupportChannel.email, value: 'support@example.com'),
        ).toString(),
        'mailto:support@example.com',
      );
      expect(
        OpenSupportUsecase.linkFor(
          const OpenSupportParams(channel: SupportChannel.link, value: 'javascript:alert(1)'),
        ),
        isNull,
      );
    });
  });
}
