import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/ai_agent/presentation/channels_cubit.dart';

/// Settings › Channels (specs/028 US1): **Connect with Meta** opens BondX's connect page in the browser;
/// the clinic's WhatsApp number, Facebook Page and Instagram account then show here with their health.
class ChannelsScreen extends StatelessWidget {
  const ChannelsScreen({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ChannelsCubit, ChannelsState>(
      builder: (BuildContext context, ChannelsState s) {
        final ChannelsCubit cubit = context.read<ChannelsCubit>();
        final AppColors c = context.colors;
        final Map<String, dynamic>? session = s.session;
        final String? sessionError = session?['status'] == 'failed'
            ? session!['error'] as String?
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('channels_back'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: onBack,
              ),
              title: AiAgentStrings.channelsTitle.tr(),
              help: AiAgentStrings.channelsHelp.tr(),
            ),
            Expanded(
              child: s.loading
                  ? const AppSkeleton()
                  : ListView(
                      padding: const EdgeInsetsDirectional.only(
                        top: AppSizes.s16,
                        bottom: AppSizes.s24,
                      ),
                      children: <Widget>[
                        Align(
                          alignment: AlignmentDirectional.topStart,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: AppSizes.s16,
                              children: <Widget>[
                                if (s.error != null)
                                  AppBanner(
                                    message: s.error!.tr(),
                                    icon: AppIcons.warning,
                                    fg: c.warning,
                                    bg: c.warningSoft,
                                  ),
                                if (sessionError != null)
                                  AppBanner(
                                    message: 'ai_agent.connect_error.$sessionError'.tr(),
                                    icon: AppIcons.warning,
                                    fg: c.warning,
                                    bg: c.warningSoft,
                                  ),
                                if (session?['status'] == 'confirm')
                                  _ConfirmCard(
                                    found:
                                        (session!['result'] as Map<String, dynamic>?) ??
                                        const <String, dynamic>{},
                                    mine: session['mine'] == true && cubit.canEdit,
                                    busy: s.confirming,
                                    onConfirm: cubit.confirm,
                                    onCancel: cubit.cancelFound,
                                  ),
                                if (session?['status'] == 'done')
                                  AppBanner(
                                    message: AiAgentStrings.connectDone.tr(),
                                    icon: AppIcons.checkCircle,
                                    fg: c.success,
                                    bg: c.successSoft,
                                  ),
                                AppCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    spacing: AppSizes.s12,
                                    children: <Widget>[
                                      Text(
                                        AiAgentStrings.connectTitle.tr(),
                                        style: context.type.title,
                                      ),
                                      Text(
                                        AiAgentStrings.connectBody.tr(),
                                        style: context.type.body,
                                      ),
                                      Wrap(
                                        spacing: AppSizes.s8,
                                        runSpacing: AppSizes.s8,
                                        children: <Widget>[
                                          AppButton(
                                            key: const ValueKey<String>('channels_connect'),
                                            label:
                                                (s.connections.any(_embedded)
                                                        ? AiAgentStrings.reconnect
                                                        : AiAgentStrings.connect)
                                                    .tr(),
                                            icon: AppIcons.link,
                                            isLoading: s.connecting,
                                            onPressed: cubit.canEdit && !s.connecting
                                                ? cubit.connect
                                                : null,
                                            disabledReason: cubit.canEdit
                                                ? AiAgentStrings.connectWaiting.tr()
                                                : AiAgentStrings.needsSettingsPermission.tr(),
                                          ),
                                          if (s.connecting)
                                            AppButton(
                                              label: AiAgentStrings.connectStop.tr(),
                                              variant: AppButtonVariant.ghost,
                                              onPressed: cubit.stopWaiting,
                                            ),
                                          if (s.connections.any(_embedded))
                                            AppButton(
                                              key: const ValueKey<String>('channels_check'),
                                              label: AiAgentStrings.checkNow.tr(),
                                              icon: AppIcons.retry,
                                              variant: AppButtonVariant.secondary,
                                              isLoading: s.checking,
                                              onPressed: s.checking ? null : cubit.checkNow,
                                            ),
                                        ],
                                      ),
                                      if (s.connecting)
                                        Text(
                                          AiAgentStrings.connectWaiting.tr(),
                                          style: context.type.caption.copyWith(
                                            color: c.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                for (final Map<String, dynamic> conn in s.connections)
                                  _ConnectionCard(conn: conn, canEdit: cubit.canEdit),
                                if (s.errors.isNotEmpty)
                                  AppSection(
                                    title: AiAgentStrings.problems.tr(),
                                    icon: AppIcons.warning,
                                    child: Column(
                                      children: <Widget>[
                                        for (final Map<String, dynamic> e in s.errors)
                                          Padding(
                                            padding: const EdgeInsetsDirectional.only(
                                              bottom: AppSizes.s8,
                                            ),
                                            child: AppBanner(
                                              message: _problem(e),
                                              icon: AppIcons.warning,
                                              fg: c.warning,
                                              bg: c.warningSoft,
                                              action: AppButton(
                                                label: AiAgentStrings.dismiss.tr(),
                                                variant: AppButtonVariant.ghost,
                                                onPressed: () => cubit.dismiss(e['id'] as String),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  static bool _embedded(Map<String, dynamic> c) =>
      c['provider'] == 'embedded' && c['status'] != 'not_connected';

  static String _problem(Map<String, dynamic> e) {
    final String code = (e['code'] as String?) ?? '';
    final String key = 'ai_agent.problem.$code';
    final String text = key.tr();
    final String base = text == key ? AiAgentStrings.problemGeneric.tr(args: <String>[code]) : text;
    final int n = (e['count'] as num?)?.toInt() ?? 1;
    return n > 1 ? '$base (×$n)' : base;
  }
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({required this.conn, required this.canEdit});

  final Map<String, dynamic> conn;
  final bool canEdit;

  String _when(Object? iso) {
    final DateTime? t = iso is String ? DateTime.tryParse(iso)?.toLocal() : null;
    return t == null ? '-' : AppFormat.dateTimeNumeric(t);
  }

  @override
  Widget build(BuildContext context) {
    final String channel = (conn['channel'] as String?) ?? '';
    final String status = (conn['status'] as String?) ?? 'not_connected';
    final String? broken = conn['broken_reason'] as String?;
    return AppSection(
      title: 'ai_agent.channel.$channel'.tr(),
      icon: AppIcons.chat,
      action: AppStatusChip(
        label: 'ai_agent.conn_status.$status'.tr(),
        tone: switch (status) {
          'connected' => AppTone.success,
          'broken' => AppTone.danger,
          _ => AppTone.neutral,
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          // Meta's free test number (+1 555…): real patients cannot message it.
          if (channel == 'whatsapp' &&
              (conn['display_phone'] ?? '')
                  .toString()
                  .replaceAll(RegExp(r'\D'), '')
                  .startsWith('1555'))
            AppBanner(
              key: const ValueKey<String>('channel_test_number'),
              message: InboxStrings.settingsTestNumber.tr(),
              icon: AppIcons.warning,
              fg: context.colors.warning,
              bg: context.colors.warningSoft,
            ),
          if (status == 'connected' && conn['webhook_last_at'] == null)
            Text(
              AiAgentStrings.connNoWebhook.tr(),
              style: context.type.caption.copyWith(color: context.colors.textMuted),
            ),
          AppInfoRow(
            label: AiAgentStrings.connName.tr(),
            value: (conn['asset_name'] ?? conn['display_phone'] ?? '-').toString(),
          ),
          if (channel == 'whatsapp')
            AppInfoRow(
              label: AiAgentStrings.connNumber.tr(),
              value: (conn['display_phone'] ?? '-').toString(),
              ltrValue: true,
            ),
          if (channel == 'whatsapp')
            AppInfoRow(
              label: AiAgentStrings.connQuality.tr(),
              value: conn['quality'] == null ? '-' : 'ai_agent.quality.${conn['quality']}'.tr(),
            ),
          if (channel == 'whatsapp' && conn['messaging_limit'] != null)
            AppInfoRow(
              label: AiAgentStrings.connLimit.tr(),
              value: '${conn['messaging_limit']}',
              ltrValue: true,
            ),
          AppInfoRow(
            label: AiAgentStrings.connWebhook.tr(),
            value: _when(conn['webhook_last_at']),
            ltrValue: true,
          ),
          AppInfoRow(
            label: AiAgentStrings.connChecked.tr(),
            value: _when(conn['checked_at']),
            ltrValue: true,
          ),
          if (conn['token_expires_at'] != null)
            AppInfoRow(
              label: AiAgentStrings.connToken.tr(),
              value: _when(conn['token_expires_at']),
              ltrValue: true,
            ),
          if (broken != null)
            Text(
              'ai_agent.problem.$broken'.tr(),
              style: context.type.body.copyWith(color: context.colors.danger),
            ),
          if (canEdit && conn['provider'] == 'embedded' && status != 'not_connected')
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(
                key: ValueKey<String>('disconnect_$channel'),
                label: AiAgentStrings.disconnect.tr(),
                variant: AppButtonVariant.danger,
                onPressed: () async {
                  final String? reason = await showAppReasonDialog(
                    context,
                    title: AiAgentStrings.disconnectConfirm.tr(),
                    body: AiAgentStrings.disconnectBody.tr(),
                    presets: <String>[
                      AiAgentStrings.reasonChangedNumber.tr(),
                      AiAgentStrings.reasonStopped.tr(),
                      AiAgentStrings.reasonOther.tr(),
                    ],
                    confirmLabel: AiAgentStrings.disconnect.tr(),
                    cancelLabel: CommonStrings.cancel.tr(),
                    typedLabel: AiAgentStrings.reasonTyped.tr(),
                  );
                  if (reason != null && context.mounted) {
                    await context.read<ChannelsCubit>().disconnect(channel, reason);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// The accounts the connect page found, shown in the app before anything is attached (specs/028 H2): only the
/// member who started the connection confirms them, so a link opened by someone else attaches nothing.
class _ConfirmCard extends StatelessWidget {
  const _ConfirmCard({
    required this.found,
    required this.mine,
    required this.busy,
    required this.onConfirm,
    required this.onCancel,
  });

  final Map<String, dynamic> found;
  final bool mine;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? wa = found['whatsapp'] as Map<String, dynamic>?;
    final Map<String, dynamic>? page = found['page'] as Map<String, dynamic>?;
    final Map<String, dynamic>? ig = found['instagram'] as Map<String, dynamic>?;
    final List<(String, String)> rows = <(String, String)>[
      if (found['business'] is String)
        (AiAgentStrings.foundBusiness.tr(), found['business'] as String),
      if (wa != null)
        (
          AiAgentStrings.foundWhatsapp.tr(),
          <String>[
            if (wa['display_phone'] is String) wa['display_phone'] as String,
            if (wa['verified_name'] is String) wa['verified_name'] as String,
          ].join(' · '),
        ),
      if (page != null) (AiAgentStrings.foundPage.tr(), (page['name'] as String?) ?? ''),
      if (ig != null) (AiAgentStrings.foundInstagram.tr(), '@${(ig['username'] as String?) ?? ''}'),
    ];
    return AppCard(
      key: const ValueKey<String>('channels_confirm'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(AiAgentStrings.confirmTitle.tr(), style: context.type.title),
          Text(AiAgentStrings.confirmBody.tr(), style: context.type.body),
          for (final (String label, String value) in rows)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s8,
              children: <Widget>[
                SizedBox(width: 120, child: Text(label, style: context.type.caption)),
                Expanded(child: Text(value, style: context.type.bodyStrong)),
              ],
            ),
          if (!mine)
            Text(
              AiAgentStrings.confirmNotMine.tr(),
              style: context.type.caption.copyWith(color: context.colors.textSecondary),
            ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('channels_confirm_ok'),
                label: AiAgentStrings.confirmConnect.tr(),
                icon: AppIcons.checkCircle,
                isLoading: busy,
                onPressed: mine && !busy ? onConfirm : null,
                disabledReason: AiAgentStrings.confirmNotMine.tr(),
              ),
              AppButton(
                label: AiAgentStrings.confirmCancel.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: busy ? null : onCancel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
