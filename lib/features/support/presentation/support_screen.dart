import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/support_strings.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/support/domain/params/open_support_params.dart';
import 'package:synapse/features/support/presentation/manager/support_cubit.dart';
import 'package:synapse/features/support/presentation/widgets/support_rows.dart';

/// Settings › Help and support: the Synapse team's phones (call), WhatsApp numbers (WhatsApp Web),
/// emails (write), when they are available, their message and their social links, all from the last
/// synced copy (it works offline). Managed by the Synapse team in the admin console.
class SupportScreen extends StatelessWidget {
  const SupportScreen({this.onBack, super.key});

  /// Back to Settings; null hides the button.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? back = onBack;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: back == null
              ? null
              : AppIconButton(
                  key: const ValueKey<String>('support_back'),
                  icon: AppIcons.back(context),
                  tooltip: CommonStrings.back.tr(),
                  onPressed: back,
                ),
          title: SupportStrings.title.tr(),
          subtitle: SupportStrings.intro.tr(),
        ),
        Expanded(
          child: BlocBuilder<SupportCubit, StreamState<SupportInfo>>(
            builder: (BuildContext context, StreamState<SupportInfo> s) => switch (s) {
              LoadingStreamState<SupportInfo>() => const Padding(
                padding: EdgeInsets.all(AppSizes.s12),
                child: AppSkeleton(rows: 4),
              ),
              FailureStreamState<SupportInfo>() => AppErrorState(
                message: SupportStrings.error.tr(),
                retryLabel: SupportStrings.retry.tr(),
                onRetry: context.read<SupportCubit>().watch,
              ),
              SuccessStreamState<SupportInfo>(:final SupportInfo data) =>
                data.isEmpty
                    ? AppEmptyState(
                        key: const ValueKey<String>('support_empty'),
                        icon: AppIcons.lifeBuoy,
                        title: SupportStrings.emptyTitle.tr(),
                        body: SupportStrings.emptyBody.tr(),
                      )
                    : _Details(info: data),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.info});

  final SupportInfo info;

  Future<void> _open(BuildContext context, OpenSupportParams p) async {
    final Failure? f = await context.read<SupportCubit>().open(p);
    if (f != null && context.mounted) {
      AppToast.show(context, message: SupportStrings.cannotOpen.tr(), tone: AppTone.warning);
    }
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      AppToast.show(context, message: SupportStrings.copied.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool arabic = context.locale.languageCode == 'ar';
    final String message = info.message(arabic: arabic);
    final String hours = info.availability(arabic: arabic);
    Widget section(String title, List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(title, style: t.label.copyWith(color: c.textSecondary)),
        ...rows,
      ],
    );
    return SingleChildScrollView(
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (message.isNotEmpty)
                AppCard(
                  key: const ValueKey<String>('support_message'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSizes.s12,
                    children: <Widget>[
                      Icon(AppIcons.megaphone, size: AppSizes.s20, color: c.accent),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSizes.s4,
                          children: <Widget>[
                            Text(
                              SupportStrings.message.tr(),
                              style: t.label.copyWith(color: c.textSecondary),
                            ),
                            Text(message, style: t.body.copyWith(color: c.textPrimary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s24,
                  children: <Widget>[
                    if (info.phones.isNotEmpty)
                      section(SupportStrings.phones.tr(), <Widget>[
                        for (final SupportContact p in info.phones)
                          SupportContactRow(
                            contact: p,
                            icon: AppIcons.phone,
                            actionLabel: SupportStrings.call.tr(),
                            onAction: () => _open(
                              context,
                              OpenSupportParams(channel: SupportChannel.call, value: p.value),
                            ),
                            onCopy: () => _copy(context, p.value),
                          ),
                      ]),
                    if (info.whatsapp.isNotEmpty)
                      section(SupportStrings.whatsapp.tr(), <Widget>[
                        for (final SupportContact w in info.whatsapp)
                          SupportContactRow(
                            contact: w,
                            icon: AppIcons.chat,
                            actionLabel: SupportStrings.openWhatsapp.tr(),
                            onAction: () => _open(
                              context,
                              OpenSupportParams(
                                channel: SupportChannel.whatsapp,
                                value: w.value,
                                message: SupportStrings.whatsappText.tr(),
                              ),
                            ),
                            onCopy: () => _copy(context, w.value),
                          ),
                      ]),
                    if (info.emails.isNotEmpty)
                      section(SupportStrings.emails.tr(), <Widget>[
                        for (final SupportContact e in info.emails)
                          SupportContactRow(
                            contact: e,
                            icon: AppIcons.mail,
                            actionLabel: SupportStrings.writeEmail.tr(),
                            onAction: () => _open(
                              context,
                              OpenSupportParams(channel: SupportChannel.email, value: e.value),
                            ),
                            onCopy: () => _copy(context, e.value),
                          ),
                      ]),
                    if (hours.isNotEmpty)
                      section(SupportStrings.availability.tr(), <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSizes.s8,
                          children: <Widget>[
                            Icon(AppIcons.clock, size: AppSizes.s20, color: c.textSecondary),
                            Expanded(
                              child: Text(
                                hours,
                                key: const ValueKey<String>('support_hours'),
                                style: t.body.copyWith(color: c.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ]),
                    if (info.social.isNotEmpty)
                      section(SupportStrings.social.tr(), <Widget>[
                        SupportSocialLinks(
                          links: info.social,
                          onOpen: (String url) => _open(
                            context,
                            OpenSupportParams(channel: SupportChannel.link, value: url),
                          ),
                        ),
                      ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
