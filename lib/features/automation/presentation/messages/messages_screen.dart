import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_template_status_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/presentation/messages/manager/messages_cubit.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_labels.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_sheet.dart';

/// Automation › Messages (`/automation/messages`, specs/017 ui-contract): the clinic's templates and conversation
/// messages with Meta's status, the flows that use them, and the editor. Reading works offline; Meta's part
/// (submit, check decisions) needs the internet.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({this.leading, super.key});

  /// The page's back button, when the screen stands alone (the Automation tabs give none).
  final Widget? leading;

  /// Opens the editor; a row whose newer version is still a draft or rejected opens that version.
  static Future<void> open(BuildContext context, [MessageTemplateEntity? t]) {
    final MessagesCubit cubit = context.read<MessagesCubit>();
    final MessageTemplateEntity? newer = t?.newerVersion;
    final MessageTemplateEntity? target =
        newer != null &&
            (newer.status == TemplateStatus.draft || newer.status == TemplateStatus.rejected)
        ? newer
        : t;
    return showAppSideSheet<void>(
      context,
      width: AppSizes.sheetMedium,
      builder: (_) => BlocProvider<MessagesCubit>.value(
        value: cubit,
        child: TemplateSheet(key: ValueKey<String?>(target?.id), template: target),
      ),
    );
  }

  Future<void> _refresh(BuildContext context) async {
    final Failure? f = await context.read<MessagesCubit>().refreshAll();
    if (context.mounted) {
      AppToast.show(
        context,
        message: f == null ? AutomationStrings.msgRefreshed.tr() : f.messageKey.tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MessagesCubit, MessagesState>(
      builder: (BuildContext context, MessagesState s) {
        final MessagesCubit cubit = context.read<MessagesCubit>();
        final bool hasTemplates = s.templates.any((MessageTemplateEntity t) => !t.isSession);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: leading,
              title: AutomationStrings.msgTitle.tr(),
              help: AutomationStrings.msgTitleHelp.tr(),
              primaryAction: cubit.canManage
                  ? AppButton(
                      key: const ValueKey<String>('msg_new'),
                      label: AutomationStrings.msgNew.tr(),
                      icon: AppIcons.add,
                      onPressed: () => unawaited(open(context)),
                    )
                  : null,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s16,
              children: <Widget>[
                Expanded(child: AppDescription(AutomationStrings.msgDesc.tr())),
                AppButton(
                  key: const ValueKey<String>('msg_refresh'),
                  label: AutomationStrings.msgRefresh.tr(),
                  icon: AppIcons.retry,
                  variant: AppButtonVariant.secondary,
                  isLoading: s.refreshing,
                  help: AutomationStrings.msgRefreshHelp.tr(),
                  onPressed: s.context.online && !s.refreshing && hasTemplates
                      ? () => unawaited(_refresh(context))
                      : null,
                  disabledReason: !s.context.online
                      ? AutomationStrings.msgNeedsInternet.tr()
                      : (s.refreshing
                            ? AutomationStrings.msgRefreshing.tr()
                            : AutomationStrings.msgRefreshNone.tr()),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.s16),
            Expanded(child: _body(context, s)),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, MessagesState s) {
    if (s.failure != null && s.templates.isEmpty) {
      return AppEmptyState(icon: AppIcons.stepMessage, title: AutomationStrings.msgError.tr());
    }
    if (!s.loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (s.templates.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.stepMessage,
        title: AutomationStrings.msgEmpty.tr(),
        body: AutomationStrings.msgEmptyBody.tr(),
        action: context.read<MessagesCubit>().canManage
            ? AppButton(
                key: const ValueKey<String>('msg_empty_new'),
                label: AutomationStrings.msgNew.tr(),
                icon: AppIcons.add,
                onPressed: () => unawaited(open(context)),
              )
            : null,
      );
    }
    return AppTable<MessageTemplateEntity>(
      columns: _columns(context),
      items: s.templates,
      idOf: (MessageTemplateEntity t) => t.id,
      onOpen: (MessageTemplateEntity t) => unawaited(open(context, t)),
    );
  }

  List<AppTableColumn<MessageTemplateEntity>> _columns(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return <AppTableColumn<MessageTemplateEntity>>[
      AppTableColumn<MessageTemplateEntity>(
        label: AutomationStrings.msgColName.tr(),
        flex: 4,
        cell: (BuildContext _, MessageTemplateEntity m) {
          final String? note = TemplateLabels.note(m);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                m.nameIn(lang),
                style: t.bodyStrong,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (note != null)
                Text(
                  note,
                  style: t.caption.copyWith(
                    color: m.status == TemplateStatus.rejected ? c.danger : c.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          );
        },
      ),
      AppTableColumn<MessageTemplateEntity>(
        label: AutomationStrings.msgColKind.tr(),
        flex: 2,
        cell: (BuildContext _, MessageTemplateEntity m) =>
            Text(TemplateLabels.kind(m.kind), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      AppTableColumn<MessageTemplateEntity>(
        label: AutomationStrings.msgColCategory.tr(),
        flex: 2,
        cell: (BuildContext _, MessageTemplateEntity m) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusChip(
            label: TemplateLabels.category(m.isSession ? null : m.category),
            tone: TemplateLabels.categoryTone(m.isSession ? null : m.category),
          ),
        ),
      ),
      AppTableColumn<MessageTemplateEntity>(
        label: AutomationStrings.msgColLanguage.tr(),
        cell: (BuildContext _, MessageTemplateEntity m) =>
            Text(TemplateLabels.language(m.language)),
      ),
      AppTableColumn<MessageTemplateEntity>(
        label: AutomationStrings.msgColStatus.tr(),
        flex: 2,
        cell: (BuildContext _, MessageTemplateEntity m) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppTemplateStatusChip(TemplateLabels.status(m.status), reason: m.statusReason),
        ),
      ),
      AppTableColumn<MessageTemplateEntity>(
        label: AutomationStrings.msgColUsedBy.tr(),
        endAligned: true,
        cell: (BuildContext _, MessageTemplateEntity m) =>
            Text(AutomationStrings.msgUsedBy.counted(m.usedByFlows), style: t.numeric(t.body)),
      ),
    ];
  }
}
