import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_web_view_page.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';

/// Settings › Websites › QR codes (specs/024 T042): the codes with their scans, a new code (a name and a page), the
/// code itself in the app's web page (the Worker's SVG; the page has "open in browser" to print or save), copy the link,
/// rename, and retire or restore with a confirm. Writes need `sites.edit` and a connection.
class SiteQrTab extends StatefulWidget {
  const SiteQrTab({required this.overview, required this.online, super.key});

  final SiteOverview overview;
  final bool online;

  @override
  State<SiteQrTab> createState() => _SiteQrTabState();
}

/// The scan counts are read when the tab opens, when the app comes back to the front and on "Refresh", so a scan made
/// while the screen stayed open shows up (QA2 F68).
class _SiteQrTabState extends State<SiteQrTab> with WidgetsBindingObserver {
  SiteOverview get overview => widget.overview;
  bool get online => widget.online;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The first read of the screen is still on its way; a second one only when the list is already there.
    final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
    if (cubit.state.qr != null) {
      cubit.loadQr();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<SiteGrowthCubit>().loadQr();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SiteGrowthCubit, SiteGrowthState>(
      builder: (BuildContext context, SiteGrowthState s) {
        final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
        final List<SiteQr>? list = s.qr;
        final bool can = cubit.canEdit && online && overview.asOf == null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            Text(
              SitesStrings.qrIntro.tr(),
              style: context.type.body.copyWith(color: context.colors.textSecondary),
            ),
            Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                if (s.qrAt != null)
                  Expanded(
                    child: Text(
                      SitesStrings.qrUpdated.tr(
                        args: <String>[DateFormat.jm(context.locale.languageCode).format(s.qrAt!)],
                      ),
                      key: const ValueKey<String>('sites_qr_updated'),
                      style: context.type.caption.copyWith(color: context.colors.textMuted),
                    ),
                  )
                else
                  const Spacer(),
                AppButton(
                  key: const ValueKey<String>('sites_qr_refresh'),
                  label: SitesStrings.qrRefresh.tr(),
                  icon: AppIcons.reload,
                  variant: AppButtonVariant.ghost,
                  onPressed: online ? cubit.loadQr : null,
                  disabledReason: online ? null : SettingsStrings.needsInternetHint.tr(),
                ),
              ],
            ),
            if (cubit.canEdit)
              _NewCode(
                pages: basePages(overview.pages),
                lang: context.locale.languageCode,
                enabled: can && s.busy != GrowthBusy.write,
                busy: s.busy == GrowthBusy.write,
                online: online,
              ),
            if (list == null && s.qrFailure == null)
              const AppSkeleton(rows: 3)
            else if (list == null)
              AppErrorState(
                message: SitesStrings.qrFailed.tr(),
                retryLabel: SitesStrings.retry.tr(),
                onRetry: cubit.loadQr,
              )
            else if (list.isEmpty)
              AppEmptyState(
                key: const ValueKey<String>('sites_qr_empty'),
                icon: AppIcons.language,
                title: SitesStrings.qrNoneTitle.tr(),
                body: SitesStrings.qrNoneBody.tr(),
              )
            else
              AppSection(
                key: const ValueKey<String>('sites_qr_list'),
                title: SitesStrings.qrTitle.tr(),
                icon: AppIcons.language,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final SiteQr q in list)
                      _QrRow(qr: q, pages: overview.pages, can: can && s.busy == null),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _NewCode extends StatefulWidget {
  const _NewCode({
    required this.pages,
    required this.lang,
    required this.enabled,
    required this.busy,
    required this.online,
  });

  final List<SitePage> pages;
  final String lang;
  final bool enabled;
  final bool busy;
  final bool online;

  @override
  State<_NewCode> createState() => _NewCodeState();
}

class _NewCodeState extends State<_NewCode> {
  final TextEditingController _name = TextEditingController();
  SitePage? _page;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create(SiteGrowthCubit cubit) async {
    final SitePage? p = _page ?? (widget.pages.isEmpty ? null : widget.pages.first);
    if (p == null || _name.text.trim().isEmpty) {
      return;
    }
    if (await cubit.createQr(name: _name.text, pageSlug: p.slug)) {
      _name.clear();
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
    final SitePage? page = _page ?? (widget.pages.isEmpty ? null : widget.pages.first);
    final bool ready = widget.enabled && page != null && _name.text.trim().isNotEmpty;
    return AppSection(
      key: const ValueKey<String>('sites_qr_new'),
      title: SitesStrings.qrNew.tr(),
      icon: AppIcons.add,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('sites_qr_name'),
            controller: _name,
            label: SitesStrings.qrName.tr(),
            placeholder: SitesStrings.qrNameHint.tr(),
            maxLength: 60,
            onChanged: (String _) => setState(() {}),
          ),
          if (widget.pages.isEmpty)
            Text(
              SitesStrings.qrNoPages.tr(),
              style: context.type.caption.copyWith(color: context.colors.textMuted),
            )
          else
            AppSelect<SitePage>(
              key: const ValueKey<String>('sites_qr_page'),
              label: SitesStrings.qrPage.tr(),
              items: widget.pages,
              labelOf: (SitePage p) => p.titleIn(widget.lang),
              value: page,
              placeholder: SitesStrings.qrPage.tr(),
              onChanged: (SitePage p) => setState(() => _page = p),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('sites_qr_create'),
              label: SitesStrings.qrCreate.tr(),
              icon: AppIcons.add,
              isLoading: widget.busy,
              onPressed: ready ? () => _create(cubit) : null,
              disabledReason: widget.online ? null : SettingsStrings.needsInternetHint.tr(),
            ),
          ),
        ],
      ),
    );
  }
}

class _QrRow extends StatelessWidget {
  const _QrRow({required this.qr, required this.pages, required this.can});

  final SiteQr qr;
  final List<SitePage> pages;
  final bool can;

  Future<void> _show(BuildContext context) async {
    final Uri? u = Uri.tryParse(qr.svgUrl);
    if (u != null) {
      await AppWebViewPage.open(context, url: u, title: SitesStrings.qrViewTitle.tr());
    }
  }

  Future<void> _rename(BuildContext context, SiteGrowthCubit cubit) async {
    final String? name = await showAppDialog<String>(
      context,
      builder: (BuildContext d) => _RenameDialog(initial: qr.name),
    );
    if (name != null && name.trim().isNotEmpty && name.trim() != qr.name) {
      await cubit.renameQr(qr, name);
    }
  }

  Future<void> _retire(BuildContext context, SiteGrowthCubit cubit) async {
    final bool retire = !qr.retired;
    final bool ok = await showAppConfirm(
      context,
      title: (retire ? SitesStrings.qrRetireTitle : SitesStrings.qrRestoreTitle).tr(),
      body: (retire ? SitesStrings.qrRetireBody : SitesStrings.qrRestoreBody).tr(),
      confirmLabel: (retire ? SitesStrings.qrRetire : SitesStrings.qrRestore).tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: retire,
    );
    if (ok) {
      await cubit.retireQr(qr, retired: retire);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
    final AppColors c = context.colors;
    final NumberFormat n = NumberFormat.decimalPattern(context.locale.languageCode);
    final String lang = context.locale.languageCode;
    final SitePage? page = pages.where((SitePage p) => p.slug == qr.pageSlug).firstOrNull;
    final String hint = SettingsStrings.needsInternetHint.tr();
    return Container(
      key: ValueKey<String>('sites_qr_${qr.id}'),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Text(qr.name, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
              ),
              AppStatusChip(
                label: (qr.retired ? SitesStrings.qrRetiredChip : SitesStrings.qrActiveChip).tr(),
                tone: qr.retired ? AppTone.neutral : AppTone.success,
              ),
            ],
          ),
          Text(
            '${page?.titleIn(lang) ?? qr.pageSlug}  ·  '
            '${SitesStrings.qrScans.counted(qr.scans, args: <String>[n.format(qr.scans), n.format(qr.scans30d)])}',
            style: context.type.caption.copyWith(color: c.textSecondary),
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: ValueKey<String>('sites_qr_show_${qr.id}'),
                label: SitesStrings.qrShow.tr(),
                icon: AppIcons.printer,
                variant: AppButtonVariant.secondary,
                onPressed: qr.svgUrl.isEmpty ? null : () => _show(context),
              ),
              AppButton(
                key: ValueKey<String>('sites_qr_copy_${qr.id}'),
                label: SitesStrings.qrCopy.tr(),
                icon: AppIcons.copy,
                variant: AppButtonVariant.ghost,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: qr.url));
                  if (context.mounted) {
                    AppToast.show(context, message: SitesStrings.qrCopied.tr());
                  }
                },
              ),
              if (cubit.canEdit) ...<Widget>[
                AppButton(
                  key: ValueKey<String>('sites_qr_rename_${qr.id}'),
                  label: SitesStrings.qrRename.tr(),
                  icon: AppIcons.edit,
                  variant: AppButtonVariant.ghost,
                  onPressed: can ? () => _rename(context, cubit) : null,
                  disabledReason: can ? null : hint,
                ),
                AppButton(
                  key: ValueKey<String>('sites_qr_retire_${qr.id}'),
                  label: (qr.retired ? SitesStrings.qrRestore : SitesStrings.qrRetire).tr(),
                  icon: qr.retired ? AppIcons.undo : AppIcons.eyeOff,
                  variant: AppButtonVariant.ghost,
                  onPressed: can ? () => _retire(context, cubit) : null,
                  disabledReason: can ? null : hint,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: SitesStrings.qrRename.tr(),
      body: AppTextField(
        key: const ValueKey<String>('sites_qr_rename_field'),
        controller: _c,
        label: SitesStrings.qrName.tr(),
        maxLength: 60,
        autofocus: true,
        onSubmitted: (String v) => Navigator.of(context).pop(v),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('sites_qr_rename_ok'),
          label: CommonStrings.save.tr(),
          onPressed: () => Navigator.of(context).pop(_c.text),
        ),
      ],
    );
  }
}
