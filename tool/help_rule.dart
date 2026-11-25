// "Daily screens have help" (specs/013 US5, FR-019, FR-022), used by tool/check_ui_rules.dart.
//
// On the daily screens every AppTextField and AppPageHeader passes `help:`, and every primary
// AppButton whose onPressed can be null (a `?` or `null` in it) passes `disabledReason:`.

/// The daily screens: whole folders end with '/', single files are named in full.
const List<String> helpRulePaths = <String>[
  'lib/features/desk/presentation/',
  'lib/features/patients/presentation/widgets/register_patient_sheet.dart',
  'lib/features/patients/presentation/widgets/patient_header.dart',
  'lib/features/booking/presentation/',
  'lib/features/queue/presentation/',
  'lib/features/visits/presentation/',
  'lib/features/billing/presentation/record_visit_sheet.dart',
  'lib/features/billing/presentation/widgets/money_dialogs.dart',
  'lib/features/expenses/presentation/expense_form_sheet.dart',
  'lib/features/expenses/presentation/widgets/expense_form_fields.dart',
  'lib/features/cash/presentation/',
  'lib/features/expenses/presentation/quick_expense_sheet.dart',
  'lib/features/doctor_pay/presentation/',
  'lib/features/reports/presentation/',
  'lib/features/inbox/presentation/',
  // Spec 016: tags and temperature settings, Settings > Messages, the patient profile's new
  // sections and dialogs (came from, journeys, lead match/link, reach, messages).
  'lib/features/tags/presentation/',
  'lib/features/settings/presentation/messages_settings_screen.dart',
  'lib/features/patients/presentation/widgets/came_from_section.dart',
  'lib/features/patients/presentation/widgets/journeys_section.dart',
  'lib/features/patients/presentation/widgets/lead_match_panel.dart',
  'lib/features/patients/presentation/widgets/link_lead_dialog.dart',
  'lib/features/patients/presentation/widgets/patient_reach.dart',
  'lib/features/patients/presentation/widgets/patient_messages_section.dart',
  // Spec 017: Automation (messages, flows, rules) and the Inbox's template send.
  'lib/features/automation/presentation/',
  // Spec 017 outside Automation: Settings > Messaging rules (quiet hours, limits, test numbers, stop all), the
  // patient profile's flows section and chips, and the timeline's engine lines.
  'lib/features/settings/presentation/messaging_rules_screen.dart',
  'lib/features/settings/presentation/widgets/messaging_rules_form.dart',
  'lib/features/patients/presentation/widgets/patient_flows_section.dart',
  'lib/features/patients/presentation/widgets/person_flow_chips.dart',
  'lib/features/patients/presentation/widgets/patient_timeline.dart',
  // Spec 018: Reports > From ad to cash and Settings > Ads (every figure heading has its explanation).
  'lib/features/ad_cash/presentation/',
  'lib/features/settings/presentation/ads_settings_screen.dart',
  'lib/features/settings/presentation/widgets/ads_settings_view.dart',
  // Spec 019: the Growth screens (earned you, dashboard, funnel with the lost-reason list, flows and messages,
  // alerts, suggestions, weekly reports); the lost-reason picker of the journey dialog and the flow's report group
  // are in folders already listed (patients' journeys_section, automation/).
  'lib/features/growth/presentation/',
];

/// True when [path] (with '/' separators) is one of the daily screens.
bool isDailyScreen(String path) {
  final String p = path.replaceAll(r'\', '/');
  return helpRulePaths.any((String r) => r.endsWith('/') ? p.contains(r) : p.endsWith(r));
}

final RegExp _call = RegExp(r'(?<![\w.$])(AppTextField|AppPageHeader|AppButton)\(');

/// Returns "path:line: rule" for every widget on a daily screen that misses its help.
List<String> checkHelp(String path, String source) {
  final List<String> found = <String>[];
  for (final RegExpMatch m in _call.allMatches(source)) {
    if (_inComment(source, m.start)) {
      continue;
    }
    final List<String>? args = _arguments(source, m.end);
    if (args == null) {
      continue;
    }
    final Map<String, String> named = <String, String>{};
    for (final String a in args) {
      final RegExpMatch? n = RegExp(r'^\s*(\w+)\s*:([\s\S]*)$').firstMatch(a);
      if (n != null) {
        named[n.group(1)!] = n.group(2)!.trim();
      }
    }
    final int line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
    final String widget = m.group(1)!;
    if (widget == 'AppButton') {
      final String variant = named['variant'] ?? 'AppButtonVariant.primary';
      final String onPressed = named['onPressed'] ?? '';
      final bool nullable = onPressed.contains('?') || RegExp(r'\bnull\b').hasMatch(onPressed);
      if (variant == 'AppButtonVariant.primary' &&
          nullable &&
          !named.containsKey('disabledReason')) {
        found.add('$path:$line: primary AppButton that can be disabled without disabledReason:');
      }
    } else if (!named.containsKey('help')) {
      found.add('$path:$line: $widget without help:');
    }
  }
  return found;
}

/// The line holding [at] starts with `//` (a doc or plain comment).
bool _inComment(String s, int at) {
  final int start = s.lastIndexOf('\n', at) + 1;
  return s.substring(start, at).trimLeft().startsWith('//');
}

/// The top-level arguments of the call whose '(' ends just before [from], or null when the
/// parentheses do not close.
List<String>? _arguments(String s, int from) {
  final List<String> args = <String>[];
  final StringBuffer cur = StringBuffer();
  int depth = 1;
  int i = from;
  while (i < s.length) {
    final String ch = s[i];
    if (ch == '/' && i + 1 < s.length && s[i + 1] == '/') {
      final int end = s.indexOf('\n', i);
      i = end < 0 ? s.length : end;
      continue;
    }
    if (ch == "'" || ch == '"') {
      final int end = _stringEnd(s, i);
      cur.write(s.substring(i, end));
      i = end;
      continue;
    }
    if (ch == '(' || ch == '[' || ch == '{') {
      depth++;
    } else if (ch == ')' || ch == ']' || ch == '}') {
      depth--;
      if (depth == 0) {
        if (cur.toString().trim().isNotEmpty) {
          args.add(cur.toString());
        }
        return args;
      }
    } else if (ch == ',' && depth == 1) {
      args.add(cur.toString());
      cur.clear();
      i++;
      continue;
    }
    cur.write(ch);
    i++;
  }
  return null;
}

/// The index just after the string literal that starts at [start] (single-line, with escapes).
int _stringEnd(String s, int start) {
  final String q = s[start];
  final bool triple = s.startsWith(q * 3, start);
  if (triple) {
    final int end = s.indexOf(q * 3, start + 3);
    return end < 0 ? s.length : end + 3;
  }
  int i = start + 1;
  while (i < s.length && s[i] != q && s[i] != '\n') {
    i += s[i] == r'\' ? 2 : 1;
  }
  return i + 1;
}
