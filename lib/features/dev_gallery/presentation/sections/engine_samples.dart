import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_help_strings.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_coach_panel.dart';
import 'package:synapse/core/widgets/app_condition_builder.dart';
import 'package:synapse/core/widgets/app_rating_card.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/core/widgets/app_step_funnel.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_template_status_chip.dart';

/// Sample content of the specs/017 components, the "Crown after root canal" flow of the approved mock-up. Shared by
/// the gallery and the golden tests so both show the same picture. Names and numbers are made up.
abstract final class EngineSamples {
  static String t(BuildContext context, String en, String ar) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  static Widget templateStatuses() => Wrap(
    spacing: AppSizes.s8,
    runSpacing: AppSizes.s8,
    children: <Widget>[
      for (final AppTemplateStatus s in AppTemplateStatus.values)
        AppTemplateStatusChip(s, reason: s == AppTemplateStatus.rejected ? 'INVALID_FORMAT' : null),
    ],
  );

  static Widget steps(BuildContext context, {VoidCallback? onPressed}) {
    String tr(String en, String ar) => t(context, en, ar);
    final AppColors c = context.colors;
    Widget lane(String label, AppTone tone, List<Widget> children) => Container(
      margin: const EdgeInsetsDirectional.only(start: AppSizes.s24 + AppSizes.s4),
      padding: const EdgeInsetsDirectional.only(start: AppSizes.s16),
      decoration: BoxDecoration(
        border: BorderDirectional(start: BorderSide(color: c.border, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppStatusChip(label: label, tone: tone),
          ),
          ...children,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppStepCard(
          number: 1,
          kind: AppStepKind.start,
          summary: tr('Service recorded · Root canal', 'اتسجلت خدمة · حشو عصب'),
          detail: tr('From the rule "Root canal → crown"', 'من قاعدة «حشو عصب ← طربوش»'),
          onPressed: onPressed,
        ),
        AppStepCard(
          number: 2,
          kind: AppStepKind.wait,
          summary: tr('3 days, then until 10:00', '٣ أيام وبعدين لحد الساعة ١٠'),
          onPressed: onPressed,
        ),
        AppStepCard(
          number: 3,
          kind: AppStepKind.message,
          summary: tr('"Your crown appointment"', '«ميعاد الطربوش بتاعك»'),
          selected: true,
          problem: AppStepProblem.warn,
          chips: <Widget>[
            AppStatusChip(label: AutomationStrings.categoryUtility.tr(), tone: AppTone.info),
            const AppTemplateStatusChip(AppTemplateStatus.approved),
            AppStatusChip(
              label: <String>[
                AutomationStrings.methodWaAuto.tr(),
                AutomationStrings.methodWaManual.tr(),
                AutomationStrings.methodCallTask.tr(),
              ].join(tr(' → ', ' ← ')),
            ),
          ],
          onPressed: onPressed,
          onMoveUp: onPressed ?? () {},
          onMoveDown: onPressed ?? () {},
        ),
        AppStepCard(
          number: 4,
          kind: AppStepKind.branch,
          summary: tr('If replied or booked', 'لو ردّ أو حجز'),
          onPressed: onPressed,
        ),
        lane(AutomationStrings.laneYes.tr(), AppTone.success, <Widget>[
          AppStepCard(
            number: 5,
            kind: AppStepKind.end,
            summary: AutomationHelpStrings.stepEndName.tr(),
            onPressed: onPressed,
          ),
        ]),
        lane(AutomationStrings.laneNo.tr(), AppTone.neutral, <Widget>[
          AppStepCard(
            number: 6,
            kind: AppStepKind.task,
            summary: tr('Call about the crown', 'مكالمة المريض عن الطربوش'),
            detail: tr(
              'The flow waits for the outcome: booked · reached · no answer',
              'الـ flow بيستنى النتيجة: حجز · اتكلمنا · ماردش',
            ),
            onPressed: onPressed,
          ),
          AppStepCard(
            number: 7,
            kind: AppStepKind.message,
            summary: tr('"Last reminder about the crown"', '«آخر تذكير بالطربوش»'),
            problem: AppStepProblem.block,
            chips: <Widget>[
              AppStatusChip(
                label:
                    '${AutomationStrings.methodSms.tr()} · ${AutomationStrings.methodNotReady.tr()}',
              ),
            ],
            onPressed: onPressed,
          ),
        ]),
      ],
    );
  }

  static Widget conditions(BuildContext context, {bool any = false, ValueChanged<bool>? onJoin}) {
    String tr(String en, String ar) => t(context, en, ar);
    Widget select(String value) => AppSelect<String>(
      items: <String>[value],
      labelOf: (String v) => v,
      value: value,
      onChanged: (_) {},
      placeholder: value,
    );
    return AppConditionBuilder(
      any: any,
      onJoinChanged: onJoin ?? (_) {},
      onAdd: () {},
      onRemove: (_) {},
      rows: <AppConditionRow>[
        AppConditionRow(
          field: select(AutomationHelpStrings.conditionRepliedName.tr()),
          operator: select(AutomationStrings.opIs.tr()),
          value: select(AutomationStrings.laneYes.tr()),
        ),
        AppConditionRow(
          field: select(AutomationHelpStrings.conditionButtonName.tr()),
          operator: select(AutomationStrings.opIs.tr()),
          value: select(tr('Book a time', 'احجز ميعاد')),
        ),
      ],
    );
  }

  static Widget coach(BuildContext context) {
    String tr(String en, String ar) => t(context, en, ar);
    return AppCoachPanel(
      problems: <AppCoachProblem>[
        AppCoachProblem(
          text: AutomationStrings.problemMethodNotReady.tr(args: <String>['7']),
          blocks: true,
          onShow: () {},
          fixLabel: tr('Fall back to "by hand"', 'خلّي البديل «واتساب بالإيد»'),
          onFix: () {},
        ),
        AppCoachProblem(
          text: AutomationStrings.problemVariableNoFallback.tr(args: <String>['3']),
          blocks: false,
          onShow: () {},
        ),
      ],
      costs: <AppCoachCost>[
        AppCoachCost(label: tr('Step 3 · Utility', 'خطوة ٣ · خدمي'), amount: r'$0.0036'),
        AppCoachCost(label: tr('Step 6 · Call', 'خطوة ٦ · مكالمة')),
      ],
      perPerson: r'$0.0072',
      perMonth: r'≈ $0.13',
      priceTip: AutomationStrings.coachPriceTip.tr(
        args: <String>[tr('Egypt', 'مصر'), tr('1 October 2026', '١ أكتوبر ٢٠٢٦')],
      ),
      who: const AppCoachWho(last30: 18, confirmed: 14, unknown: 3, none: 1, noPermission: 3),
      explanation: AppCoachExplanation(
        title: AutomationHelpStrings.stepMessageName.tr(),
        description: AutomationHelpStrings.stepMessageDescription.tr(),
        example: AutomationHelpStrings.stepMessageExample.tr(),
        when: AutomationHelpStrings.stepMessageWhen.tr(),
      ),
    );
  }

  static Widget funnel(BuildContext context) {
    String tr(String en, String ar) => t(context, en, ar);
    return AppStepFunnel(
      steps: <AppFunnelStep>[
        AppFunnelStep(
          label: tr('3 · Message', '٣ · رسالة'),
          sent: 18,
          delivered: 17,
          read: 15,
          replied: 8,
          skipped: tr('1 do not message · 1 weekly limit', '١ ممنوع الرسايل · ١ حد الأسبوع'),
        ),
        AppFunnelStep(
          label: tr('7 · Message', '٧ · رسالة'),
          sent: 10,
          delivered: 10,
          read: 7,
          replied: 2,
        ),
      ],
    );
  }

  static Widget ratings(BuildContext context) {
    String tr(String en, String ar) => t(context, en, ar);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppRatingCard(
          grade: AppTemperature.hot,
          score: 78,
          service: tr('Implants', 'زراعة'),
          concerns: <String>[AutomationStrings.concernPrice.tr()],
          reason: tr(
            'Asked about implants and the price; replied within 10 minutes.',
            'سأل عن الزراعة والسعر، وردّ خلال ١٠ دقايق.',
          ),
          confidence: AppRatingConfidence.high,
          source: AutomationStrings.ratingSourceAi.tr(
            args: <String>[tr('today 23:10', 'النهارده ٢٣:١٠')],
          ),
          onChange: () {},
          onRateNow: () {},
        ),
        AppRatingCard(
          source: AutomationStrings.ratingSourceAutomatic.tr(),
          rateNowDisabledReason: AutomationStrings.ratingOffline.tr(),
        ),
      ],
    );
  }
}
