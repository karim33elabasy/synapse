import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/sites/data/sites_remote.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';
import 'package:synapse/features/sites/presentation/widgets/site_problems.dart';

import '../../helpers/pump_app.dart';

void main() {
  test('an invalid_site answer keeps the Worker\'s list and detail', () {
    final String body = jsonEncode(<String, Object?>{
      'code': 'invalid_site',
      'errors': <Object?>[
        <String, Object?>{
          'path': 'pages[1].draft.sections[0].content.title.ar',
          'code': 'too_long',
        },
        <String, Object?>{'path': 'site.theme.font', 'code': 'bad_value'},
        'junk',
      ],
      'detail': 'Page 2 is too long.',
    });
    Object? thrown;
    try {
      SupabaseSitesRemote.answerForTest(422, body);
    } on Object catch (e) {
      thrown = e;
    }
    expect(thrown, isA<SitesFailure>());
    final SitesFailure f = thrown! as SitesFailure;
    expect(f.code, 'invalid_site');
    expect(f.errors, hasLength(2));
    expect(f.errors.first.path, 'pages[1].draft.sections[0].content.title.ar');
    expect(f.detail, 'Page 2 is too long.');
  });

  test('a consent_missing answer keeps each item and reads where it is', () {
    final String body = jsonEncode(<String, Object?>{
      'code': 'consent_missing',
      'items': <Object?>[
        <String, Object?>{
          'page': 'about',
          'section': 2,
          'type': 'testimonials',
          'item': 0,
          'code': 'consent_missing',
        },
        'junk',
      ],
      'detail': 'Consent is missing.',
    });
    Object? thrown;
    try {
      SupabaseSitesRemote.answerForTest(422, body);
    } on Object catch (e) {
      thrown = e;
    }
    final SitesFailure f = thrown! as SitesFailure;
    expect(f.code, 'consent_missing');
    expect(f.consent, hasLength(1));
    expect(f.consent.first.page, 'about');
    expect(f.consent.first.section, '2');
    expect(f.consent.first.type, 'testimonials');
    expect(f.consent.first.item, '0');
  });

  testWidgets('the problems read as page, section, field and why', (WidgetTester tester) async {
    await pumpTranslatedComponent(
      tester,
      Builder(
        builder: (BuildContext context) => Column(
          children: <Widget>[
            Text(describeProblemPath('pages[1].draft.sections[0].content.title.ar')),
            Text(describeProblemPath('site.theme.font')),
            Text(describeProblemCode('too_long')),
            Text(describeProblemCode('brand_new_code')),
          ],
        ),
      ),
    );
    expect(find.text('Page 2 · Section 1 · title · ar'), findsOneWidget);
    expect(find.text('Website · Design · font'), findsOneWidget);
    expect(find.text('The text is too long.'), findsOneWidget);
    expect(find.text('Not accepted (brand_new_code)'), findsOneWidget);
  });
}
