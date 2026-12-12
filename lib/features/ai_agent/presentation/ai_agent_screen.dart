import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ai_agent/domain/agent_settings.dart';
import 'package:synapse/features/ai_agent/presentation/ai_agent_cubit.dart';

enum _Tab { settings, knowledge, test, usage }

/// The translation of one value of a group (`ai_agent.<group>.<value>`).
String _group(String group, Object? value) => 'ai_agent.$group.$value'.tr();

/// Settings › AI agent (specs/028 US3): one row per setting with its current value and what it does
/// (the owner's reference layout), the knowledge base, a test chat and the month's usage.
class AiAgentScreen extends StatefulWidget {
  const AiAgentScreen({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  State<AiAgentScreen> createState() => _AiAgentScreenState();
}

class _AiAgentScreenState extends State<AiAgentScreen> {
  _Tab _tab = _Tab.settings;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AiAgentCubit, AiAgentState>(
      listenWhen: (AiAgentState a, AiAgentState b) => a.saved != b.saved,
      listener: (BuildContext context, AiAgentState s) =>
          AppToast.show(context, message: AiAgentStrings.saved.tr()),
      builder: (BuildContext context, AiAgentState s) {
        final AppColors c = context.colors;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('ai_agent_back'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: widget.onBack,
              ),
              title: AiAgentStrings.title.tr(),
              help: AiAgentStrings.titleHelp.tr(),
            ),
            AppTabs<_Tab>(
              tabs: <AppTab<_Tab>>[
                AppTab<_Tab>(value: _Tab.settings, label: AiAgentStrings.tabSettings.tr()),
                AppTab<_Tab>(value: _Tab.knowledge, label: AiAgentStrings.tabKnowledge.tr()),
                AppTab<_Tab>(value: _Tab.test, label: AiAgentStrings.tabTest.tr()),
                AppTab<_Tab>(value: _Tab.usage, label: AiAgentStrings.tabUsage.tr()),
              ],
              value: _tab,
              onChanged: (_Tab t) => setState(() => _tab = t),
            ),
            if (s.error != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
                child: AppBanner(
                  key: const ValueKey<String>('ai_agent_error'),
                  message: s.error!.tr(),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                  action: AppButton(
                    label: CommonStrings.close.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: context.read<AiAgentCubit>().dismissError,
                  ),
                ),
              ),
            Expanded(
              child: s.loading
                  ? const AppSkeleton()
                  : switch (_tab) {
                      _Tab.settings => _SettingsTab(s: s),
                      _Tab.knowledge => _KnowledgeTab(s: s),
                      _Tab.test => _TestTab(s: s),
                      _Tab.usage => _UsageTab(s: s),
                    },
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────────────────────────
// Settings
// ─────────────────────────────────────────────────────────────────────────────────────────────────

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({required this.s});

  final AiAgentState s;

  String _duration(int minutes) {
    final ({int hours, int minutes}) d = AgentLabels.duration(minutes);
    if (d.hours == 0) {
      return AiAgentStrings.minutesShort.tr(args: <String>['${d.minutes}']);
    }
    if (d.minutes == 0) {
      return AiAgentStrings.hoursShort.tr(args: <String>['${d.hours}']);
    }
    return '${AiAgentStrings.hoursShort.tr(args: <String>['${d.hours}'])} '
        '${AiAgentStrings.minutesShort.tr(args: <String>['${d.minutes}'])}';
  }

  @override
  Widget build(BuildContext context) {
    final AiAgentCubit cubit = context.read<AiAgentCubit>();
    final AgentSettings a = s.settings;
    final bool can = cubit.canEdit;
    String onOff(bool v) => (v ? AiAgentStrings.on : AiAgentStrings.off).tr();
    final String? range = AgentLabels.dailyRange(a.schedule);
    final String hours = switch (a.replyMode) {
      'schedule' => AiAgentStrings.hoursInside.tr(args: <String>[range ?? '-']),
      'outside_hours' => AiAgentStrings.hoursOutside.tr(args: <String>[range ?? '-']),
      _ => AiAgentStrings.hours247.tr(),
    };
    return ListView(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s16, bottom: AppSizes.s24),
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                AppCard(
                  child: AppCheckbox(
                    key: const ValueKey<String>('ai_agent_enabled'),
                    value: a.enabled,
                    label: AiAgentStrings.enabled.tr(),
                    description: AiAgentStrings.enabledDesc.tr(),
                    onChanged: can
                        ? (bool? v) => cubit.save(<String, Object?>{'enabled': v ?? false})
                        : null,
                  ),
                ),
                AppSection(
                  title: AiAgentStrings.sectionAgent.tr(),
                  icon: AppIcons.settings,
                  child: Column(
                    children: <Widget>[
                      _Row(
                        k: 'name',
                        title: AiAgentStrings.name.tr(),
                        value: a.agentName.isEmpty ? '-' : a.agentName,
                        description: AiAgentStrings.nameDesc.tr(),
                        onTap: can
                            ? () async {
                                final String? v = await _editText(
                                  context,
                                  AiAgentStrings.name.tr(),
                                  a.agentName,
                                  maxLength: 40,
                                );
                                if (v != null && v.trim().isNotEmpty) {
                                  await cubit.save(<String, Object?>{'agent_name': v.trim()});
                                }
                              }
                            : null,
                      ),
                      _Row(
                        k: 'timezone',
                        title: AiAgentStrings.timezone.tr(),
                        value: AgentLabels.zone(a.timezone),
                        description: AiAgentStrings.timezoneDesc.tr(),
                        onTap: can
                            ? () async {
                                final String? v = await _pick<String>(
                                  context,
                                  AiAgentStrings.timezone.tr(),
                                  AgentLabels.zones,
                                  (String z) => '${AgentLabels.zone(z)} · $z',
                                  a.timezone ?? 'Africa/Cairo',
                                );
                                if (v != null) {
                                  await cubit.save(<String, Object?>{'timezone': v});
                                }
                              }
                            : null,
                      ),
                      _Row(
                        k: 'hours',
                        title: AiAgentStrings.replyHours.tr(),
                        value: hours,
                        description: AiAgentStrings.replyHoursDesc.tr(),
                        onTap: can ? () => _editHours(context, cubit, a) : null,
                      ),
                      _Row(
                        k: 'followup',
                        title: AiAgentStrings.followup.tr(),
                        value: a.followupEnabled
                            ? AiAgentStrings.followupValue.tr(
                                args: <String>[_duration(a.followupDelayMin), '${a.followupMax}'],
                              )
                            : onOff(false),
                        description: AiAgentStrings.followupDesc.tr(),
                        onTap: can ? () => _editFollowup(context, cubit, a) : null,
                      ),
                      _Row(
                        k: 'followup_template',
                        title: AiAgentStrings.followupTemplate.tr(),
                        value: a.followupTemplateId == null
                            ? AiAgentStrings.followupTemplateNone.tr()
                            : AiAgentStrings.on.tr(),
                        description: AiAgentStrings.followupTemplateDesc.tr(),
                        onTap: can ? () => _editFollowupTemplate(context, cubit, a) : null,
                      ),
                      _Row(
                        k: 'pause',
                        title: AiAgentStrings.pause.tr(),
                        value: _duration(a.pauseMinutes),
                        description: AiAgentStrings.pauseDesc.tr(),
                        onTap: can
                            ? () async {
                                final int? v = await _pick<int>(
                                  context,
                                  AiAgentStrings.pause.tr(),
                                  const <int>[15, 30, 60, 120, 240, 480, 1440],
                                  _duration,
                                  a.pauseMinutes,
                                );
                                if (v != null) {
                                  await cubit.save(<String, Object?>{'pause_minutes': v});
                                }
                              }
                            : null,
                      ),
                      _Toggle(
                        k: 'auto_pause',
                        title: AiAgentStrings.autoPause.tr(),
                        description: AiAgentStrings.autoPauseDesc.tr(),
                        value: a.autoPause,
                        onChanged: can
                            ? (bool v) => cubit.save(<String, Object?>{'auto_pause': v})
                            : null,
                      ),
                      _Toggle(
                        k: 'comments_hide',
                        title: AiAgentStrings.autoHide.tr(),
                        description: AiAgentStrings.autoHideDesc.tr(),
                        value: a.commentsHide,
                        onChanged: can
                            ? (bool v) => cubit.save(<String, Object?>{'comments_hide': v})
                            : null,
                      ),
                    ],
                  ),
                ),
                AppSection(
                  title: AiAgentStrings.sectionChannels.tr(),
                  icon: AppIcons.chat,
                  description: AiAgentStrings.sectionChannelsDesc.tr(),
                  child: Column(
                    children: <Widget>[
                      for (final (String key, String label, bool v) in <(String, String, bool)>[
                        ('ch_whatsapp', AiAgentStrings.chWhatsapp.tr(), a.chWhatsapp),
                        ('ch_messenger', AiAgentStrings.chMessenger.tr(), a.chMessenger),
                        ('ch_instagram', AiAgentStrings.chInstagram.tr(), a.chInstagram),
                        ('comments_reply', AiAgentStrings.commentsReply.tr(), a.commentsReply),
                        ('comments_dm', AiAgentStrings.commentsDm.tr(), a.commentsDm),
                      ])
                        _Toggle(
                          k: key,
                          title: label,
                          value: v,
                          onChanged: can ? (bool x) => cubit.save(<String, Object?>{key: x}) : null,
                        ),
                    ],
                  ),
                ),
                AppSection(
                  title: AiAgentStrings.sectionBooking.tr(),
                  icon: AppIcons.calendar,
                  child: Column(
                    children: <Widget>[
                      _Row(
                        k: 'booking_mode',
                        title: AiAgentStrings.bookingMode.tr(),
                        value: 'ai_agent.booking.${a.bookingMode}'.tr(),
                        description: AiAgentStrings.bookingModeDesc.tr(),
                        onTap: can
                            ? () async {
                                final String? v = await _pick<String>(
                                  context,
                                  AiAgentStrings.bookingMode.tr(),
                                  const <String>['needs_confirmation', 'auto_confirm', 'off'],
                                  (String m) => 'ai_agent.booking.$m'.tr(),
                                  a.bookingMode,
                                );
                                if (v != null) {
                                  await cubit.save(<String, Object?>{'booking_mode': v});
                                }
                              }
                            : null,
                      ),
                      _Toggle(
                        k: 'share_prices',
                        title: AiAgentStrings.sharePrices.tr(),
                        description: AiAgentStrings.sharePricesDesc.tr(),
                        value: a.sharePrices,
                        onChanged: can
                            ? (bool v) => cubit.save(<String, Object?>{'share_prices': v})
                            : null,
                      ),
                      _Toggle(
                        k: 'share_doctors',
                        title: AiAgentStrings.shareDoctors.tr(),
                        value: a.shareDoctors,
                        onChanged: can
                            ? (bool v) => cubit.save(<String, Object?>{'share_doctors': v})
                            : null,
                      ),
                      _Toggle(
                        k: 'share_schedules',
                        title: AiAgentStrings.shareSchedules.tr(),
                        value: a.shareSchedules,
                        onChanged: can
                            ? (bool v) => cubit.save(<String, Object?>{'share_schedules': v})
                            : null,
                      ),
                    ],
                  ),
                ),
                AppSection(
                  title: AiAgentStrings.sectionVoice.tr(),
                  icon: AppIcons.edit,
                  child: Column(
                    children: <Widget>[
                      _Row(
                        k: 'tone',
                        title: AiAgentStrings.tone.tr(),
                        value: 'ai_agent.tone_v.${a.tone}'.tr(),
                        onTap: can
                            ? () async {
                                final String? v = await _pick<String>(
                                  context,
                                  AiAgentStrings.tone.tr(),
                                  const <String>['friendly', 'formal', 'brief'],
                                  (String x) => 'ai_agent.tone_v.$x'.tr(),
                                  a.tone,
                                );
                                if (v != null) {
                                  await cubit.save(<String, Object?>{'tone': v});
                                }
                              }
                            : null,
                      ),
                      _Row(
                        k: 'dialect',
                        title: AiAgentStrings.dialect.tr(),
                        value: 'ai_agent.dialect_v.${a.dialect}'.tr(),
                        onTap: can
                            ? () async {
                                final String? v = await _pick<String>(
                                  context,
                                  AiAgentStrings.dialect.tr(),
                                  const <String>['auto', 'egyptian', 'gulf', 'msa', 'english'],
                                  (String x) => 'ai_agent.dialect_v.$x'.tr(),
                                  a.dialect,
                                );
                                if (v != null) {
                                  await cubit.save(<String, Object?>{'dialect': v});
                                }
                              }
                            : null,
                      ),
                      _textRow(
                        context,
                        cubit,
                        can,
                        'greeting',
                        AiAgentStrings.greeting.tr(),
                        a.greeting,
                        AiAgentStrings.greetingDesc.tr(),
                        300,
                      ),
                      _textRow(
                        context,
                        cubit,
                        can,
                        'instructions',
                        AiAgentStrings.instructions.tr(),
                        a.instructions,
                        AiAgentStrings.instructionsDesc.tr(),
                        2000,
                      ),
                      _textRow(
                        context,
                        cubit,
                        can,
                        'emergency_phone',
                        AiAgentStrings.emergencyPhone.tr(),
                        a.emergencyPhone,
                        AiAgentStrings.emergencyPhoneDesc.tr(),
                        20,
                      ),
                      _Row(
                        k: 'handover_keywords',
                        title: AiAgentStrings.handoverWords.tr(),
                        value: a.handoverKeywords.isEmpty ? '-' : a.handoverKeywords.join('، '),
                        description: AiAgentStrings.handoverWordsDesc.tr(),
                        onTap: can
                            ? () async {
                                final String? v = await _editText(
                                  context,
                                  AiAgentStrings.handoverWords.tr(),
                                  a.handoverKeywords.join(', '),
                                  maxLength: 600,
                                );
                                if (v != null) {
                                  await cubit.save(<String, Object?>{
                                    'handover_keywords': v
                                        .split(RegExp('[,،\n]'))
                                        .map((String x) => x.trim())
                                        .where((String x) => x.length >= 2)
                                        .take(30)
                                        .toList(),
                                  });
                                }
                              }
                            : null,
                      ),
                    ],
                  ),
                ),
                AppBanner(
                  message: AiAgentStrings.guardrails.tr(),
                  icon: AppIcons.privacy,
                  fg: context.colors.info,
                  bg: context.colors.infoSoft,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _textRow(
    BuildContext context,
    AiAgentCubit cubit,
    bool can,
    String key,
    String title,
    String? value,
    String description,
    int max,
  ) => _Row(
    k: key,
    title: title,
    value: (value ?? '').isEmpty ? '-' : value!,
    description: description,
    onTap: can
        ? () async {
            final String? v = await _editText(
              context,
              title,
              value ?? '',
              maxLength: max,
              multiline: max > 300,
            );
            if (v != null) {
              await cubit.save(<String, Object?>{key: v.trim()});
            }
          }
        : null,
  );

  Future<void> _editHours(BuildContext context, AiAgentCubit cubit, AgentSettings a) async {
    final String? mode = await _pick<String>(
      context,
      AiAgentStrings.replyHours.tr(),
      const <String>['always', 'schedule', 'outside_hours'],
      (String m) => 'ai_agent.hours_mode.$m'.tr(),
      a.replyMode,
    );
    if (mode == null || !context.mounted) {
      return;
    }
    if (mode == 'always') {
      await cubit.save(<String, Object?>{'reply_mode': mode});
      return;
    }
    final String? range = await _editText(
      context,
      AiAgentStrings.hoursRange.tr(),
      AgentLabels.dailyRange(a.schedule) ?? '09:00-21:00',
      maxLength: 11,
      hint: AiAgentStrings.hoursRangeHint.tr(),
    );
    final Map<String, List<List<String>>>? sch = range == null
        ? null
        : AgentLabels.parseDailyRange(range);
    if (sch == null) {
      return;
    }
    await cubit.save(<String, Object?>{'reply_mode': mode, 'reply_schedule': sch});
  }

  Future<void> _editFollowupTemplate(
    BuildContext context,
    AiAgentCubit cubit,
    AgentSettings a,
  ) async {
    final bool ar = context.locale.languageCode == 'ar';
    final List<Map<String, dynamic>> all = await cubit.remote.approvedTemplates();
    if (!context.mounted) {
      return;
    }
    String nameOf(String id) {
      for (final Map<String, dynamic> t in all) {
        if (t['id'] == id) {
          return ((ar ? t['name_ar'] : t['name_en']) as String?) ?? (t['key'] as String? ?? '');
        }
      }
      return AiAgentStrings.followupTemplateNone.tr();
    }

    final String? id = await _pick<String>(
      context,
      AiAgentStrings.followupTemplate.tr(),
      <String>['', ...all.map((Map<String, dynamic> t) => t['id'] as String)],
      (String v) => v.isEmpty ? AiAgentStrings.followupTemplateNone.tr() : nameOf(v),
      a.followupTemplateId ?? '',
    );
    if (id == null) {
      return;
    }
    await cubit.save(<String, Object?>{'followup_template_id': id.isEmpty ? null : id});
  }

  Future<void> _editFollowup(BuildContext context, AiAgentCubit cubit, AgentSettings a) async {
    final int? delay = await _pick<int>(
      context,
      AiAgentStrings.followup.tr(),
      const <int>[0, 30, 60, 180, 360, 720, 1380],
      (int m) => m == 0
          ? AiAgentStrings.off.tr()
          : AiAgentStrings.followupAfter.tr(args: <String>[_duration(m)]),
      a.followupEnabled ? a.followupDelayMin : 0,
    );
    if (delay == null || !context.mounted) {
      return;
    }
    if (delay == 0) {
      await cubit.save(<String, Object?>{'followup_enabled': false});
      return;
    }
    final int? max = await _pick<int>(
      context,
      AiAgentStrings.followupMax.tr(),
      const <int>[1, 2, 3],
      (int n) => '$n',
      a.followupMax,
    );
    await cubit.save(<String, Object?>{
      'followup_enabled': true,
      'followup_delay_min': delay,
      'followup_max': max ?? a.followupMax,
    });
  }
}

/// One setting: its name, its value now, and what it does (the reference layout's three columns).
class _Row extends StatelessWidget {
  const _Row({
    required this.k,
    required this.title,
    required this.value,
    this.description,
    this.onTap,
  });

  final String k;
  final String title;
  final String value;
  final String? description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppListTile(
    key: ValueKey<String>('ai_row_$k'),
    title: title,
    subtitle: Text(value),
    description: description,
    trailing: onTap == null ? null : Icon(AppIcons.edit, size: 16, color: context.colors.textMuted),
    onPressed: onTap,
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.k,
    required this.title,
    required this.value,
    this.description,
    this.onChanged,
  });

  final String k;
  final String title;
  final bool value;
  final String? description;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
    child: AppCheckbox(
      key: ValueKey<String>('ai_toggle_$k'),
      value: value,
      label: title,
      description: description,
      onChanged: onChanged == null ? null : (bool? v) => onChanged!(v ?? false),
    ),
  );
}

Future<String?> _editText(
  BuildContext context,
  String title,
  String initial, {
  int maxLength = 200,
  bool multiline = false,
  String? hint,
}) {
  final TextEditingController ctrl = TextEditingController(text: initial);
  return showAppDialog<String>(
    context,
    builder: (BuildContext ctx) => AppDialog(
      title: title,
      body: AppTextField(
        controller: ctrl,
        autofocus: true,
        maxLength: maxLength,
        hint: hint,
        minLines: multiline ? 4 : 1,
        maxLines: multiline ? 10 : 1,
        onSubmitted: multiline ? null : (String v) => Navigator.of(ctx).pop(v),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        AppButton(
          label: CommonStrings.save.tr(),
          onPressed: () => Navigator.of(ctx).pop(ctrl.text),
        ),
      ],
    ),
  ).whenComplete(ctrl.dispose);
}

Future<T?> _pick<T>(
  BuildContext context,
  String title,
  List<T> options,
  String Function(T) label,
  T current,
) => showAppDialog<T>(
  context,
  builder: (BuildContext ctx) => AppDialog(
    title: title,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final T o in options)
          AppListTile(
            title: label(o),
            selected: o == current,
            trailing: o == current
                ? Icon(AppIcons.check, size: 16, color: ctx.colors.primary)
                : null,
            onPressed: () => Navigator.of(ctx).pop(o),
          ),
      ],
    ),
    actions: <Widget>[
      AppButton(
        label: CommonStrings.cancel.tr(),
        variant: AppButtonVariant.ghost,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
    ],
  ),
);

// ─────────────────────────────────────────────────────────────────────────────────────────────────
// Knowledge base
// ─────────────────────────────────────────────────────────────────────────────────────────────────

class _KnowledgeTab extends StatelessWidget {
  const _KnowledgeTab({required this.s});

  final AiAgentState s;

  Future<void> _note(BuildContext context, String kind, [Map<String, dynamic>? row]) async {
    final TextEditingController title = TextEditingController(text: row?['title'] as String? ?? '');
    final TextEditingController body = TextEditingController(text: row?['body'] as String? ?? '');
    final bool? ok = await showAppDialog<bool>(
      context,
      builder: (BuildContext ctx) => AppDialog(
        title: (kind == 'faq' ? AiAgentStrings.addFaq : AiAgentStrings.addNote).tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppTextField(
              controller: title,
              autofocus: true,
              maxLength: 120,
              label: (kind == 'faq' ? AiAgentStrings.faqQuestion : AiAgentStrings.noteTitle).tr(),
            ),
            AppTextField(
              controller: body,
              maxLength: 20000,
              minLines: 5,
              maxLines: 14,
              label: (kind == 'faq' ? AiAgentStrings.faqAnswer : AiAgentStrings.noteBody).tr(),
            ),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(label: CommonStrings.save.tr(), onPressed: () => Navigator.of(ctx).pop(true)),
        ],
      ),
    );
    final String t = title.text.trim(), b = body.text.trim();
    title.dispose();
    body.dispose();
    if (ok == true && t.isNotEmpty && b.length >= 3 && context.mounted) {
      await context.read<AiAgentCubit>().saveNote(
        id: row?['id'] as String?,
        kind: kind,
        title: t,
        body: b,
      );
    }
  }

  Future<void> _file(BuildContext context) async {
    final fs.XFile? f = await fs.openFile(
      acceptedTypeGroups: const <fs.XTypeGroup>[
        fs.XTypeGroup(label: 'documents', extensions: <String>['pdf', 'docx', 'txt', 'md', 'csv']),
      ],
    );
    if (f == null || !context.mounted) {
      return;
    }
    final int size = await f.length();
    if (!context.mounted) {
      return;
    }
    if (size > 5 * 1024 * 1024) {
      AppToast.show(context, message: AiAgentStrings.fileTooLarge.tr(), tone: AppTone.warning);
      return;
    }
    await context.read<AiAgentCubit>().upload(f.name, await f.readAsBytes());
  }

  @override
  Widget build(BuildContext context) {
    final AiAgentCubit cubit = context.read<AiAgentCubit>();
    final bool can = cubit.canEdit;
    return ListView(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s16, bottom: AppSizes.s24),
      children: <Widget>[
        Text(AiAgentStrings.knowledgeIntro.tr(), style: context.type.body),
        const SizedBox(height: AppSizes.s12),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            AppButton(
              key: const ValueKey<String>('kb_add_faq'),
              label: AiAgentStrings.addFaq.tr(),
              icon: AppIcons.add,
              onPressed: can ? () => _note(context, 'faq') : null,
              disabledReason: AiAgentStrings.needsSettingsPermission.tr(),
            ),
            AppButton(
              key: const ValueKey<String>('kb_add_note'),
              label: AiAgentStrings.addNote.tr(),
              icon: AppIcons.add,
              variant: AppButtonVariant.secondary,
              onPressed: can ? () => _note(context, 'note') : null,
            ),
            AppButton(
              key: const ValueKey<String>('kb_add_file'),
              label: AiAgentStrings.addFile.tr(),
              icon: AppIcons.fileImport,
              variant: AppButtonVariant.secondary,
              isLoading: s.busy,
              onPressed: can && !s.busy ? () => _file(context) : null,
            ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        if (s.knowledge.isEmpty)
          AppEmptyState(
            icon: AppIcons.info,
            title: AiAgentStrings.knowledgeEmpty.tr(),
            body: AiAgentStrings.knowledgeEmptyBody.tr(),
          )
        else
          for (final Map<String, dynamic> d in s.knowledge)
            AppListTile(
              key: ValueKey<String>('kb_${d['id']}'),
              title: d['title'] as String? ?? '',
              subtitle: Text(_group('kb_kind', d['kind'])),
              description: d['status'] == 'failed'
                  ? AiAgentStrings.kbFailed.tr()
                  : (d['kind'] == 'file'
                            ? (d['file_name'] as String? ?? '')
                            : (d['body'] as String? ?? ''))
                        .replaceAll('\n', ' ')
                        .characters
                        .take(140)
                        .toString(),
              leading: AppStatusChip(
                label: 'ai_agent.kb_status.${d['status']}'.tr(),
                tone: switch (d['status']) {
                  'ready' => AppTone.success,
                  'failed' => AppTone.danger,
                  _ => AppTone.info,
                },
              ),
              trailing: can
                  ? AppIconButton(
                      icon: AppIcons.close,
                      tooltip: AiAgentStrings.kbDelete.tr(),
                      onPressed: () async {
                        if (await showAppConfirm(
                          context,
                          title: AiAgentStrings.kbDeleteConfirm.tr(),
                          confirmLabel: AiAgentStrings.kbDelete.tr(),
                          cancelLabel: CommonStrings.cancel.tr(),
                          danger: true,
                        )) {
                          await cubit.deleteKnowledge(d['id'] as String);
                        }
                      },
                    )
                  : null,
              onPressed: can && d['kind'] != 'file'
                  ? () => _note(context, d['kind'] as String, d)
                  : null,
            ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────────────────────────
// Test chat
// ─────────────────────────────────────────────────────────────────────────────────────────────────

class _TestTab extends StatefulWidget {
  const _TestTab({required this.s});

  final AiAgentState s;

  @override
  State<_TestTab> createState() => _TestTabState();
}

class _TestTabState extends State<_TestTab> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final String t = _ctrl.text;
    _ctrl.clear();
    context.read<AiAgentCubit>().ask(t);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AiAgentState s = widget.s;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: AppSizes.s12),
        Text(
          AiAgentStrings.testIntro.tr(),
          style: context.type.caption.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSizes.s12),
        Expanded(
          child: AppCard(
            padding: const EdgeInsets.all(AppSizes.s12),
            child: s.chat.isEmpty
                ? Center(
                    child: Text(
                      AiAgentStrings.testEmpty.tr(),
                      style: context.type.body.copyWith(color: c.textMuted),
                    ),
                  )
                : ListView(
                    reverse: true,
                    children: <Widget>[
                      if (s.thinking)
                        Padding(
                          padding: const EdgeInsets.all(AppSizes.s8),
                          child: Text(
                            AiAgentStrings.testThinking.tr(),
                            style: context.type.caption,
                          ),
                        ),
                      for (final TestTurn t in s.chat.reversed)
                        Align(
                          alignment: t.fromCustomer
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: AppSizes.s4),
                            padding: const EdgeInsets.all(AppSizes.s12),
                            constraints: const BoxConstraints(maxWidth: 520),
                            decoration: BoxDecoration(
                              color: t.fromCustomer ? c.surfaceSunken : c.primarySoft,
                              borderRadius: BorderRadius.circular(AppSizes.rMd),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                SelectableText(t.text, style: context.type.body),
                                if (t.note != null)
                                  Text(
                                    t.note!,
                                    style: context.type.caption.copyWith(color: c.textMuted),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppSizes.s12),
        Row(
          spacing: AppSizes.s8,
          children: <Widget>[
            Expanded(
              child: AppTextField(
                key: const ValueKey<String>('ai_test_input'),
                controller: _ctrl,
                placeholder: AiAgentStrings.testPlaceholder.tr(),
                onSubmitted: (_) => _send(),
                maxLength: 600,
              ),
            ),
            AppButton(
              key: const ValueKey<String>('ai_test_send'),
              label: AiAgentStrings.testSend.tr(),
              isLoading: s.thinking,
              onPressed: s.thinking ? null : _send,
              disabledReason: AiAgentStrings.testThinking.tr(),
            ),
            AppButton(
              label: AiAgentStrings.testClear.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: s.chat.isEmpty ? null : context.read<AiAgentCubit>().clearChat,
            ),
          ],
        ),
        const SizedBox(height: AppSizes.s12),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────────────────────────
// Usage
// ─────────────────────────────────────────────────────────────────────────────────────────────────

class _UsageTab extends StatelessWidget {
  const _UsageTab({required this.s});

  final AiAgentState s;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Map<String, dynamic> u = s.usage;
    Widget meter(String key, String title) {
      final Map<String, dynamic> m = (u[key] as Map<String, dynamic>?) ?? const <String, dynamic>{};
      final int used = (m['used'] as num?)?.toInt() ?? 0;
      final int? limit = (m['limit'] as num?)?.toInt();
      final double? share = AgentLabels.used(used, limit);
      final String verdict = (m['verdict'] as String?) ?? 'ok';
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(title, style: context.type.subtitle),
            Text(
              limit == null
                  ? AiAgentStrings.usageNoLimit.tr(args: <String>['$used'])
                  : AiAgentStrings.usageOf.tr(args: <String>['$used', '$limit']),
              style: context.type.title,
            ),
            if (share != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSizes.rSm),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 8,
                  color: verdict == 'stop' ? c.danger : (verdict == 'warn' ? c.warning : c.primary),
                  backgroundColor: c.surfaceSunken,
                ),
              ),
            if (verdict != 'ok')
              Text(
                'ai_agent.usage_verdict.$verdict'.tr(),
                style: context.type.caption.copyWith(color: c.warning),
              ),
          ],
        ),
      );
    }

    final Map<String, dynamic> byChannel =
        (u['by_channel'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return ListView(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s16, bottom: AppSizes.s24),
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            SizedBox(width: 320, child: meter('messages', AiAgentStrings.usageMessages.tr())),
            SizedBox(width: 320, child: meter('comments', AiAgentStrings.usageComments.tr())),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        AppSection(
          title: AiAgentStrings.usageMonth.tr(),
          icon: AppIcons.reports,
          child: Column(
            children: <Widget>[
              for (final MapEntry<String, dynamic> e in byChannel.entries)
                AppListTile(
                  title: 'ai_agent.channel.${e.key}'.tr(),
                  subtitle: Text(e.value.toString()),
                ),
              AppListTile(
                title: AiAgentStrings.usageBookings.tr(),
                subtitle: Text((u['bookings'] ?? 0).toString()),
              ),
              AppListTile(
                title: AiAgentStrings.usageHandovers.tr(),
                subtitle: Text((u['handovers'] ?? 0).toString()),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.s12),
        Text(
          AiAgentStrings.usageNote.tr(),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
  }
}
