import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/domain/entities/messages_settings.dart';
import 'package:synapse/features/settings/domain/failures/messages_failures.dart';
import 'package:synapse/features/settings/domain/rules/channel_name_check.dart';
import 'package:synapse/features/settings/presentation/manager/messages_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Settings › Messages (specs/016 ui-contract): the WhatsApp connection, the reply limit and the
/// manual daily limit (`settings.clinic`), and the member's own notices.
class MessagesSettingsScreen extends StatelessWidget {
  const MessagesSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MessagesSettingsCubit, MessagesSettingsState>(
      listenWhen: (MessagesSettingsState a, MessagesSettingsState b) =>
          a.doneCount != b.doneCount && b.done != null,
      listener: (BuildContext context, MessagesSettingsState s) =>
          AppToast.show(context, message: s.done!.tr()),
      builder: (BuildContext context, MessagesSettingsState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_to_settings'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.settings),
              ),
              title: InboxStrings.settingsTitle.tr(),
              help: InboxStrings.settingsTitleHelp.tr(),
            ),
            Expanded(
              child: OnlineScope(
                builder: (BuildContext context, bool online) => _Body(s: s, online: online),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.s, required this.online});

  final MessagesSettingsState s;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final MessagesSettingsCubit cubit = context.read<MessagesSettingsCubit>();
    final Failure? failure = s.failure;
    final MessagesConnection? connection = s.connection;
    final AppColors c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (failure != null &&
                  failure is! ValidationFailure &&
                  failure is! MetaRefusedFailure)
                AppBanner(
                  key: const ValueKey<String>('messages_failure'),
                  message: failure.messageKey.tr(),
                  icon: failure is NotAvailableYetFailure ? AppIcons.info : AppIcons.warning,
                  fg: failure is NotAvailableYetFailure ? c.info : c.warning,
                  bg: failure is NotAvailableYetFailure ? c.infoSoft : c.warningSoft,
                ),
              _ConnectionSection(s: s, online: online, isTeam: cubit.isTeam),
              if (cubit.canConnectMeta || s.meta.isNotEmpty) _MetaSection(s: s, online: online),
              if (connection != null)
                _LimitsCard(
                  key: ValueKey<String>(
                    'limits_${connection.replyLimitMinutes}_${connection.manualDailyLimit}',
                  ),
                  s: s,
                  canEdit: cubit.canEdit,
                ),
              AppSection(
                title: InboxStrings.settingsNotices.tr(),
                icon: AppIcons.bell,
                child: AppCheckbox(
                  key: const ValueKey<String>('messages_notices'),
                  value: s.noticesOn,
                  label: InboxStrings.noticeSwitch.tr(),
                  description: InboxStrings.noticeSwitchDesc.tr(),
                  onChanged: (bool? v) => cubit.setNotices(v ?? false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Facebook & Instagram: the Page and the Instagram account whose messages come into the Inbox, and
/// for the owner **Connect Facebook & Instagram** (online). A refusal names the permission Meta wants.
class _MetaSection extends StatelessWidget {
  const _MetaSection({required this.s, required this.online});

  final MessagesSettingsState s;
  final bool online;

  String? _problem() {
    final Failure? f = s.failure;
    if (f is MetaRefusedFailure) {
      final String? p = f.permission;
      return p == null
          ? InboxStrings.metaRefusedOther.tr()
          : InboxStrings.metaRefused.tr(args: <String>[p]);
    }
    for (final MetaChannel m in s.meta) {
      if (m.error == 'no_instagram_account') {
        return InboxStrings.metaNoInstagram.tr();
      }
      if (m.error != null) {
        final String? p = m.missingPermission;
        return p == null
            ? InboxStrings.metaRefusedOther.tr()
            : InboxStrings.metaRefused.tr(args: <String>[p]);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final MessagesSettingsCubit cubit = context.read<MessagesSettingsCubit>();
    final AppColors c = context.colors;
    final String? problem = _problem();
    return AppSection(
      key: const ValueKey<String>('messages_meta'),
      title: InboxStrings.metaTitle.tr(),
      description: InboxStrings.metaHelp.tr(),
      icon: AppIcons.chat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          for (final (String, String) ch in <(String, String)>[
            ('messenger', InboxStrings.channelMessenger.tr()),
            ('instagram', InboxStrings.channelInstagram.tr()),
          ])
            AppInfoRow(
              label: ch.$2,
              value: () {
                final MetaChannel? m = s.meta
                    .where((MetaChannel m) => m.channel == ch.$1)
                    .firstOrNull;
                return m != null && m.connected
                    ? InboxStrings.metaConnected.tr(args: <String>[m.name ?? ch.$2])
                    : InboxStrings.metaNotConnected.tr();
              }(),
            ),
          if (s.meta.any((MetaChannel m) => m.connected))
            Text(
              InboxStrings.metaCheckName.tr(),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          for (final MetaChannel m in s.meta)
            if (m.connected &&
                m.channel == 'messenger' &&
                ChannelNameCheck.looksDifferent(m.clinicName, m.name))
              AppBanner(
                key: const ValueKey<String>('messages_meta_name_mismatch'),
                message: InboxStrings.metaNameMismatch.tr(args: <String>[m.name!]),
                icon: AppIcons.warning,
                fg: c.warning,
                bg: c.warningSoft,
              ),
          if (problem != null)
            AppBanner(
              key: const ValueKey<String>('messages_meta_problem'),
              message: problem,
              icon: AppIcons.warning,
              fg: c.warning,
              bg: c.warningSoft,
            ),
          if (cubit.canConnectMeta)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('messages_meta_connect'),
                label: InboxStrings.metaConnect.tr(),
                icon: AppIcons.chat,
                isLoading: s.connectingMeta,
                onPressed: online && !s.connectingMeta ? cubit.connectMeta : null,
                disabledReason: online ? null : InboxStrings.composerOffline.tr(),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConnectionSection extends StatelessWidget {
  const _ConnectionSection({required this.s, required this.online, required this.isTeam});

  final MessagesSettingsState s;
  final bool online;
  final bool isTeam;

  static (String, AppTone) _state(MessagesConnectionState state) => switch (state) {
    MessagesConnectionState.connected => (InboxStrings.settingsStateConnected, AppTone.success),
    MessagesConnectionState.broken => (InboxStrings.settingsStateStopped, AppTone.danger),
    MessagesConnectionState.notConnected => (
      InboxStrings.settingsStateNotConnected,
      AppTone.neutral,
    ),
  };

  static String _quality(MessagesQuality? q) => switch (q) {
    MessagesQuality.high => InboxStrings.settingsQualityHigh.tr(),
    MessagesQuality.medium => InboxStrings.settingsQualityMedium.tr(),
    MessagesQuality.low => InboxStrings.settingsQualityLow.tr(),
    null => '—',
  };

  /// Meta's tier (`TIER_1K`) as people read it (`1K`).
  static String _limit(String? tier) {
    final String t = (tier ?? '').trim();
    return t.isEmpty ? '—' : t.replaceFirst(RegExp('^TIER_', caseSensitive: false), '');
  }

  Future<void> _sendTest(BuildContext context, MessagesSettingsCubit cubit) async {
    final TextEditingController to = TextEditingController();
    final String? number = await showAppDialog<String>(
      context,
      builder: (BuildContext d) => AppDialog(
        title: InboxStrings.settingsSendTest.tr(),
        body: AppTextField(
          key: const ValueKey<String>('messages_test_to'),
          controller: to,
          label: InboxStrings.settingsTestTo.tr(),
          hint: InboxStrings.settingsTestToHint.tr(),
          help: InboxStrings.settingsTestToHelp.tr(),
          kind: AppTextFieldKind.phone,
          autofocus: true,
          onSubmitted: (String v) => Navigator.of(d).pop(v),
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(d).pop(),
          ),
          AppButton(
            key: const ValueKey<String>('messages_test_send'),
            label: InboxStrings.settingsSendTest.tr(),
            onPressed: () => Navigator.of(d).pop(to.text),
          ),
        ],
      ),
    );
    to.dispose();
    if (number != null && number.trim().isNotEmpty) {
      await cubit.sendTest(number);
    }
  }

  @override
  Widget build(BuildContext context) {
    final MessagesConnection? conn = s.connection;
    final bool connected = conn != null && conn.state != MessagesConnectionState.notConnected;
    final (String, AppTone)? chip = conn == null ? null : _state(conn.state);
    final String lang = context.locale.languageCode;
    final MessagesSettingsCubit cubit = context.read<MessagesSettingsCubit>();
    final bool can = online && !s.busy;
    return AppSection(
      title: InboxStrings.settingsConnection.tr(),
      description: InboxStrings.settingsConnectionDesc.tr(),
      icon: AppIcons.chat,
      action: chip == null
          ? null
          : AppStatusChip(
              key: const ValueKey<String>('messages_state'),
              label: chip.$1.tr(),
              tone: chip.$2,
            ),
      child: !s.loaded
          ? const AppSkeleton(rows: 3)
          : !connected
          ? AppEmptyState(
              key: const ValueKey<String>('messages_not_connected'),
              icon: AppIcons.chat,
              title: InboxStrings.settingsNotConnectedTitle.tr(),
              body: InboxStrings.settingsNotConnectedBody.tr(),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (conn.isTestNumber)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                    child: AppBanner(
                      key: const ValueKey<String>('messages_test_number'),
                      message: InboxStrings.settingsTestNumber.tr(),
                      icon: AppIcons.warning,
                      fg: context.colors.warning,
                      bg: context.colors.warningSoft,
                    ),
                  ),
                AppInfoRow(
                  label: InboxStrings.settingsNumber.tr(),
                  value: (conn.displayPhone ?? '').isEmpty ? '—' : conn.displayPhone!,
                  ltrValue: true,
                ),
                if ((conn.verifiedName ?? '').isNotEmpty)
                  AppInfoRow(
                    label: InboxStrings.settingsDisplayName.tr(),
                    value: conn.verifiedName!,
                  ),
                if (ChannelNameCheck.looksDifferent(conn.clinicName, conn.verifiedName))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                    child: AppBanner(
                      key: const ValueKey<String>('messages_name_mismatch'),
                      message: InboxStrings.settingsNameMismatch.tr(
                        args: <String>[conn.verifiedName!],
                      ),
                      icon: AppIcons.warning,
                      fg: context.colors.warning,
                      bg: context.colors.warningSoft,
                    ),
                  ),
                AppInfoRow(label: InboxStrings.settingsQuality.tr(), value: _quality(conn.quality)),
                AppInfoRow(
                  label: InboxStrings.settingsDailyLimit.tr(),
                  value: _limit(conn.messagingLimit),
                  ltrValue: true,
                ),
                AppInfoRow(
                  label: InboxStrings.settingsFreeUsed.tr(),
                  value: conn.freeServiceUsed == null
                      ? '—'
                      : AppFormat.number(conn.freeServiceUsed!, lang),
                ),
                AppInfoRow(
                  label: InboxStrings.settingsKeyExpires.tr(),
                  value: conn.tokenExpiresAt == null
                      ? '—'
                      : AppFormat.date(conn.tokenExpiresAt!.toLocal(), lang),
                ),
                if (isTeam) ...<Widget>[
                  const SizedBox(height: AppSizes.s16),
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      AppButton(
                        key: const ValueKey<String>('messages_send_test'),
                        label: InboxStrings.settingsSendTest.tr(),
                        icon: AppIcons.send,
                        variant: AppButtonVariant.secondary,
                        onPressed: can ? () => _sendTest(context, cubit) : null,
                      ),
                      AppButton(
                        key: const ValueKey<String>('messages_refresh'),
                        label: InboxStrings.settingsRefresh.tr(),
                        icon: AppIcons.retry,
                        variant: AppButtonVariant.secondary,
                        isLoading: s.busy,
                        onPressed: can ? cubit.refresh : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSizes.s8),
                  Text(
                    InboxStrings.settingsTeamOnly.tr(),
                    style: context.type.caption.copyWith(color: context.colors.textMuted),
                  ),
                ],
              ],
            ),
    );
  }
}

/// The reply limit and the manual daily limit: one draft, one Save. Saved on this PC and sent with
/// the next upload.
class _LimitsCard extends StatefulWidget {
  const _LimitsCard({required this.s, required this.canEdit, super.key});

  final MessagesSettingsState s;
  final bool canEdit;

  @override
  State<_LimitsCard> createState() => _LimitsCardState();
}

class _LimitsCardState extends State<_LimitsCard> {
  late final TextEditingController _reply = TextEditingController(
    text: '${widget.s.connection!.replyLimitMinutes}',
  );
  late final TextEditingController _manual = TextEditingController(
    text: '${widget.s.connection!.manualDailyLimit}',
  );

  @override
  void dispose() {
    _reply.dispose();
    _manual.dispose();
    super.dispose();
  }

  String? _error(String field) {
    final Failure? f = widget.s.failure;
    return f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    final MessagesSettingsCubit cubit = context.read<MessagesSettingsCubit>();
    final bool can = widget.canEdit && !widget.s.busy;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('messages_reply_limit'),
            controller: _reply,
            label: InboxStrings.settingsReplyLimit.tr(),
            description: InboxStrings.settingsReplyLimitDesc.tr(),
            help: InboxStrings.settingsReplyLimitTip.tr(),
            errorText: _error(MessagesFields.replyLimit),
            kind: AppTextFieldKind.number,
            enabled: widget.canEdit,
          ),
          AppTextField(
            key: const ValueKey<String>('messages_manual_limit'),
            controller: _manual,
            label: InboxStrings.settingsManualLimit.tr(),
            description: InboxStrings.settingsManualLimitDesc.tr(),
            help: InboxStrings.settingsManualLimitTip.tr(),
            errorText: _error(MessagesFields.manualLimit),
            kind: AppTextFieldKind.number,
            enabled: widget.canEdit,
          ),
          if (widget.canEdit)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(
                key: const ValueKey<String>('messages_save_limits'),
                label: CommonStrings.save.tr(),
                isLoading: widget.s.busy,
                disabledReason: InboxStrings.settingsSavingReason.tr(),
                onPressed: can
                    ? () => cubit.saveLimits(replyText: _reply.text, manualText: _manual.text)
                    : null,
              ),
            )
          else
            Text(
              InboxStrings.settingsReadOnly.tr(),
              style: context.type.caption.copyWith(color: context.colors.textMuted),
            ),
        ],
      ),
    );
  }
}
