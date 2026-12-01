import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/sites/data/sites_repo_impl.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';

void main() {
  test(
    'site_get numbers carry form opens, this month and the cap; templates their descriptions',
    () {
      final SiteOverview o = SitesRepoImpl.parseOverview(
        <String, dynamic>{
          'site': <String, dynamic>{
            'subdomain': 'elmagd',
            'url': 'https://elmagd.bondxtech.com',
            'state': 'live',
          },
          'numbers': <String, dynamic>{
            'visits': 40,
            'form_opens': 12,
            'submissions': 5,
            'leads': 3,
            'month_submissions': 240,
            'cap': 300,
          },
        },
        <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'general',
            'name': <String, dynamic>{'en': 'General clinic'},
            'kind': 'clinic',
            'description': <String, dynamic>{'en': 'Home and a form.', 'ar': ''},
          },
          <String, dynamic>{'key': 'dental', 'name': <String, dynamic>{}, 'kind': 'clinic'},
        ],
      );
      final SiteNumbers n = o.site!.numbers;
      expect(
        <Object?>[n.formOpens, n.monthRequests, n.cap, n.capShare],
        <Object?>[12, 240, 300, 0.8],
      );
      expect(o.templates.first.descriptionIn('en'), 'Home and a form.');
      expect(
        o.templates.first.descriptionIn('ar'),
        isNull,
        reason: 'an empty line falls back to the app',
      );
      expect(
        o.templates.last.descriptionIn('en'),
        isNull,
        reason: 'no description before 20270305100810',
      );
      expect(const SiteNumbers(monthRequests: 4).capShare, isNull, reason: 'no cap');
    },
  );
}
