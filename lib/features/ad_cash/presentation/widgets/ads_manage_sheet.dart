import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/ads_manage_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/entities/ads_manager.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ads_manager_cubit.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// The words of a failed ads action: the server's code in plain language, "needs the internet", or the general line.
String adsFailureText(Failure f) => (f is AdsActionFailure ? f.shownKey : f.messageKey).tr();

/// Campaign controls (specs/029 US4, `AppSideSheet` 640): every campaign and ad set of the connected accounts with
/// its real state at Meta, Pause / Resume and "Change budget" (each asks first and is recorded with the member's
/// name), "Update spend now", the leads from ad forms, and the log of changes made from here. Online only; a
/// sample clinic changes nothing at Meta. Needs an [AdsManagerCubit].
class AdsManageSheet extends StatefulWidget {
  const AdsManageSheet({
    required this.figures,
    required this.clinicCurrency,
    required this.onOpenAdsManager,
    this.focusMetaId,
    super.key,
  });

  /// The period's figures per campaign or ad set (`level:metaId`), from the report on this PC.
  final Map<String, AdFigures> figures;
  final String clinicCurrency;

  /// Opens Ads Manager in the browser on the given ad account.
  final ValueChanged<String?> onOpenAdsManager;

  /// The campaign an advice pointed at: it is listed first.
  final String? focusMetaId;

  static Future<void> show(
    BuildContext context, {
    required AdsManagerCubit cubit,
    required Map<String, AdFigures> figures,
    required String clinicCurrency,
    required ValueChanged<String?> onOpenAdsManager,
    String? focusMetaId,
  }) => showAppSideSheet<void>(
    context,
    width: 640,
    builder: (_) => BlocProvider<AdsManagerCubit>.value(
      value: cubit,
      child: AdsManageSheet(
        figures: figures,
        clinicCurrency: clinicCurrency,
        onOpenAdsManager: onOpenAdsManager,
        focusMetaId: focusMetaId,
      ),
    ),
  );

  @override
  State<AdsManageSheet> createState() => _AdsManageSheetState();
}

class _AdsManageSheetState extends State<AdsManageSheet> {
  @override
  void initState() {
    super.initState();
    final AdsManagerCubit cubit = context.read<AdsManagerCubit>();
    cubit.loadStructure();
    cubit.loadOverview();
  }

  void _toast(String message, {AppTone tone = AppTone.success}) =>
      AppToast.show(context, message: message, tone: tone);

  void _answer(Failure? f, {required bool sample, String? accountId}) {
    if (!mounted) {
      return;
    }
    if (f == null) {
      _toast((sample ? AdsManageStrings.doneSample : AdsManageStrings.done).tr());
      return;
    }
    final bool link = f is AdsActionFailure && f.needsAdsManager;
    AppToast.show(
      context,
      message: adsFailureText(f),
      tone: AppTone.danger,
      duration: const Duration(seconds: 8),
      actionLabel: link ? AdsManageStrings.openAdsManager.tr() : null,
      onAction: link ? () => widget.onOpenAdsManager(accountId) : null,
    );
  }

  Future<void> _toggle(AdNode n) async {
    final bool on = !n.isOn;
    final bool ok = await showAppConfirm(
      context,
      title: (on ? AdsManageStrings.resumeConfirmTitle : AdsManageStrings.pauseConfirmTitle).tr(
        args: <String>[n.name],
      ),
      body: (on ? AdsManageStrings.resumeConfirmBody : AdsManageStrings.pauseConfirmBody).tr(),
      confirmLabel: (on ? AdsManageStrings.resume : AdsManageStrings.pause).tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (!ok || !mounted) {
      return;
    }
    final (Failure? f, bool sample) = await context.read<AdsManagerCubit>().setStatus(n, on: on);
    _answer(f, sample: sample, accountId: n.metaAccountId);
  }

  Future<void> _budget(AdNode n) async {
    final int now = n.dailyBudgetMinor!;
    String m(int v) => AdCashFormat.money(v, n.currency);
    final int? next = await showAppDialog<int>(
      context,
      builder: (BuildContext dialog) => _BudgetDialog(node: n),
    );
    if (next == null || next == now || !mounted) {
      return;
    }
    final bool ok = await showAppConfirm(
      context,
      title: AdsManageStrings.budgetConfirmTitle.tr(),
      body: AdsManageStrings.budgetConfirmBody.tr(
        args: <String>[n.name, m(now), m(next), m(next * 30)],
      ),
      confirmLabel: AdsManageStrings.budgetChange.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (!ok || !mounted) {
      return;
    }
    final (Failure? f, bool sample) = await context.read<AdsManagerCubit>().setDailyBudget(n, next);
    _answer(f, sample: sample, accountId: n.metaAccountId);
  }

  static (String, AppTone) _status(AdNode n) {
    if (!n.isOn) {
      return (AdsManageStrings.statusPaused, AppTone.neutral);
    }
    return switch (n.effectiveStatus) {
      'ACTIVE' => (AdsManageStrings.statusRunning, AppTone.success),
      'CAMPAIGN_PAUSED' || 'ADSET_PAUSED' => (AdsManageStrings.statusParentPaused, AppTone.neutral),
      'PENDING_REVIEW' ||
      'IN_PROCESS' ||
      'PREAPPROVED' ||
      'PENDING_BILLING_INFO' => (AdsManageStrings.statusReview, AppTone.info),
      _ => (AdsManageStrings.statusIssue, AppTone.warning),
    };
  }

  Widget _node(AdNode n, AdStructure s, bool busy) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final (String statusKey, AppTone tone) = _status(n);
    final AdFigures? f = widget.figures['${n.level}:${n.metaId}'];
    final String budget = n.dailyBudgetMinor != null
        ? AdsManageStrings.budgetDaily.tr(
            args: <String>[AdCashFormat.money(n.dailyBudgetMinor!, n.currency)],
          )
        : (n.hasLifetimeBudget ? AdsManageStrings.budgetLifetime : AdsManageStrings.budgetElsewhere)
              .tr();
    final bool child = n.level == 'adset';
    return Padding(
      key: ValueKey<String>('ads_node_${n.level}_${n.metaId}'),
      padding: EdgeInsetsDirectional.only(start: child ? AppSizes.s24 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s4,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Text(
                  n.name,
                  style: child ? t.body : t.bodyStrong,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppStatusChip(label: statusKey.tr(), tone: tone),
            ],
          ),
          Text(
            <String>[
              budget,
              if (f != null && f.spendMinor > 0)
                '${AdCashFormat.money(f.spendMinor, n.currency)} → '
                    '${AdCashFormat.money(f.paid90Minor, widget.clinicCurrency)}'
                    '${f.roasX1000 == null ? '' : ' (${AdCashFormat.roas(f.roasX1000!)})'}',
            ].join(' · '),
            style: t.caption.copyWith(color: c.textSecondary),
          ),
          if (s.canManage)
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                AppButton(
                  key: ValueKey<String>('ads_toggle_${n.metaId}'),
                  label: (n.isOn ? AdsManageStrings.pause : AdsManageStrings.resume).tr(),
                  icon: n.isOn ? AppIcons.paused : AppIcons.play,
                  variant: AppButtonVariant.secondary,
                  onPressed: busy ? null : () => _toggle(n),
                ),
                if (n.dailyBudgetMinor != null)
                  AppButton(
                    key: ValueKey<String>('ads_budget_${n.metaId}'),
                    label: AdsManageStrings.budgetChange.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: busy ? null : () => _budget(n),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  List<Widget> _nodes(AdStructure s, bool busy) {
    final List<AdNode> campaigns = <AdNode>[
      for (final AdNode n in s.nodes)
        if (n.level == 'campaign') n,
    ];
    // The advice's campaign first, then running before paused, then by name.
    campaigns.sort((AdNode a, AdNode b) {
      int rank(AdNode n) => n.metaId == widget.focusMetaId ? 0 : (n.isOn ? 1 : 2);
      final int r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.name.compareTo(b.name);
    });
    final AppColors c = context.colors;
    return <Widget>[
      for (final AdNode camp in campaigns) ...<Widget>[
        _node(camp, s, busy),
        for (final AdNode n in s.nodes)
          if (n.level == 'adset' && n.parentMetaId == camp.metaId) _node(n, s, busy),
        Container(height: 1, color: c.border),
      ],
    ];
  }

  String _logLine(AdActionEntry a, String ccy) {
    String m(String? v) {
      final int? minor = int.tryParse(v ?? '');
      return minor == null ? AppFormat.emptyValue : AdCashFormat.money(minor, ccy);
    }

    return switch (a.action) {
      'pause' => AdsManageStrings.logPause.tr(args: <String>[a.name]),
      'resume' => AdsManageStrings.logResume.tr(args: <String>[a.name]),
      _ => AdsManageStrings.logBudget.tr(args: <String>[a.name, m(a.fromValue), m(a.toValue)]),
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    return BlocBuilder<AdsManagerCubit, AdsManagerState>(
      builder: (BuildContext context, AdsManagerState st) {
        final AdsManagerCubit cubit = context.read<AdsManagerCubit>();
        final AdStructure? s = st.structure;
        final AdsOverview? o = st.overview;
        final String? firstAccount = s == null || s.nodes.isEmpty
            ? null
            : s.nodes.first.metaAccountId;
        return AppSideSheet(
          key: const ValueKey<String>('ads_manage_sheet'),
          title: AdsManageStrings.manageOpen.tr(),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(
                AdsManageStrings.manageIntro.tr(),
                style: t.body.copyWith(color: c.textSecondary),
              ),
              if (s?.sample ?? false)
                AppBanner(
                  key: const ValueKey<String>('ads_manage_sample'),
                  message: AdsManageStrings.manageSample.tr(),
                  icon: AppIcons.sampleData,
                  fg: c.info,
                  bg: c.infoSoft,
                ),
              if (s != null && !s.canManage)
                AppBanner(
                  message: AdsManageStrings.manageReadOnly.tr(),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  AppButton(
                    key: const ValueKey<String>('ads_sync_now'),
                    label: AdsManageStrings.syncNow.tr(),
                    help: AdsManageStrings.syncNowHelp.tr(),
                    variant: AppButtonVariant.secondary,
                    isLoading: st.busy,
                    onPressed: st.busy
                        ? null
                        : () async {
                            final Failure? f = await cubit.syncNow();
                            if (!mounted) {
                              return;
                            }
                            f == null
                                ? _toast(AdsManageStrings.syncDone.tr())
                                : _answer(f, sample: false);
                          },
                  ),
                  AppButton(
                    label: AdsManageStrings.refresh.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: st.structureLoading ? null : cubit.loadStructure,
                  ),
                  AppButton(
                    key: const ValueKey<String>('ads_open_manager'),
                    label: AdsManageStrings.openAdsManager.tr(),
                    icon: AppIcons.openExternal,
                    variant: AppButtonVariant.ghost,
                    onPressed: () => widget.onOpenAdsManager(firstAccount),
                  ),
                ],
              ),
              if (s == null && st.structureLoading)
                const AppSkeleton(rows: 5)
              else if (s == null && st.structureFailure != null)
                AppErrorState(
                  message: st.structureFailure is NeedsInternetFailure
                      ? AdsManageStrings.manageOffline.tr()
                      : adsFailureText(st.structureFailure!),
                  retryLabel: AdsManageStrings.refresh.tr(),
                  onRetry: cubit.loadStructure,
                )
              else if (s != null && s.nodes.isEmpty)
                AppEmptyState(icon: AppIcons.megaphone, title: AdsManageStrings.manageEmpty.tr())
              else if (s != null)
                ..._nodes(s, st.busy),
              if (o != null) ...<Widget>[
                Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Flexible(child: Text(AdsManageStrings.leadsTitle.tr(), style: t.bodyStrong)),
                    AppInfoTip(
                      title: AdsManageStrings.leadsTitle.tr(),
                      body: AdsManageStrings.leadsHelp.tr(),
                    ),
                  ],
                ),
                if (!o.hasPage && o.mode == 'live')
                  Text(
                    AdsManageStrings.leadsNoPage.tr(),
                    style: t.caption.copyWith(color: c.textSecondary),
                  )
                else ...<Widget>[
                  Text(
                    AdsManageStrings.leadsLine.tr(
                      args: <String>['${o.leadSpeed.leads}', '${o.leadSpeed.waiting}'],
                    ),
                    key: const ValueKey<String>('ads_leads_line'),
                    style: t.body.copyWith(
                      color: o.leadSpeed.waiting > 0 ? c.warning : c.textPrimary,
                    ),
                  ),
                  if (o.leadSpeed.medianMinutes != null)
                    Text(
                      AdsManageStrings.leadsMedian.tr(
                        args: <String>['${o.leadSpeed.medianMinutes}'],
                      ),
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                  if (o.mode == 'live')
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        label: AdsManageStrings.leadsSync.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: st.busy
                            ? null
                            : () async {
                                final (Failure? f, int n) = await cubit.syncLeads();
                                if (!mounted) {
                                  return;
                                }
                                f == null
                                    ? _toast(AdsManageStrings.leadsSynced.tr(args: <String>['$n']))
                                    : _answer(f, sample: false);
                              },
                      ),
                    ),
                ],
                Text(AdsManageStrings.logTitle.tr(), style: t.bodyStrong),
                if (o.actions.isEmpty)
                  Text(
                    AdsManageStrings.logEmpty.tr(),
                    style: t.caption.copyWith(color: c.textSecondary),
                  )
                else
                  for (final AdActionEntry a in o.actions)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          spacing: AppSizes.s8,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                _logLine(
                                  a,
                                  s == null || s.nodes.isEmpty
                                      ? widget.clinicCurrency
                                      : s.nodes.first.currency,
                                ),
                                style: t.body,
                              ),
                            ),
                            if (a.state == 'refused')
                              AppStatusChip(
                                label: AdsManageStrings.logRefused.tr(),
                                tone: AppTone.danger,
                              ),
                            if (a.state == 'sample')
                              AppStatusChip(
                                label: AdsManageStrings.logSample.tr(),
                                tone: AppTone.info,
                              ),
                          ],
                        ),
                        Text(
                          AdsManageStrings.logBy.tr(
                            args: <String>[
                              a.memberName ?? AppFormat.emptyValue,
                              AppFormat.dateTime(a.at, lang),
                            ],
                          ),
                          style: t.caption.copyWith(color: c.textSecondary),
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

/// Asks the new daily budget; pops it in minor units, or nothing.
class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.node});

  final AdNode node;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late Money? _value = Money(widget.node.dailyBudgetMinor!, CurrencyCode.of(widget.node.currency));
  String? _error;

  void _save() {
    final int now = widget.node.dailyBudgetMinor!;
    final int? v = _value?.minor;
    if (v == null || v <= 0) {
      setState(() => _error = AdsManageStrings.budgetInvalid.tr());
      return;
    }
    if (v > now * 3) {
      setState(() => _error = AdsManageStrings.errBudgetTooBig.tr());
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final AdNode n = widget.node;
    final CurrencyCode ccy = CurrencyCode.of(n.currency);
    return AppDialog(
      title: AdsManageStrings.budgetDialogTitle.tr(args: <String>[n.name]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            AdsManageStrings.budgetNow.tr(
              args: <String>[AdCashFormat.money(n.dailyBudgetMinor!, n.currency)],
            ),
          ),
          AppMoneyField(
            key: const ValueKey<String>('ads_budget_field'),
            currency: ccy,
            initial: Money(n.dailyBudgetMinor!, ccy),
            label: AdsManageStrings.budgetNew.tr(),
            help: AdsManageStrings.budgetNewHelp.tr(),
            autofocus: true,
            onChanged: (Money? m) => setState(() {
              _value = m;
              _error = null;
            }),
            onSubmitted: (Money? m) {
              _value = m;
              _save();
            },
          ),
          if (_error != null)
            Text(_error!, style: context.type.caption.copyWith(color: context.colors.danger)),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('ads_budget_save'),
          label: AdsManageStrings.budgetChange.tr(),
          onPressed: _save,
        ),
      ],
    );
  }
}
