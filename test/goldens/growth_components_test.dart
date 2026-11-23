import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_conversation_tile.dart';
import 'package:synapse/core/widgets/app_message_bubble.dart';
import 'package:synapse/core/widgets/app_tag_chip.dart';
import 'package:synapse/core/widgets/app_tag_picker.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_three_pane.dart';
import 'package:synapse/core/widgets/app_window_chip.dart';
import 'package:synapse/features/inbox/domain/rules/window_rules.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

final DateTime _now = DateTime(2026, 11, 23, 12, 48);

WindowState _window(Duration left, {Duration? free}) => WindowRules.at(
  now: _now,
  windowEndsAt: _now.add(left),
  freeEndsAt: free == null ? null : _now.add(free),
);

Widget _tiles(Locale l, {double? width = AppSizes.inboxPane}) => SizedBox(
  width: width,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      AppConversationTile(
        name: _t(l, 'Sara Ibrahim', 'سارة إبراهيم'),
        preview: _t(l, 'How much is it? Can I pay in instalments?', 'السعر كام؟ وفي تقسيط؟'),
        time: '12:41',
        unreadCount: 2,
        temperature: AppTemperature.hot,
        window: _window(const Duration(hours: 5, minutes: 12)),
        selected: true,
        onPressed: () {},
      ),
      AppConversationTile(
        phone: '+201005550142',
        preview: _t(l, 'Hello, I would like to book', 'السلام عليكم، عايز أحجز'),
        time: '11:02',
        unreadCount: 1,
        temperature: AppTemperature.notYet,
        waitingFor: const Duration(minutes: 38),
        onPressed: () {},
      ),
      AppConversationTile(
        name: _t(l, 'Omar Sherif', 'عمر الشريف'),
        preview: _t(l, 'Fine, see you on Saturday', 'تمام، هنستناك يوم السبت'),
        ours: true,
        time: _t(l, 'Yesterday', 'امبارح'),
        temperature: AppTemperature.warm,
        window: _window(const Duration(minutes: 42)),
        onPressed: () {},
      ),
      AppConversationTile(
        name: _t(l, 'Mona Elsayed', 'منى السيد'),
        media: AppMediaKind.photo,
        time: '18/11',
        temperature: AppTemperature.cold,
        window: _window(Duration.zero),
        onPressed: () {},
      ),
    ],
  ),
);

Widget _bubbles(Locale l) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  mainAxisSize: MainAxisSize.min,
  children: <Widget>[
    AppMessageBubble(
      text: _t(
        l,
        'Good evening, I saw the implants ad. Can I know the details?',
        'مساء الخير، شفت إعلان الزراعة. ممكن أعرف التفاصيل؟',
      ),
      time: '12:20',
      ours: false,
      senderName: _t(l, 'Sara Ibrahim', 'سارة إبراهيم'),
    ),
    const SizedBox(height: AppSizes.s8),
    // Each text keeps its own direction: English inside the Arabic screen and the reverse.
    AppMessageBubble(
      text: _t(l, 'السعر كام؟', 'Is there a payment plan?'),
      time: '12:21',
      ours: false,
    ),
    const SizedBox(height: AppSizes.s16),
    AppMessageBubble(
      text: _t(
        l,
        'Hello Sara. Implants start with a check-up and an X-ray. Shall we book one this week? '
            'We have times on Saturday and Monday evening.',
        'أهلاً يا أستاذة سارة. الزراعة بتبدأ بكشف وأشعة. تحبي نحجزلك كشف الأسبوع ده؟ '
            'عندنا مواعيد السبت والاتنين بالليل.',
      ),
      time: '12:24',
      ours: true,
      status: AppMessageStatus.read,
    ),
    for (final AppMessageStatus s in <AppMessageStatus>[
      AppMessageStatus.queued,
      AppMessageStatus.sent,
      AppMessageStatus.delivered,
    ]) ...<Widget>[
      const SizedBox(height: AppSizes.s8),
      AppMessageBubble(text: _t(l, 'See you then', 'نشوفك'), time: '12:30', ours: true, status: s),
    ],
    const SizedBox(height: AppSizes.s8),
    AppMessageBubble(
      text: _t(l, 'Your appointment is tomorrow at 6', 'معادك بكرة الساعة 6'),
      time: '12:31',
      ours: true,
      byHand: true,
    ),
    const SizedBox(height: AppSizes.s8),
    AppMessageBubble(
      text: _t(l, 'I will send you the prices now', 'هبعتلك الأسعار حالاً'),
      time: '12:42',
      ours: true,
      status: AppMessageStatus.failed,
      failedReason: _t(l, 'no internet', 'النت فصل'),
      onSendAgain: () {},
    ),
  ],
);

List<AppTagOption> _options(Locale l) => <AppTagOption>[
  AppTagOption(
    id: 'instalments',
    label: _t(l, 'Interested in instalments', 'مهتمة بالتقسيط'),
    otherLabel: _t(l, 'مهتمة بالتقسيط', 'Interested in instalments'),
    group: AppTagGroup.recent,
    colorIndex: 2,
    peopleCount: 124,
  ),
  AppTagOption(
    id: 'implants',
    label: _t(l, 'Implants', 'زراعة'),
    specialty: _t(l, 'Dentistry', 'الأسنان'),
    colorIndex: 1,
    peopleCount: 58,
  ),
  AppTagOption(
    id: 'offer',
    label: _t(l, 'Instalment offer', 'عرض التقسيط'),
    colorIndex: 3,
    peopleCount: 37,
    temporaryDays: 30,
  ),
  AppTagOption(
    id: 'asked_price',
    label: _t(l, 'Asked about the price', 'سأل عن السعر'),
    group: AppTagGroup.system,
    automatic: true,
  ),
];

Widget _person(Locale l) => Padding(
  padding: const EdgeInsets.all(AppSizes.s16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSizes.s12,
    children: <Widget>[
      const AppTemperatureChip(AppTemperature.hot),
      Wrap(
        spacing: AppSizes.s4 + AppSizes.s2,
        runSpacing: AppSizes.s4 + AppSizes.s2,
        children: <Widget>[
          AppTagChip(label: _t(l, 'Implants', 'زراعة'), colorIndex: 1, onRemove: () {}),
          AppTagChip(label: _t(l, 'Came from an ad', 'جت من إعلان')),
        ],
      ),
    ],
  ),
);

Widget _thread(Locale l) => Padding(
  padding: const EdgeInsets.all(AppSizes.s16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSizes.s12,
    children: <Widget>[
      Wrap(
        spacing: AppSizes.s8,
        children: <Widget>[AppWindowChip(state: _window(const Duration(hours: 5, minutes: 12)))],
      ),
      AppMessageBubble(text: _t(l, 'How much is it?', 'السعر كام؟'), time: '12:41', ours: false),
      AppMessageBubble(
        text: _t(l, 'I will send you the prices now', 'هبعتلك الأسعار حالاً'),
        time: '12:42',
        ours: true,
        status: AppMessageStatus.delivered,
      ),
    ],
  ),
);

/// Goldens for the Inbox components (specs/016 T012) in light/dark x Arabic/English.
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    final Locale l = combo.locale;

    Future<void> shot(WidgetTester tester, Widget child, String file, Size size) async {
      await pumpTranslatedComponent(tester, child, locale: l, dark: combo.dark, size: size);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/growth_${file}_${combo.name}.png'),
      );
    }

    testWidgets('temperature chips ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final AppTemperature t in AppTemperature.values) AppTemperatureChip(t),
          ],
        ),
        'temperature',
        const Size(520, 140),
      );
    });

    testWidgets('window chips ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        SizedBox(
          width: 520,
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppWindowChip(state: _window(const Duration(hours: 5, minutes: 12))),
              AppWindowChip(
                state: _window(
                  const Duration(hours: 5, minutes: 12),
                  free: const Duration(days: 2, hours: 4),
                ),
                kind: AppWindowKind.free,
              ),
              AppWindowChip(state: _window(const Duration(minutes: 42))),
              AppWindowChip(state: _window(Duration.zero)),
              AppWindowChip(state: _window(const Duration(hours: 5, minutes: 12)), compact: true),
              AppWindowChip(state: _window(const Duration(minutes: 42)), compact: true),
              AppWindowChip(state: _window(Duration.zero), compact: true),
              AppWindowChip(
                state: _window(Duration.zero, free: const Duration(days: 2, hours: 4)),
                kind: AppWindowKind.free,
                compact: true,
              ),
            ],
          ),
        ),
        'window',
        const Size(580, 260),
      );
    });

    testWidgets('conversation tiles ${combo.name}', (WidgetTester tester) async {
      await shot(tester, _tiles(l), 'conversation_tile', const Size(400, 500));
    });

    testWidgets('message bubbles ${combo.name}', (WidgetTester tester) async {
      await shot(tester, _bubbles(l), 'message_bubble', const Size(720, 740));
    });

    testWidgets('tag chips ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        Wrap(
          spacing: AppSizes.s4 + AppSizes.s2,
          runSpacing: AppSizes.s4 + AppSizes.s2,
          children: <Widget>[
            for (int i = 0; i < 8; i++)
              AppTagChip(label: _t(l, 'Tag ${i + 1}', 'تاج ${i + 1}'), colorIndex: i),
            AppTagChip(
              label: _t(l, 'Interested in instalments', 'مهتمة بالتقسيط'),
              colorIndex: 2,
              onRemove: () {},
            ),
            AppTagChip(label: _t(l, 'Came from an ad', 'جت من إعلان')),
            AppTagChip(
              label: _t(l, 'Instalment offer', 'عرض التقسيط'),
              colorIndex: 3,
              temporary: true,
              ends: '23/12',
            ),
            AppTagAddChip(label: _t(l, 'Tag', 'تاج'), shortcut: 'Ctrl T', onPressed: () {}),
          ],
        ),
        'tag_chip',
        const Size(520, 160),
      );
    });

    testWidgets('tag picker ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        Align(
          alignment: AlignmentDirectional.topStart,
          child: AppTagPicker(
            options: _options(l),
            autofocus: false,
            onPick: (_) {},
            onCreate: (_) {},
          ),
        ),
        'tag_picker',
        const Size(420, 420),
      );
    });

    testWidgets('tag picker with a query ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        Align(
          alignment: AlignmentDirectional.topStart,
          child: AppTagPicker(
            options: _options(l),
            initialQuery: _t(l, 'Instal', 'تقس'),
            autofocus: false,
            onPick: (_) {},
            onCreate: (_) {},
          ),
        ),
        'tag_picker_query',
        const Size(420, 300),
      );
    });

    for (final (String name, double width, bool open) layout in <(String, double, bool)>[
      ('three', 1700, false),
      ('two_details', 1366, true),
      ('one', 800, false),
    ]) {
      testWidgets('three pane ${layout.$1} ${combo.name}', (WidgetTester tester) async {
        await shot(
          tester,
          AppThreePane(
            list: _tiles(l, width: null),
            thread: (BuildContext context, AppPaneLayout _) => _thread(l),
            person: _person(l),
            personOpen: layout.$3,
            onClosePerson: () {},
          ),
          'three_pane_${layout.$1}',
          Size(layout.$2, 520),
        );
      });
    }
  }
}
