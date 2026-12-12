import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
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
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';
import 'package:synapse/features/sites/domain/sites_config.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';
import 'package:synapse/features/sites/presentation/manager/sites_cubit.dart';
import 'package:synapse/features/sites/presentation/widgets/site_ab_card.dart';
import 'package:synapse/features/sites/presentation/widgets/site_hints.dart';
import 'package:synapse/features/sites/presentation/widgets/site_problems.dart';
import 'package:synapse/features/sites/presentation/widgets/site_qr_tab.dart';
import 'package:synapse/features/sites/presentation/widgets/site_report_tab.dart';
import 'package:synapse/features/sites/presentation/widgets/site_tracking_tab.dart';

/// Settings › Websites (specs/024 US1, US4): no website yet → pick an address and a design; a website →
/// its address, state, languages, Preview and Publish, versions and the last 30 days' numbers. Online only:
/// the actions are off, with the usual hint, while the PC cannot reach the server.
class SitesScreen extends StatelessWidget {
  const SitesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<SitesCubit, SitesState>(
      // A refusal of Edit / Preview / Publish is said next to the button too, not only in the banner on top.
      listenWhen: (SitesState a, SitesState b) => _newFailure(a.failure, b.failure),
      listener: (BuildContext context, SitesState s) =>
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger),
      child: _screen(),
    );
  }

  Widget _screen() {
    return BlocConsumer<SitesCubit, SitesState>(
      listenWhen: (SitesState a, SitesState b) => a.doneCount != b.doneCount && b.done != null,
      listener: (BuildContext context, SitesState s) =>
          AppToast.show(context, message: s.done!.tr(args: s.doneArgs)),
      builder: (BuildContext context, SitesState s) {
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
              title: SitesStrings.title.tr(),
              help: SitesStrings.titleHelp.tr(),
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

/// A refusal that is new and worth a toast (a typed field has its own message under the field).
bool _newFailure(Failure? before, Failure? after) =>
    after != null && after is! ValidationFailure && after != before;

class _Body extends StatelessWidget {
  const _Body({required this.s, required this.online});

  final SitesState s;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final SitesCubit cubit = context.read<SitesCubit>();
    final SiteOverview? o = s.overview;
    if (!s.loaded) {
      return const Padding(padding: EdgeInsets.all(AppSizes.s16), child: AppSkeleton(rows: 4));
    }
    if (o == null) {
      return AppErrorState(
        message: (s.failure?.messageKey ?? SitesStrings.loadFailed).tr(),
        retryLabel: SitesStrings.retry.tr(),
        onRetry: cubit.start,
      );
    }
    final AppColors c = context.colors;
    final Failure? failure = s.failure;
    final Site? site = o.site;
    final String lang = context.locale.languageCode;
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
              if (o.asOf != null)
                AppBanner(
                  key: const ValueKey<String>('sites_as_of'),
                  message:
                      '${SitesStrings.offlineView.tr()} '
                      '${SitesStrings.asOf.tr(args: <String>[DateFormat.yMMMd(lang).add_jm().format(o.asOf!)])}',
                  icon: AppIcons.syncOffline,
                  fg: c.info,
                  bg: c.infoSoft,
                ),
              if (failure != null && failure is! ValidationFailure)
                AppBanner(
                  key: const ValueKey<String>('sites_failure'),
                  message: failure.messageKey.tr(),
                  icon: failure is NeedsInternetFailure ? AppIcons.info : AppIcons.warning,
                  fg: failure is NeedsInternetFailure ? c.info : c.warning,
                  bg: failure is NeedsInternetFailure ? c.infoSoft : c.warningSoft,
                ),
              if (failure is SitesFailure) SiteProblems(failure: failure),
              if (!online)
                Text(
                  SettingsStrings.needsInternetHint.tr(),
                  key: const ValueKey<String>('sites_offline_hint'),
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
              if (site == null)
                o.canEdit
                    ? _CreateSection(s: s, o: o, online: online)
                    : AppEmptyState(
                        key: const ValueKey<String>('sites_none'),
                        icon: AppIcons.language,
                        title: SitesStrings.noSiteView.tr(),
                      )
              else ...<Widget>[
                if (!o.canEdit && !o.canPublish)
                  Text(
                    SitesStrings.viewOnly.tr(),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                _SiteTabs(s: s, site: site, o: o, online: online),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum _SiteTab { site, report, qr, tracking }

/// The website's page is split in tabs (specs/024 US6): the address and versions, the results, the QR codes and the
/// tracking. Reads of the growth tabs are made once by [SiteGrowthCubit]; a refusal of a write is shown above the tabs.
class _SiteTabs extends StatefulWidget {
  const _SiteTabs({required this.s, required this.site, required this.o, required this.online});

  final SitesState s;
  final Site site;
  final SiteOverview o;
  final bool online;

  @override
  State<_SiteTabs> createState() => _SiteTabsState();
}

class _SiteTabsState extends State<_SiteTabs> {
  _SiteTab _tab = _SiteTab.site;

  static String _label(_SiteTab t) => switch (t) {
    _SiteTab.site => SitesStrings.tabSite,
    _SiteTab.report => SitesStrings.tabReport,
    _SiteTab.qr => SitesStrings.tabQr,
    _SiteTab.tracking => SitesStrings.tabTracking,
  };

  @override
  Widget build(BuildContext context) {
    final SitesState s = widget.s;
    final Site site = widget.site;
    final SiteOverview o = widget.o;
    final bool online = widget.online;
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppTabs<_SiteTab>(
          key: const ValueKey<String>('sites_tabs'),
          tabs: <AppTab<_SiteTab>>[
            for (final _SiteTab t in _SiteTab.values)
              AppTab<_SiteTab>(value: t, label: _label(t).tr()),
          ],
          value: _tab,
          onChanged: (_SiteTab t) => setState(() => _tab = t),
        ),
        BlocListener<SiteGrowthCubit, SiteGrowthState>(
          listenWhen: (SiteGrowthState a, SiteGrowthState b) => _newFailure(a.failure, b.failure),
          listener: (BuildContext context, SiteGrowthState g) =>
              AppToast.show(context, message: g.failure!.messageKey.tr(), tone: AppTone.danger),
          child: BlocConsumer<SiteGrowthCubit, SiteGrowthState>(
            listenWhen: (SiteGrowthState a, SiteGrowthState b) =>
                a.doneCount != b.doneCount && b.done != null,
            listener: (BuildContext context, SiteGrowthState g) =>
                AppToast.show(context, message: g.done!.tr(args: g.doneArgs)),
            builder: (BuildContext context, SiteGrowthState g) {
              final Failure? f = g.failure;
              return f == null
                  ? const SizedBox.shrink()
                  : AppBanner(
                      key: const ValueKey<String>('sites_growth_failure'),
                      message: f.messageKey.tr(),
                      icon: f is NeedsInternetFailure ? AppIcons.info : AppIcons.warning,
                      fg: f is NeedsInternetFailure ? c.info : c.warning,
                      bg: f is NeedsInternetFailure ? c.infoSoft : c.warningSoft,
                    );
            },
          ),
        ),
        ...switch (_tab) {
          _SiteTab.site => <Widget>[
            _AddressSection(s: s, site: site, online: online, o: o),
            SiteBookingHint(overview: o),
            SiteAbCard(overview: o, online: online),
            _LanguagesSection(s: s, site: site, o: o, online: online),
            _NumbersSection(numbers: site.numbers, formState: site.formState),
            _VersionsSection(s: s, site: site, o: o, online: online),
            SiteAiQuotaLine(quota: s.aiQuota),
          ],
          _SiteTab.report => <Widget>[
            SiteReportTab(siteUrl: site.url, onMakeQr: () => setState(() => _tab = _SiteTab.qr)),
          ],
          _SiteTab.qr => <Widget>[SiteQrTab(overview: o, online: online)],
          _SiteTab.tracking => <Widget>[SiteTrackingTab(overview: o, online: online)],
        },
      ],
    );
  }
}

/// A design as a card: its name and one line about it (the server's line, else the app's own). [selected] gets
/// the primary border.
class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.selected, required this.onPressed});

  final SiteTemplate template;
  final bool selected;
  final VoidCallback onPressed;

  static String describe(SiteTemplate t, String lang) =>
      t.descriptionIn(lang) ?? _localLine(t).tr();

  static String _localLine(SiteTemplate t) => switch (t.key) {
    'general' => SitesStrings.tplGeneral,
    'dental' => SitesStrings.tplDental,
    'landing_offer' => SitesStrings.tplLanding,
    _ => SitesStrings.tplOther,
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rMd,
      semanticLabel: template.nameIn(context.locale.languageCode),
      builder: (BuildContext context, PressState state) => Container(
        key: ValueKey<String>('sites_template_${template.key}'),
        padding: const EdgeInsets.all(AppSizes.s16),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(AppSizes.rMd),
          border: Border.all(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
        ),
        child: Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            Icon(
              selected ? AppIcons.checkCircle : AppIcons.language,
              size: 20,
              color: selected ? c.primary : c.textMuted,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Text(
                    template.nameIn(context.locale.languageCode),
                    style: t.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    describe(template, context.locale.languageCode),
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateCards extends StatelessWidget {
  const _TemplateCards({required this.templates, required this.selected, required this.onSelect});

  final List<SiteTemplate> templates;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        for (final SiteTemplate t in templates)
          _TemplateCard(template: t, selected: t.key == selected, onPressed: () => onSelect(t.key)),
      ],
    );
  }
}

/// No website yet: the address (checked as typed, then by the server) and the design.
class _CreateSection extends StatefulWidget {
  const _CreateSection({required this.s, required this.o, required this.online});

  final SitesState s;
  final SiteOverview o;
  final bool online;

  @override
  State<_CreateSection> createState() => _CreateSectionState();
}

class _CreateSectionState extends State<_CreateSection> {
  final TextEditingController _address = TextEditingController();
  String? _template;

  @override
  void initState() {
    super.initState();
    _template = widget.o.templates.isEmpty ? null : widget.o.templates.first.key;
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SitesCubit cubit = context.read<SitesCubit>();
    final AppColors c = context.colors;
    final Failure? f = widget.s.failure;
    final String? addressError = f is ValidationFailure && f.field == SitesFields.subdomain
        ? f.messageKey.tr()
        : null;
    final String typed = SitesCubit.cleanAddress(_address.text);
    final bool busy = widget.s.busy == SitesBusy.create;
    final bool can = widget.online && !busy && _template != null;
    return AppSection(
      key: const ValueKey<String>('sites_create'),
      title: SitesStrings.createTitle.tr(),
      description: SitesStrings.createIntro.tr(),
      icon: AppIcons.language,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('sites_address'),
            controller: _address,
            label: SitesStrings.addressLabel.tr(),
            placeholder: SitesStrings.addressHint.tr(),
            description: SitesStrings.addressHelp.tr(),
            errorText: addressError,
            ltr: true,
            maxLength: 40,
            suffix: Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSizes.s12),
              child: Text(
                SitesConfig.suffix,
                style: context.type.body.copyWith(color: c.textMuted),
              ),
            ),
            onChanged: (String _) {
              if (addressError != null) {
                cubit.clearFailure();
              }
              setState(() {});
            },
          ),
          if (typed.isNotEmpty)
            Text(
              SitesStrings.addressShows.tr(args: <String>[SitesConfig.host(typed)]),
              key: const ValueKey<String>('sites_address_preview'),
              textDirection: TextDirection.ltr,
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          AppInfoLabel(
            label: SitesStrings.templateTitle.tr(),
            description: SitesStrings.templateHelp.tr(),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
          _TemplateCards(
            templates: widget.o.templates,
            selected: _template,
            onSelect: (String k) => setState(() => _template = k),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('sites_create_action'),
              label: SitesStrings.createAction.tr(),
              icon: AppIcons.add,
              isLoading: busy,
              onPressed: can
                  ? () => cubit.create(address: _address.text, template: _template)
                  : null,
              disabledReason: widget.online ? null : SettingsStrings.needsInternetHint.tr(),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddressSection extends StatelessWidget {
  const _AddressSection({
    required this.s,
    required this.site,
    required this.o,
    required this.online,
  });

  final SitesState s;
  final Site site;
  final SiteOverview o;
  final bool online;

  static (String, AppTone) _state(SiteState st) => switch (st) {
    SiteState.draft => (SitesStrings.stateDraft, AppTone.neutral),
    SiteState.live => (SitesStrings.stateLive, AppTone.success),
    SiteState.takenDown => (SitesStrings.stateTakenDown, AppTone.danger),
  };

  Future<void> _switchTemplate(BuildContext context, SitesCubit cubit) async {
    String? picked = site.templateKey;
    bool keep = true;
    final String lang = context.locale.languageCode;
    final ({String key, bool keep})? chosen = await showAppDialog<({String key, bool keep})>(
      context,
      builder: (BuildContext d) => StatefulBuilder(
        builder: (BuildContext d, StateSetter set) => AppDialog(
          title: SitesStrings.switchTemplate.tr(),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(SitesStrings.switchBody.tr()),
              _TemplateCards(
                templates: o.templates,
                selected: picked,
                onSelect: (String k) => set(() => picked = k),
              ),
              if (picked == site.templateKey)
                Text(
                  SitesStrings.switchCurrent.tr(),
                  key: const ValueKey<String>('sites_switch_current'),
                  style: d.type.caption.copyWith(color: d.colors.textMuted),
                )
              else ...<Widget>[
                if (o.pages.isNotEmpty)
                  Column(
                    key: const ValueKey<String>('sites_switch_pages'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSizes.s4,
                    children: <Widget>[
                      Text(
                        SitesStrings.switchPages.tr(),
                        style: d.type.bodyStrong.copyWith(color: d.colors.textPrimary),
                      ),
                      for (final SitePage p in o.pages)
                        Text(
                          '• ${p.titleIn(lang)}${p.slug.isEmpty ? '' : '  (/${p.slug})'}',
                          style: d.type.caption.copyWith(color: d.colors.textSecondary),
                        ),
                    ],
                  ),
                AppCheckbox(
                  key: const ValueKey<String>('sites_switch_keep'),
                  value: keep,
                  label: SitesStrings.switchKeep.tr(),
                  description: SitesStrings.switchKeepHint.tr(),
                  onChanged: (bool v) => set(() => keep = v),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(d).pop(),
            ),
            AppButton(
              key: const ValueKey<String>('sites_switch_confirm'),
              label: SitesStrings.switchTemplate.tr(),
              onPressed: picked == null
                  ? null
                  : () => Navigator.of(d).pop((key: picked!, keep: keep)),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await cubit.applyTemplate(chosen.key, keepExtra: chosen.keep);
    }
  }

  Future<void> _unpublish(BuildContext context, SitesCubit cubit) async {
    final bool ok = await showAppConfirm(
      context,
      title: SitesStrings.unpublishTitle.tr(),
      body: SitesStrings.unpublishBody.tr(),
      confirmLabel: SitesStrings.unpublish.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (ok) {
      await cubit.unpublish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final SitesCubit cubit = context.read<SitesCubit>();
    final AppColors c = context.colors;
    final (String, AppTone) st = _state(site.state);
    final bool idle = s.busy == null;
    final String hint = SettingsStrings.needsInternetHint.tr();
    final bool behind = site.behindDraft || site.behindData;
    return AppSection(
      key: const ValueKey<String>('sites_address_section'),
      title: SitesStrings.addressTitle.tr(),
      icon: AppIcons.language,
      action: Wrap(
        spacing: AppSizes.s8,
        children: <Widget>[
          AppStatusChip(key: const ValueKey<String>('sites_state'), label: st.$1.tr(), tone: st.$2),
          if (site.formState != SiteFormState.open)
            AppStatusChip(
              key: const ValueKey<String>('sites_form_closed'),
              label:
                  (site.formState == SiteFormState.closedCap
                          ? SitesStrings.formClosedCap
                          : SitesStrings.formClosedAdmin)
                      .tr(),
              tone: AppTone.warning,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: SelectableText(
                  SitesConfig.host(site.subdomain),
                  key: const ValueKey<String>('sites_host'),
                  textDirection: TextDirection.ltr,
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
              ),
              AppIconButton(
                key: const ValueKey<String>('sites_copy'),
                icon: AppIcons.copy,
                tooltip: SitesStrings.copyAddress.tr(),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: site.url));
                  if (context.mounted) {
                    AppToast.show(context, message: SitesStrings.copied.tr());
                  }
                },
              ),
              AppButton(
                key: const ValueKey<String>('sites_open'),
                label: SitesStrings.openSite.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: site.state == SiteState.live ? cubit.openSite : null,
              ),
            ],
          ),
          if (site.liveVersion == null)
            Text(
              SitesStrings.notPublished.tr(),
              key: const ValueKey<String>('sites_not_published'),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          if (site.behindDraft)
            AppBanner(
              key: const ValueKey<String>('sites_behind_draft'),
              message: SitesStrings.behindDraft.tr(),
              icon: AppIcons.info,
              fg: c.info,
              bg: c.infoSoft,
            ),
          if (site.behindData)
            AppBanner(
              key: const ValueKey<String>('sites_behind_data'),
              message: SitesStrings.behindData.tr(),
              icon: AppIcons.info,
              fg: c.info,
              bg: c.infoSoft,
            ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('sites_preview'),
                label: SitesStrings.preview.tr(),
                variant: AppButtonVariant.secondary,
                icon: AppIcons.eye,
                isLoading: s.busy == SitesBusy.preview,
                onPressed: online && idle ? cubit.preview : null,
                disabledReason: online ? null : hint,
              ),
              if (o.canEdit)
                AppButton(
                  key: const ValueKey<String>('sites_edit'),
                  label: SitesStrings.editSite.tr(),
                  icon: AppIcons.edit,
                  isLoading: s.busy == SitesBusy.editor,
                  onPressed: online && idle && o.asOf == null ? cubit.edit : null,
                  disabledReason: online ? null : hint,
                  variant: AppButtonVariant.secondary,
                ),
              if (o.canPublish)
                AppButton(
                  key: const ValueKey<String>('sites_publish'),
                  label: SitesStrings.publish.tr(),
                  icon: AppIcons.send,
                  isLoading: s.busy == SitesBusy.publish,
                  onPressed: online && idle && o.asOf == null ? cubit.publish : null,
                  disabledReason: online ? null : hint,
                  variant: behind || site.liveVersion == null
                      ? AppButtonVariant.primary
                      : AppButtonVariant.secondary,
                ),
              if (o.canEdit && o.templates.isNotEmpty)
                AppButton(
                  key: const ValueKey<String>('sites_switch'),
                  label: SitesStrings.switchTemplate.tr(),
                  variant: AppButtonVariant.ghost,
                  isLoading: s.busy == SitesBusy.template,
                  onPressed: online && idle && o.asOf == null
                      ? () => _switchTemplate(context, cubit)
                      : null,
                  disabledReason: online ? null : hint,
                ),
              if (o.canPublish && site.state == SiteState.live)
                AppButton(
                  key: const ValueKey<String>('sites_unpublish'),
                  label: SitesStrings.unpublish.tr(),
                  variant: AppButtonVariant.ghost,
                  icon: AppIcons.eyeOff,
                  isLoading: s.busy == SitesBusy.unpublish,
                  onPressed: online && idle && o.asOf == null
                      ? () => _unpublish(context, cubit)
                      : null,
                  disabledReason: online ? null : hint,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LanguagesSection extends StatelessWidget {
  const _LanguagesSection({
    required this.s,
    required this.site,
    required this.o,
    required this.online,
  });

  final SitesState s;
  final Site site;
  final SiteOverview o;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final SitesCubit cubit = context.read<SitesCubit>();
    final bool can = o.canEdit && online && s.busy == null && o.asOf == null;
    void toggle(String code) {
      final List<String> extra = site.extraLangs.contains(code)
          ? site.extraLangs.where((String x) => x != code).toList()
          : <String>[...site.extraLangs, code];
      cubit.setLanguages(site.defaultLang, extra);
    }

    return AppSection(
      key: const ValueKey<String>('sites_languages'),
      title: SitesStrings.langTitle.tr(),
      description: SitesStrings.langHelp.tr(),
      icon: AppIcons.language,
      child: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        children: <Widget>[
          for (final SiteLanguage l in o.languages)
            AppChip(
              key: ValueKey<String>('sites_lang_${l.code}'),
              label: l.code == site.defaultLang
                  ? SitesStrings.langDefault.tr(args: <String>[l.name])
                  : l.name,
              selected: l.code == site.defaultLang || site.extraLangs.contains(l.code),
              onPressed: can && l.code != site.defaultLang ? () => toggle(l.code) : null,
            ),
        ],
      ),
    );
  }
}

class _NumbersSection extends StatelessWidget {
  const _NumbersSection({required this.numbers, required this.formState});

  final SiteNumbers numbers;
  final SiteFormState formState;

  @override
  Widget build(BuildContext context) {
    final NumberFormat f = NumberFormat.decimalPattern(context.locale.languageCode);
    final AppColors c = context.colors;
    final int? cap = numbers.cap;
    final double? share = numbers.capShare;
    final Color tone = share == null || share < 0.8
        ? c.primary
        : share < 1
        ? c.warning
        : c.danger;
    return AppSection(
      key: const ValueKey<String>('sites_numbers'),
      title: SitesStrings.numbersTitle.tr(),
      icon: AppIcons.reports,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              for (final (String, int) n in <(String, int)>[
                (SitesStrings.numVisits, numbers.visits),
                (SitesStrings.numFormOpens, numbers.formOpens),
                (SitesStrings.numRequests, numbers.requests),
                (SitesStrings.numLeads, numbers.leads),
              ])
                SizedBox(
                  width: 200,
                  child: AppKpiTile(label: n.$1.tr(), value: f.format(n.$2)),
                ),
            ],
          ),
          SizedBox(
            width: 412,
            child: AppKpiTile(
              key: const ValueKey<String>('sites_cap'),
              label: SitesStrings.capTitle.tr(),
              help: SitesStrings.capHelp.tr(),
              value: cap == null
                  ? f.format(numbers.monthRequests)
                  : SitesStrings.capOf.tr(
                      args: <String>[f.format(numbers.monthRequests), f.format(cap)],
                    ),
              footer: share == null
                  ? Text(
                      SitesStrings.capNone.tr(),
                      style: context.type.caption.copyWith(color: c.textMuted),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s4,
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppSizes.rMd),
                          child: LinearProgressIndicator(
                            key: const ValueKey<String>('sites_cap_meter'),
                            value: share,
                            minHeight: 8,
                            color: tone,
                            backgroundColor: c.surfaceSunken,
                            semanticsLabel: SitesStrings.capTitle.tr(),
                          ),
                        ),
                        if (formState == SiteFormState.closedCap)
                          Text(
                            SitesStrings.formClosedCap.tr(),
                            style: context.type.caption.copyWith(color: c.warning),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VersionsSection extends StatelessWidget {
  const _VersionsSection({
    required this.s,
    required this.site,
    required this.o,
    required this.online,
  });

  final SitesState s;
  final Site site;
  final SiteOverview o;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final SitesCubit cubit = context.read<SitesCubit>();
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final bool can = o.canPublish && online && s.busy == null && o.asOf == null;
    return AppSection(
      key: const ValueKey<String>('sites_versions'),
      title: SitesStrings.versionsTitle.tr(),
      icon: AppIcons.history,
      child: site.versions.isEmpty
          ? Text(
              SitesStrings.noVersions.tr(),
              style: context.type.body.copyWith(color: c.textMuted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final SiteVersion v in site.versions)
                  Container(
                    key: ValueKey<String>('sites_version_${v.number}'),
                    constraints: const BoxConstraints(minHeight: AppSizes.s48),
                    padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
                    child: Row(
                      spacing: AppSizes.s12,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                SitesStrings.versionRow.tr(args: <String>['${v.number}']),
                                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                              ),
                              if (v.publishedAt != null)
                                Text(
                                  v.by == null || v.by!.isEmpty
                                      ? DateFormat.yMMMd(lang).add_jm().format(v.publishedAt!)
                                      : SitesStrings.versionBy.tr(
                                          args: <String>[
                                            DateFormat.yMMMd(lang).add_jm().format(v.publishedAt!),
                                            v.by!,
                                          ],
                                        ),
                                  style: context.type.caption.copyWith(color: c.textSecondary),
                                ),
                            ],
                          ),
                        ),
                        if (v.number == site.liveVersion)
                          AppStatusChip(
                            key: const ValueKey<String>('sites_version_live'),
                            label: SitesStrings.versionLive.tr(),
                            tone: AppTone.success,
                          )
                        else if (o.canPublish)
                          AppButton(
                            key: ValueKey<String>('sites_rollback_${v.number}'),
                            label: SitesStrings.rollback.tr(),
                            variant: AppButtonVariant.ghost,
                            icon: AppIcons.undo,
                            isLoading: s.busy == SitesBusy.rollback,
                            onPressed: can ? () => cubit.rollback(v.number) : null,
                            disabledReason: online ? null : SettingsStrings.needsInternetHint.tr(),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
