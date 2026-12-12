import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/ads_manage_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ad_cash/domain/entities/ads_manager.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ads_manager_cubit.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ads_manage_sheet.dart';

/// An ad account already connected, as Settings › Ads holds it on this PC.
typedef ConnectedAdAccount = ({String metaAccountId, String name});

/// "The clinic's ad accounts" in Settings › Ads (specs/029 US1): the owner chooses which Meta ad accounts belong to
/// the clinic from the ones the shared Meta connection can use, sees why an account cannot be chosen, and
/// disconnects one. There is no second sign-in: without a Meta connection the card sends the owner to it. Online
/// only; the rest of the screen works offline. Needs an [AdsManagerCubit].
class AdsConnectCard extends StatefulWidget {
  const AdsConnectCard({
    required this.connected,
    required this.isSample,
    required this.isOwner,
    required this.onOpenMeta,
    super.key,
  });

  final List<ConnectedAdAccount> connected;
  final bool isSample;

  /// `reports.money_ads`: only then the accounts can be chosen.
  final bool isOwner;

  /// Opens the shared Meta connection screen.
  final VoidCallback onOpenMeta;

  @override
  State<AdsConnectCard> createState() => _AdsConnectCardState();
}

class _AdsConnectCardState extends State<AdsConnectCard> {
  static const Map<String, String> _problems = <String, String>{
    'account_disabled': AdsManageStrings.problemDisabled,
    'account_unpaid': AdsManageStrings.problemUnpaid,
    'account_review': AdsManageStrings.problemReview,
    'account_closed': AdsManageStrings.problemClosed,
    'unknown_currency': AdsManageStrings.problemCurrency,
    'account_in_other_clinic': AdsManageStrings.problemOtherClinic,
  };

  @override
  void initState() {
    super.initState();
    if (widget.isOwner && !widget.isSample) {
      context.read<AdsManagerCubit>().loadOverview();
    }
  }

  static bool _needsMeta(Failure? f) =>
      f is AdsActionFailure &&
      const <String>{
        'no_meta_connection',
        'token_expired',
        'token_revoked',
        'no_ads_read',
      }.contains(f.code);

  Future<void> _save() async {
    final AdsManagerCubit cubit = context.read<AdsManagerCubit>();
    final Failure? f = await cubit.savePicked();
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? AdsManageStrings.connectSaved.tr() : adsFailureText(f),
      tone: f == null ? AppTone.success : AppTone.danger,
      duration: Duration(seconds: f == null ? 4 : 8),
    );
  }

  Future<void> _disconnect(ConnectedAdAccount a) async {
    final bool ok = await showAppConfirm(
      context,
      title: AdsManageStrings.disconnectConfirmTitle.tr(args: <String>[a.name]),
      body: AdsManageStrings.disconnectConfirmBody.tr(),
      confirmLabel: AdsManageStrings.disconnect.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (!ok || !mounted) {
      return;
    }
    final Failure? f = await context.read<AdsManagerCubit>().disconnect(a.metaAccountId);
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? AdsManageStrings.disconnected.tr() : adsFailureText(f),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return BlocBuilder<AdsManagerCubit, AdsManagerState>(
      builder: (BuildContext context, AdsManagerState st) {
        final AdsManagerCubit cubit = context.read<AdsManagerCubit>();
        final AdAccountChoices? choices = st.choices;
        final AdsOverview? o = st.overview;
        final Failure? failure = st.choicesFailure ?? (o == null ? st.overviewFailure : null);
        final bool needMeta = (o != null && !o.hasToken) || _needsMeta(failure);
        Widget muted(String text) => Text(text, style: t.caption.copyWith(color: c.textSecondary));
        return AppCard(
          key: const ValueKey<String>('ads_connect_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(AdsManageStrings.connectTitle.tr(), style: t.title),
              muted(AdsManageStrings.connectIntro.tr()),
              if (!widget.isOwner)
                muted(AdsManageStrings.connectOwnerOnly.tr())
              else if (widget.isSample)
                AppBanner(
                  message: AdsManageStrings.errSample.tr(),
                  icon: AppIcons.sampleData,
                  fg: c.info,
                  bg: c.infoSoft,
                )
              else if (choices == null) ...<Widget>[
                for (final ConnectedAdAccount a in widget.connected)
                  Row(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Expanded(child: Text(a.name, style: t.body)),
                      AppButton(
                        key: ValueKey<String>('ads_disconnect_${a.metaAccountId}'),
                        label: AdsManageStrings.disconnect.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: st.busy ? null : () => _disconnect(a),
                      ),
                    ],
                  ),
                if (failure != null && !needMeta)
                  Text(
                    failure is NeedsInternetFailure
                        ? AdsManageStrings.manageOffline.tr()
                        : adsFailureText(failure),
                    key: const ValueKey<String>('ads_connect_failure'),
                    style: t.body.copyWith(color: c.danger),
                  ),
                if (needMeta) ...<Widget>[
                  Text(
                    failure != null && _needsMeta(failure)
                        ? adsFailureText(failure)
                        : AdsManageStrings.connectNeedMeta.tr(),
                    key: const ValueKey<String>('ads_connect_need_meta'),
                    style: t.body,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      key: const ValueKey<String>('ads_open_meta'),
                      label: AdsManageStrings.connectOpenMeta.tr(),
                      onPressed: widget.onOpenMeta,
                    ),
                  ),
                ] else
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      key: const ValueKey<String>('ads_choose_accounts'),
                      label:
                          (widget.connected.isEmpty
                                  ? AdsManageStrings.connectChoose
                                  : AdsManageStrings.connectChange)
                              .tr(),
                      variant: widget.connected.isEmpty
                          ? AppButtonVariant.primary
                          : AppButtonVariant.secondary,
                      isLoading: st.choicesLoading,
                      onPressed: st.choicesLoading ? null : cubit.loadChoices,
                    ),
                  ),
                if (o != null && o.hasToken && widget.connected.isNotEmpty)
                  muted(
                    (o.canManage ? AdsManageStrings.capManage : AdsManageStrings.capReadOnly).tr(),
                  ),
              ] else ...<Widget>[
                if (choices.accounts.isEmpty)
                  Text(AdsManageStrings.connectNone.tr(), style: t.body)
                else
                  for (final AvailableAdAccount a in choices.accounts)
                    AppCheckbox(
                      key: ValueKey<String>('ads_pick_${a.metaAccountId}'),
                      value: st.picked.contains(a.metaAccountId),
                      label: AdsManageStrings.connectAccountLine.tr(
                        args: <String>[a.name, a.currency],
                      ),
                      description: <String>[
                        a.timezoneName,
                        if (a.problem != null && _problems[a.problem] != null)
                          _problems[a.problem]!.tr(),
                      ].join(' · '),
                      disabledReason: a.selectable || a.problem == null
                          ? null
                          : (_problems[a.problem] ?? AdsManageStrings.errOther).tr(),
                      onChanged: a.selectable && !st.busy
                          ? (_) => cubit.togglePick(a.metaAccountId)
                          : null,
                    ),
                muted(
                  (choices.canManage ? AdsManageStrings.capManage : AdsManageStrings.capReadOnly)
                      .tr(),
                ),
                if (!choices.canEvents) muted(AdsManageStrings.capEventsOff.tr()),
                if (st.picked.length > 5)
                  Text(
                    AdsManageStrings.errTooMany.tr(),
                    style: t.caption.copyWith(color: c.danger),
                  ),
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('ads_save_accounts'),
                      label: AdsManageStrings.connectSave.tr(),
                      isLoading: st.busy,
                      disabledReason: st.picked.isEmpty
                          ? AdsManageStrings.connectPickOne.tr()
                          : null,
                      onPressed: st.busy || st.picked.isEmpty || st.picked.length > 5
                          ? null
                          : _save,
                    ),
                    AppButton(
                      label: CommonStrings.cancel.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: st.busy ? null : cubit.closeChoices,
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
