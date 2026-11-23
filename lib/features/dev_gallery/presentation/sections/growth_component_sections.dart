import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_conversation_tile.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_message_bubble.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_tag_chip.dart';
import 'package:synapse/core/widgets/app_tag_picker.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_three_pane.dart';
import 'package:synapse/core/widgets/app_window_chip.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';
import 'package:synapse/features/inbox/domain/rules/window_rules.dart';

/// The Inbox components of specs/016 in their main states. Sample people and numbers are
/// made up (555 numbers).
class GrowthComponentSections extends StatefulWidget {
  const GrowthComponentSections({super.key});

  @override
  State<GrowthComponentSections> createState() => _GrowthComponentSectionsState();
}

class _GrowthComponentSectionsState extends State<GrowthComponentSections> {
  static final DateTime _now = DateTime(2026, 11, 23, 12, 48);
  double _width = 1366;
  bool _personOpen = false;
  bool _showThread = false;
  final List<String> _tags = <String>['instalments', 'implants'];

  WindowState _window(Duration left, {Duration? free}) => WindowRules.at(
    now: _now,
    windowEndsAt: _now.add(left),
    freeEndsAt: free == null ? null : _now.add(free),
  );

  String _t(String en, String ar) => Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  List<AppTagOption> get _options => <AppTagOption>[
    AppTagOption(
      id: 'instalments',
      label: _t('Interested in instalments', 'مهتمة بالتقسيط'),
      otherLabel: _t('مهتمة بالتقسيط', 'Interested in instalments'),
      group: AppTagGroup.recent,
      colorIndex: 2,
      peopleCount: 124,
    ),
    AppTagOption(
      id: 'implants',
      label: _t('Implants', 'زراعة'),
      otherLabel: _t('زراعة', 'Implants'),
      specialty: _t('Dentistry', 'الأسنان'),
      colorIndex: 1,
      peopleCount: 58,
    ),
    AppTagOption(
      id: 'offer',
      label: _t('Instalment offer', 'عرض التقسيط'),
      otherLabel: _t('عرض التقسيط', 'Instalment offer'),
      colorIndex: 3,
      peopleCount: 37,
      temporaryDays: 30,
    ),
    AppTagOption(
      id: 'asked_price',
      label: _t('Asked about the price', 'سأل عن السعر'),
      group: AppTagGroup.system,
      automatic: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    void noop() {}
    return GallerySection(
      title: GalleryStrings.growth.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s24,
        children: <Widget>[
          GalleryExample(
            label: GalleryStrings.temperatureChip.tr(),
            child: Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final AppTemperature t in AppTemperature.values) AppTemperatureChip(t),
              ],
            ),
          ),
          GalleryExample(
            label: GalleryStrings.windowChip.tr(),
            child: Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                AppWindowChip(state: _window(const Duration(hours: 5, minutes: 12))),
                AppWindowChip(state: _window(const Duration(minutes: 42))),
                AppWindowChip(
                  state: _window(Duration.zero, free: const Duration(days: 2, hours: 4)),
                  kind: AppWindowKind.free,
                ),
                AppWindowChip(state: _window(Duration.zero)),
                AppWindowChip(state: _window(const Duration(hours: 5, minutes: 12)), compact: true),
                AppWindowChip(state: _window(const Duration(minutes: 42)), compact: true),
                AppWindowChip(state: _window(Duration.zero), compact: true),
              ],
            ),
          ),
          GalleryExample(
            label: GalleryStrings.conversationTile.tr(),
            child: SizedBox(
              width: AppSizes.inboxPane,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border.all(color: c.border),
                ),
                child: _list(noop),
              ),
            ),
          ),
          GalleryExample(
            label: GalleryStrings.messageBubble.tr(),
            child: Container(
              color: c.canvas,
              padding: const EdgeInsets.all(AppSizes.s16),
              child: _thread(noop),
            ),
          ),
          GalleryExample(
            label: GalleryStrings.tagChips.tr(),
            child: Wrap(
              spacing: AppSizes.s24,
              runSpacing: AppSizes.s16,
              crossAxisAlignment: WrapCrossAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppSizes.s4 + AppSizes.s2,
                  runSpacing: AppSizes.s4 + AppSizes.s2,
                  children: <Widget>[
                    for (final AppTagOption o in _options.where(
                      (AppTagOption o) => _tags.contains(o.id),
                    ))
                      AppTagChip(
                        label: o.label,
                        colorIndex: o.colorIndex,
                        onRemove: () => setState(() => _tags.remove(o.id)),
                      ),
                    AppTagChip(label: _t('Came from an ad', 'جت من إعلان')),
                    AppTagChip(
                      label: _t('Instalment offer', 'عرض التقسيط'),
                      colorIndex: 3,
                      temporary: true,
                      ends: TagStrings.pickerEnds.tr(args: <String>['23/12']),
                    ),
                    AppTagAddChip(
                      label: InboxStrings.termsTag.tr(),
                      shortcut: 'Ctrl T',
                      onPressed: noop,
                    ),
                  ],
                ),
                AppTagPicker(
                  options: _options,
                  autofocus: false,
                  onPick: (AppTagOption o) => setState(() {
                    if (!_tags.contains(o.id)) {
                      _tags.add(o.id);
                    }
                  }),
                  onCreate: (String _) {},
                ),
              ],
            ),
          ),
          GalleryExample(
            label: GalleryStrings.threePane.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                AppSegmented<double>(
                  value: _width,
                  segments: <AppSegment<double>>[
                    for (final double w in <double>[1700, 1366, 800])
                      AppSegment<double>(
                        value: w,
                        label: GalleryStrings.paneWidth.tr(args: <String>['${w.toInt()}']),
                      ),
                  ],
                  onChanged: (double w) => setState(() => _width = w),
                ),
                AspectRatio(
                  aspectRatio: 2.4,
                  child: FittedBox(
                    alignment: AlignmentDirectional.topStart,
                    child: Container(
                      width: _width,
                      height: _width / 2.4,
                      color: c.canvas,
                      child: AppThreePane(
                        list: SingleChildScrollView(
                          child: _list(() => setState(() => _showThread = true)),
                        ),
                        showThread: _showThread,
                        personOpen: _personOpen,
                        onClosePerson: () => setState(() => _personOpen = false),
                        thread: (BuildContext context, AppPaneLayout layout) =>
                            _paneThread(layout, noop),
                        person: _person(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(VoidCallback onOpen) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppConversationTile(
          name: _t('Sara Ibrahim', 'سارة إبراهيم'),
          preview: _t('How much is it? Can I pay in instalments?', 'السعر كام؟ وفي تقسيط؟'),
          time: '12:41',
          unreadCount: 2,
          temperature: AppTemperature.hot,
          window: _window(const Duration(hours: 5, minutes: 12)),
          selected: true,
          onPressed: onOpen,
        ),
        AppConversationTile(
          phone: '+201005550142',
          preview: _t('Hello, I would like to book', 'السلام عليكم، عايز أحجز'),
          time: '11:02',
          unreadCount: 1,
          temperature: AppTemperature.notYet,
          waitingFor: const Duration(minutes: 38),
          onPressed: onOpen,
        ),
        AppConversationTile(
          name: _t('Omar Sherif', 'عمر الشريف'),
          preview: _t('Fine, see you on Saturday', 'تمام، هنستناك يوم السبت'),
          ours: true,
          time: InboxStrings.threadYesterday.tr(),
          temperature: AppTemperature.warm,
          window: _window(Duration.zero),
          onPressed: onOpen,
        ),
        AppConversationTile(
          name: _t('Mona Elsayed', 'منى السيد'),
          media: AppMediaKind.photo,
          time: '18/11',
          temperature: AppTemperature.cold,
          onPressed: onOpen,
        ),
      ],
    );
  }

  Widget _thread(VoidCallback onSendAgain) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppMessageBubble(
          text: _t(
            'Good evening, I saw the implants ad. Can I know the details?',
            'مساء الخير، شفت إعلان الزراعة. ممكن أعرف التفاصيل؟',
          ),
          time: '12:20',
          ours: false,
          senderName: _t('Sara Ibrahim', 'سارة إبراهيم'),
        ),
        const SizedBox(height: AppSizes.s16),
        AppMessageBubble(
          text: _t(
            'Hello Sara. Implants start with a check-up and an X-ray. Shall we book one this week?',
            'أهلاً يا أستاذة سارة. الزراعة بتبدأ بكشف وأشعة. تحبي نحجزلك كشف الأسبوع ده؟',
          ),
          time: '12:24',
          ours: true,
          status: AppMessageStatus.read,
        ),
        const SizedBox(height: AppSizes.s8),
        for (final AppMessageStatus s in <AppMessageStatus>[
          AppMessageStatus.queued,
          AppMessageStatus.sent,
          AppMessageStatus.delivered,
        ]) ...<Widget>[
          AppMessageBubble(text: s.word, time: '12:30', ours: true, status: s),
          const SizedBox(height: AppSizes.s8),
        ],
        AppMessageBubble(
          text: _t('Your appointment is tomorrow at 6', 'معادك بكرة الساعة 6'),
          time: '12:31',
          ours: true,
          byHand: true,
        ),
        const SizedBox(height: AppSizes.s8),
        AppMessageBubble(
          text: _t('I will send you the prices now', 'هبعتلك الأسعار حالاً'),
          time: '12:42',
          ours: true,
          status: AppMessageStatus.failed,
          failedReason: InboxStrings.messageReasonOffline.tr(),
          onSendAgain: onSendAgain,
        ),
      ],
    );
  }

  Widget _paneThread(AppPaneLayout layout, VoidCallback noop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(AppSizes.s12),
          child: Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              if (layout == AppPaneLayout.one)
                AppButton(
                  label: InboxStrings.threadBack.tr(),
                  icon: AppIcons.back(context),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => setState(() => _showThread = false),
                ),
              Expanded(
                child: Text(
                  _t('Sara Ibrahim', 'سارة إبراهيم'),
                  style: context.type.subtitle.copyWith(color: context.colors.textPrimary),
                ),
              ),
              if (layout != AppPaneLayout.three)
                AppButton(
                  label: InboxStrings.threadDetails.tr(),
                  icon: AppIcons.details,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => setState(() => _personOpen = !_personOpen),
                ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: context.colors.canvas,
            padding: const EdgeInsets.all(AppSizes.s16),
            child: SingleChildScrollView(child: _thread(noop)),
          ),
        ),
      ],
    );
  }

  Widget _person() {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            _t('Sara Ibrahim', 'سارة إبراهيم'),
            style: context.type.subtitle.copyWith(color: context.colors.textPrimary),
          ),
          const AppTemperatureChip(AppTemperature.hot),
          Wrap(
            spacing: AppSizes.s4 + AppSizes.s2,
            runSpacing: AppSizes.s4 + AppSizes.s2,
            children: <Widget>[
              AppTagChip(label: _t('Implants', 'زراعة'), colorIndex: 1),
              AppTagChip(label: _t('Came from an ad', 'جت من إعلان')),
            ],
          ),
        ],
      ),
    );
  }
}
