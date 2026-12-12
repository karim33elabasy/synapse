import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/patient_files_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';
import 'package:synapse/features/patient_files/presentation/add_patient_file_dialog.dart';
import 'package:synapse/features/patient_files/presentation/before_after_view.dart';
import 'package:synapse/features/patient_files/presentation/patient_file_labels.dart';
import 'package:synapse/features/patient_files/presentation/patient_file_viewer.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';

/// How many files show before "Show all" (a picture is downloaded to be shown, so the first screen stays light).
const int patientFilesPreview = 8;

/// The person's files on the profile (specs/031 W-12): X-rays, photos, consent forms, lab slips, letters.
/// Gives itself its cubit; [canEdit] adds and removes (patients.edit or visits.record, and the licence).
class PatientFilesSection extends StatefulWidget {
  const PatientFilesSection({
    required this.contactId,
    required this.create,
    required this.canEdit,
    super.key,
  });

  final String contactId;
  final PatientFilesCubit Function() create;
  final bool canEdit;

  @override
  State<PatientFilesSection> createState() => _PatientFilesSectionState();
}

class _PatientFilesSectionState extends State<PatientFilesSection> {
  late final PatientFilesCubit _cubit = widget.create()..watch(widget.contactId);
  bool _all = false;

  @override
  void didUpdateWidget(PatientFilesSection old) {
    super.didUpdateWidget(old);
    _cubit.watch(widget.contactId);
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PatientFilesCubit>.value(
      value: _cubit,
      child: BlocBuilder<PatientFilesCubit, PatientFilesState>(
        builder: (BuildContext context, PatientFilesState s) {
          final AppColors c = context.colors;
          final List<PatientFile> shown = s.shown;
          final List<PatientFile> visible = _all || shown.length <= patientFilesPreview
              ? shown
              : shown.sublist(0, patientFilesPreview);
          return Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
            child: AppSection(
              key: const ValueKey<String>('patient_files'),
              title: s.files.isEmpty
                  ? PatientFilesStrings.title.tr()
                  : PatientFilesStrings.titleCount.tr(args: <String>['${s.files.length}']),
              icon: AppIcons.image,
              action: widget.canEdit
                  ? AppButton(
                      key: const ValueKey<String>('patient_file_add'),
                      label: PatientFilesStrings.add.tr(),
                      icon: AppIcons.add,
                      variant: AppButtonVariant.soft,
                      onPressed: () => unawaited(showPatientFileDialog(context, cubit: _cubit)),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s12,
                children: <Widget>[
                  if (s.storageLevel != StorageLevel.ok) _StorageBanner(state: s),
                  if (s.files.isEmpty)
                    Text(
                      s.loading
                          ? ''
                          : (widget.canEdit
                                ? PatientFilesStrings.empty.tr()
                                : PatientFilesStrings.emptyRead.tr()),
                      style: context.type.body.copyWith(color: c.textSecondary),
                    )
                  else ...<Widget>[
                    Wrap(
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s8,
                      children: <Widget>[
                        AppChip(
                          key: const ValueKey<String>('patient_files_filter_all'),
                          label: PatientFilesStrings.filterAll.tr(),
                          selected: s.filter == null,
                          onPressed: () => _cubit.setFilter(null),
                        ),
                        for (final PatientFileKind k in PatientFileKind.values)
                          if (s.files.any((PatientFile f) => f.kind == k))
                            AppChip(
                              key: ValueKey<String>('patient_files_filter_${k.value}'),
                              label: patientFileKindLabel(k).tr(),
                              selected: s.filter == k,
                              onPressed: () => _cubit.setFilter(k),
                            ),
                      ],
                    ),
                    if (s.pairs.isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppButton(
                          key: const ValueKey<String>('patient_files_compare'),
                          label: PatientFilesStrings.compare.tr(),
                          icon: AppIcons.image,
                          variant: AppButtonVariant.secondary,
                          onPressed: () =>
                              unawaited(showBeforeAfter(context, cubit: _cubit, pairs: s.pairs)),
                        ),
                      ),
                    Wrap(
                      spacing: AppSizes.s12,
                      runSpacing: AppSizes.s12,
                      children: <Widget>[
                        for (int i = 0; i < visible.length; i++)
                          PatientFileTile(
                            key: ValueKey<String>('patient_file_${visible[i].id}'),
                            file: visible[i],
                            cubit: _cubit,
                            onTap: () => unawaited(
                              showPatientFileViewer(
                                context,
                                files: shown,
                                index: i,
                                canEdit: widget.canEdit,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (shown.length > patientFilesPreview)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppButton(
                          key: const ValueKey<String>('patient_files_all'),
                          label: _all
                              ? PatientFilesStrings.titleCount.tr(args: <String>['${shown.length}'])
                              : '${PatientFilesStrings.filterAll.tr()} (${shown.length})',
                          variant: AppButtonVariant.ghost,
                          onPressed: () => setState(() => _all = !_all),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StorageBanner extends StatelessWidget {
  const _StorageBanner({required this.state});

  final PatientFilesState state;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool full = state.storageLevel == StorageLevel.full;
    final int pct = state.limit == null || state.limit == 0
        ? 0
        : ((state.used ?? 0) * 100 / state.limit!).floor().clamp(0, 100);
    return Row(
      key: const ValueKey<String>('patient_files_storage'),
      spacing: AppSizes.s8,
      children: <Widget>[
        Icon(AppIcons.syncWaiting, size: 18, color: full ? c.danger : c.warning),
        Expanded(
          child: Text(
            full
                ? PatientFilesStrings.storageFull.tr()
                : PatientFilesStrings.storageNear.tr(args: <String>['$pct']),
            style: context.type.caption.copyWith(color: full ? c.danger : c.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// One file as a small tile: its picture (or an icon), title, date and kind.
class PatientFileTile extends StatelessWidget {
  const PatientFileTile({required this.file, required this.cubit, required this.onTap, super.key});

  final PatientFile file;
  final PatientFilesCubit cubit;
  final VoidCallback onTap;

  static const double size = 112;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return SizedBox(
      width: size,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.rSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.rSm),
              child: Container(
                width: size,
                height: size,
                color: c.surfaceSunken,
                child: _Preview(file: file, cubit: cubit),
              ),
            ),
            Text(
              file.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.label.copyWith(color: c.textPrimary),
            ),
            Text(
              '${patientFileKindLabel(file.kind).tr()} · ${file.day}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
            if (file.waiting)
              Text(
                PatientFilesStrings.waiting.tr(),
                style: context.type.caption.copyWith(color: c.warning),
              ),
          ],
        ),
      ),
    );
  }
}

/// The picture in a tile: the copy still on this PC, else the clinic's copy through a short link, else an icon.
class _Preview extends StatefulWidget {
  const _Preview({required this.file, required this.cubit});

  final PatientFile file;
  final PatientFilesCubit cubit;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  String? _url;
  Uint8List? _local;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final PatientFile f = widget.file;
    if (!f.isImage) {
      return;
    }
    if (f.waiting) {
      final Uint8List? b = await widget.cubit.localBytes(f.id);
      if (mounted && b != null) {
        setState(() => _local = b);
        return;
      }
    }
    final String? url = await widget.cubit.linkOf(f);
    if (mounted) {
      setState(() {
        _url = url;
        _asked = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Widget icon = Center(
      child: Icon(patientFileKindIcon(widget.file.kind), size: 36, color: c.textMuted),
    );
    if (_local != null) {
      return Image.memory(
        _local!,
        fit: BoxFit.cover,
        cacheWidth: 224,
        errorBuilder: (BuildContext _, Object _, StackTrace? _) => icon,
      );
    }
    final String? url = _url;
    if (url == null) {
      return _asked || !widget.file.isImage
          ? icon
          : const Center(
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator()),
            );
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      cacheWidth: 224,
      errorBuilder: (BuildContext _, Object _, StackTrace? _) => icon,
    );
  }
}
