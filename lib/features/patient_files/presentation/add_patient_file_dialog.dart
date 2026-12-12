import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' as ip;
import 'package:synapse/core/files/image_compress.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patient_files_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_tooth_chart.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';
import 'package:synapse/features/patient_files/presentation/patient_file_labels.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';

/// Adds a file to the person (a picture or a PDF), or, with [existing], changes the words of one already added.
/// Opens the picker first when adding; does nothing when the picker is cancelled.
Future<void> showPatientFileDialog(
  BuildContext context, {
  required PatientFilesCubit cubit,
  PatientFile? existing,
  PatientFileKind? kind,
}) async {
  Uint8List? raw;
  if (existing == null) {
    raw = await _pick(context);
    if (raw == null || !context.mounted) {
      return;
    }
  }
  await showAppDialog<void>(
    context,
    builder: (_) => _FileDialog(cubit: cubit, raw: raw, existing: existing, kind: kind),
  );
}

bool get _hasCamera =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<Uint8List?> _pick(BuildContext context) async {
  ip.ImageSource? camera;
  if (_hasCamera) {
    camera = await showModalBottomSheet<ip.ImageSource>(
      context: context,
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSizes.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('patient_file_camera'),
                label: PatientFilesStrings.pickCamera.tr(),
                icon: AppIcons.camera,
                onPressed: () => Navigator.of(sheet).pop(ip.ImageSource.camera),
              ),
              AppButton(
                key: const ValueKey<String>('patient_file_gallery'),
                label: PatientFilesStrings.pickGallery.tr(),
                icon: AppIcons.image,
                variant: AppButtonVariant.secondary,
                onPressed: () => Navigator.of(sheet).pop(ip.ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (camera == null) {
      return null;
    }
  }
  try {
    if (camera != null) {
      final ip.XFile? f = await ip.ImagePicker().pickImage(source: camera);
      return await f?.readAsBytes();
    }
    final fs.XFile? f = await fs.openFile(
      acceptedTypeGroups: const <fs.XTypeGroup>[
        fs.XTypeGroup(label: 'files', extensions: <String>['jpg', 'jpeg', 'png', 'webp', 'pdf']),
      ],
    );
    return await f?.readAsBytes();
  } on Object catch (e) {
    AppLogger.warn('patient file: picker failed (${e.runtimeType})');
    if (context.mounted) {
      AppToast.show(
        context,
        message: PatientFilesStrings.errNotSupported.tr(),
        tone: AppTone.danger,
      );
    }
    return null;
  }
}

class _FileDialog extends StatefulWidget {
  const _FileDialog({required this.cubit, this.raw, this.existing, this.kind});

  final PatientFilesCubit cubit;
  final Uint8List? raw;
  final PatientFile? existing;
  final PatientFileKind? kind;

  @override
  State<_FileDialog> createState() => _FileDialogState();
}

class _FileDialogState extends State<_FileDialog> {
  late PatientFileKind _kind =
      widget.existing?.kind ??
      widget.kind ??
      (widget.raw != null && ImageCompress.isPdf(widget.raw!)
          ? PatientFileKind.consent
          : PatientFileKind.xray);
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title);
  late final TextEditingController _date = TextEditingController(
    text: DateInput.format(_parse(widget.existing?.takenAt) ?? DateTime.now()),
  );
  late DateTime? _taken = _parse(widget.existing?.takenAt) ?? DateTime.now();
  late Set<int> _teeth = ToothNumbers.parse(widget.existing?.teeth);
  late PatientFilePhase? _phase = widget.existing?.phase;
  late String? _pairOf = widget.existing?.pairOf;
  late String? _planId = widget.existing?.planId;
  List<({String id, String title})> _plans = const <({String id, String title})>[];
  bool _saving = false;
  bool _teethOk = false;
  String? _problem;

  static DateTime? _parse(String? iso) => iso == null ? null : DateTime.tryParse(iso);

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.cubit.teethMakeSense().then((bool v) {
        if (mounted) {
          setState(() => _teethOk = v);
        }
      }),
    );
    unawaited(
      widget.cubit.plans().then((List<({String id, String title})> p) {
        if (mounted) {
          setState(() => _plans = p);
        }
      }),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _date.dispose();
    super.dispose();
  }

  /// "before" photos that have no "after" yet (the one being edited keeps its own).
  List<PatientFile> get _openBefores {
    final Set<String> taken = <String>{
      for (final PatientFile f in widget.cubit.state.files)
        if (f.pairOf != null && f.id != widget.existing?.id) f.pairOf!,
    };
    return <PatientFile>[
      for (final PatientFile f in widget.cubit.state.files)
        if (f.phase == PatientFilePhase.before && !taken.contains(f.id)) f,
    ];
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _problem = null;
    });
    final String title = _title.text.trim().isEmpty
        ? patientFileKindLabel(_kind).tr()
        : _title.text;
    final String? taken = _taken == null ? null : _iso(_taken!);
    final String? teeth = _teeth.isEmpty ? null : ToothNumbers.format(_teeth);
    final String? pair = _phase == PatientFilePhase.after ? _pairOf : null;
    final PatientFile? existing = widget.existing;
    if (existing != null) {
      final bool ok = await widget.cubit.edit(
        existing.id,
        kind: _kind,
        title: title,
        takenAt: taken,
        teeth: teeth,
        planId: _planId,
        phase: _phase,
        pairOf: pair,
      );
      if (!mounted) {
        return;
      }
      if (ok) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _saving = false;
        _problem = PatientFilesStrings.errFailed;
      });
      return;
    }
    final AddFileProblem? p = await widget.cubit.add(
      raw: widget.raw!,
      kind: _kind,
      title: title,
      takenAt: taken,
      teeth: teeth,
      planId: _planId,
      phase: _phase,
      pairOf: pair,
    );
    if (!mounted) {
      return;
    }
    if (p == null) {
      Navigator.of(context).pop();
      AppToast.show(
        context,
        message: PatientFilesStrings.saved.tr(args: <String>[title]),
        tone: AppTone.success,
      );
      return;
    }
    setState(() {
      _saving = false;
      _problem = addProblemKey(p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Uint8List? raw = widget.raw;
    final bool pdf = raw != null && ImageCompress.isPdf(raw);
    final List<PatientFile> befores = _openBefores;
    final bool photoKind = _kind == PatientFileKind.photo || _kind == PatientFileKind.xray;
    return AppDialog(
      title: widget.existing == null ? PatientFilesStrings.add.tr() : PatientFilesStrings.edit.tr(),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            if (raw != null)
              Row(
                spacing: AppSizes.s12,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSizes.rSm),
                    child: pdf
                        ? SizedBox(
                            width: 64,
                            height: 64,
                            child: Icon(AppIcons.file, size: 32, color: c.textMuted),
                          )
                        : Image.memory(
                            raw,
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                            cacheWidth: 128,
                            errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                                Icon(AppIcons.image, color: c.textMuted),
                          ),
                  ),
                  Text(
                    ImageCompress.sizeText(raw.length),
                    style: context.type.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            Wrap(
              key: const ValueKey<String>('patient_file_kinds'),
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final PatientFileKind k in PatientFileKind.values)
                  AppChip(
                    key: ValueKey<String>('patient_file_kind_${k.value}'),
                    label: patientFileKindLabel(k).tr(),
                    icon: patientFileKindIcon(k),
                    selected: k == _kind,
                    onPressed: () => setState(() => _kind = k),
                  ),
              ],
            ),
            AppTextField(
              key: const ValueKey<String>('patient_file_title'),
              controller: _title,
              label: PatientFilesStrings.fieldTitle.tr(),
              hint: PatientFilesStrings.hintTitle.tr(),
              maxLength: 120,
            ),
            AppDateField(
              key: const ValueKey<String>('patient_file_date'),
              controller: _date,
              label: PatientFilesStrings.fieldDate.tr(),
              help: PatientFilesStrings.helpDate.tr(),
              onDateParsed: (DateTime? d) => setState(() => _taken = d),
            ),
            if (photoKind) ...<Widget>[
              AppSegmented<PatientFilePhase?>(
                key: const ValueKey<String>('patient_file_phase'),
                label: PatientFilesStrings.fieldPhase.tr(),
                segments: <AppSegment<PatientFilePhase?>>[
                  AppSegment<PatientFilePhase?>(
                    value: null,
                    label: PatientFilesStrings.phaseNone.tr(),
                  ),
                  AppSegment<PatientFilePhase?>(
                    value: PatientFilePhase.before,
                    label: PatientFilesStrings.phaseBefore.tr(),
                  ),
                  AppSegment<PatientFilePhase?>(
                    value: PatientFilePhase.after,
                    label: PatientFilesStrings.phaseAfter.tr(),
                  ),
                ],
                value: _phase,
                onChanged: (PatientFilePhase? p) => setState(() {
                  _phase = p;
                  if (p != PatientFilePhase.after) {
                    _pairOf = null;
                  }
                }),
              ),
              if (_phase == PatientFilePhase.after && befores.isNotEmpty)
                AppSelect<PatientFile>(
                  key: const ValueKey<String>('patient_file_pair'),
                  items: befores,
                  labelOf: (PatientFile f) => '${f.title} · ${f.day}',
                  value: befores.where((PatientFile f) => f.id == _pairOf).firstOrNull,
                  label: PatientFilesStrings.fieldPair.tr(),
                  placeholder: PatientFilesStrings.pairNone.tr(),
                  onChanged: (PatientFile f) => setState(() => _pairOf = f.id),
                ),
            ],
            if (_plans.isNotEmpty)
              AppSelect<({String id, String title})?>(
                key: const ValueKey<String>('patient_file_plan'),
                items: <({String id, String title})?>[null, ..._plans],
                labelOf: (({String id, String title})? p) =>
                    p?.title ?? PatientFilesStrings.planNone.tr(),
                value: _plans.where((({String id, String title}) p) => p.id == _planId).firstOrNull,
                label: PatientFilesStrings.fieldPlan.tr(),
                placeholder: PatientFilesStrings.planNone.tr(),
                onChanged: (({String id, String title})? p) => setState(() => _planId = p?.id),
              ),
            if (_teethOk)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Text(
                    PatientFilesStrings.fieldTeeth.tr(),
                    style: context.type.label.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    PatientFilesStrings.helpTeeth.tr(),
                    style: context.type.caption.copyWith(color: c.textSecondary),
                  ),
                  AppToothChart(
                    key: const ValueKey<String>('patient_file_teeth'),
                    selected: _teeth,
                    onChanged: (Set<int> t) => setState(() => _teeth = t),
                  ),
                ],
              ),
            if (_problem != null)
              Text(
                _problem!.tr(),
                key: const ValueKey<String>('patient_file_problem'),
                style: context.type.caption.copyWith(color: c.danger),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('patient_file_submit'),
          label: PatientFilesStrings.save.tr(),
          isLoading: _saving,
          onPressed: _saving ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}
