import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_engine.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';
import 'package:synapse/features/guide/presentation/settings/guide_samples.dart';

/// What the Patient arrived card looks like for this clinic: built by the engine from a pretend
/// patient and the settings being edited (FR-025).
class GuidePreviewCard extends StatelessWidget {
  const GuidePreviewCard({required this.defs, required this.settings, super.key});

  static const String flowKey = 'patient_arrived';

  final FlowDefs defs;
  final GuideSettings settings;

  GuideCard? _card(Map<String, String> v) {
    final FlowDef? flow = defs.byKey(flowKey);
    if (flow == null) {
      return null;
    }
    final DateTime at = DateTime(2026, 1, 1, 10);
    final GuideFacts facts = GuideFacts(
      now: at,
      money: (int _) => v['amount']!,
      today: TodayData(
        nowMinutes: 10 * 60,
        tickets: <TodayTicket>[
          TodayTicket(
            id: 'preview',
            appointmentId: null,
            contactId: 'preview_contact',
            patientName: v['patient']!,
            doctorId: 'preview_doctor',
            doctorName: v['doctor']!,
            ticketNo: v['ticket_no']!,
            status: 'waiting',
            arrivedAt: at,
            doneAt: null,
            hasVisit: false,
            owedMinor: 30000,
            nextBooked: false,
          ),
        ],
      ),
      needsCompletion: const <String>{'preview_contact'},
      settings: settings,
      access: const GuideAccess(all: true),
    );
    // Only this flow is built, so no other card can stand in for it.
    final FlowDefs only = FlowDefs(version: defs.version, flows: <FlowDef>[flow]);
    for (final GuideCard c in GuideEngine.build(only, facts)) {
      if (c.flow == flowKey) {
        return c;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final GuideCard? card = _card(GuideSamples.values());
    return AppSection(
      key: const ValueKey<String>('guide_preview'),
      title: GuideStrings.settingsPreview.tr(),
      description: GuideStrings.settingsPreviewDesc.tr(),
      icon: AppIcons.eye,
      child: card == null
          ? AppDescription(GuideStrings.settingsPreviewNone.tr())
          : Container(
              padding: const EdgeInsetsDirectional.all(AppSizes.s16),
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppSizes.rSm),
                border: Border.all(color: c.borderControl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Text(
                    trCounted(card.titleKey, card.titleArgs),
                    style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                  for (int i = 0; i < card.steps.length; i++)
                    Row(
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        Text(
                          (i + 1).toString(),
                          style: context.type.body.copyWith(color: c.textMuted),
                        ),
                        Expanded(
                          child: Text(
                            trCounted(card.steps[i].textKey, card.steps[i].args),
                            style: context.type.body.copyWith(color: c.textPrimary),
                          ),
                        ),
                        if (card.steps[i].required)
                          Icon(AppIcons.lock, size: 14, color: c.textMuted),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}
