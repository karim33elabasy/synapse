import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/files/file_opener.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patient_files_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';
import 'package:synapse/features/patient_files/presentation/add_patient_file_dialog.dart';
import 'package:synapse/features/patient_files/presentation/patient_file_labels.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';

/// The bytes of one file, or null when it is neither on this PC nor reachable now. Kept while the viewer is open.
class _Loaded {
  const _Loaded(this.bytes);

  final Uint8List? bytes;
}

/// Opens the viewer on [files], starting at [index]: swipe between files, pinch or scroll to zoom, save a copy,
/// share, edit, remove (specs/031 W-12). Needs the cubit of the screen it was opened from.
Future<void> showPatientFileViewer(
  BuildContext context, {
  required List<PatientFile> files,
  required int index,
  required bool canEdit,
}) {
  final PatientFilesCubit cubit = context.read<PatientFilesCubit>();
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => BlocProvider<PatientFilesCubit>.value(
        value: cubit,
        child: _Viewer(files: files, index: index, canEdit: canEdit),
      ),
    ),
  );
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.files, required this.index, required this.canEdit});

  final List<PatientFile> files;
  final int index;
  final bool canEdit;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final PageController _page = PageController(initialPage: widget.index);
  late int _at = widget.index;
  final Map<String, Future<_Loaded>> _loads = <String, Future<_Loaded>>{};

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<_Loaded> _load(PatientFile f) => _loads.putIfAbsent(
    f.id,
    () => context.read<PatientFilesCubit>().bytesOf(f).then((Uint8List? b) => _Loaded(b)),
  );

  PatientFile get _file => widget.files[_at];

  Future<void> _save() async {
    final _Loaded l = await _load(_file);
    if (!mounted) {
      return;
    }
    final Uint8List? bytes = l.bytes;
    if (bytes == null) {
      AppToast.show(
        context,
        message: PatientFilesStrings.viewerOffline.tr(),
        tone: AppTone.warning,
      );
      return;
    }
    final bool ok = await FileOpener.save(bytes, name: _file.fileName, mime: _file.mime);
    if (mounted && !ok) {
      AppToast.show(
        context,
        message: PatientFilesStrings.viewerSaveFailed.tr(),
        tone: AppTone.danger,
      );
    }
  }

  Future<void> _share() async {
    final _Loaded l = await _load(_file);
    if (!mounted) {
      return;
    }
    final Uint8List? bytes = l.bytes;
    if (bytes == null) {
      AppToast.show(
        context,
        message: PatientFilesStrings.viewerOffline.tr(),
        tone: AppTone.warning,
      );
      return;
    }
    final bool ok = await FileOpener.open(bytes, name: _file.fileName, mime: _file.mime);
    if (mounted && !ok) {
      AppToast.show(
        context,
        message: PatientFilesStrings.viewerOpenFailed.tr(),
        tone: AppTone.danger,
      );
    }
  }

  Future<void> _edit() async {
    final PatientFilesCubit cubit = context.read<PatientFilesCubit>();
    await showPatientFileDialog(context, cubit: cubit, existing: _file);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _remove() async {
    final PatientFilesCubit cubit = context.read<PatientFilesCubit>();
    final bool sure = await showAppConfirm(
      context,
      title: PatientFilesStrings.deleteTitle.tr(),
      body: PatientFilesStrings.deleteBody.tr(),
      confirmLabel: PatientFilesStrings.deleteConfirm.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (!sure || !mounted) {
      return;
    }
    final NavigatorState nav = Navigator.of(context);
    final bool ok = await cubit.remove(_file.id);
    if (!mounted) {
      return;
    }
    if (ok) {
      AppToast.show(context, message: PatientFilesStrings.removed.tr(), tone: AppTone.success);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PatientFile f = _file;
    final List<String> facts = <String>[
      patientFileKindLabel(f.kind).tr(),
      f.day,
      if (f.teeth != null) PatientFilesStrings.teethLabel.tr(args: <String>[f.teeth!]),
      if (f.uploadedBy != null) PatientFilesStrings.addedBy.tr(args: <String>[f.uploadedBy!]),
      if (f.waiting) PatientFilesStrings.onPcOnly.tr(),
    ];
    return Scaffold(
      backgroundColor: c.canvas,
      appBar: AppBar(
        backgroundColor: c.canvas,
        title: Text(
          f.title,
          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSizes.s12),
              child: Text(
                PatientFilesStrings.viewerCount.tr(
                  args: <String>['${_at + 1}', '${widget.files.length}'],
                ),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: PageView.builder(
              key: const ValueKey<String>('patient_file_pages'),
              controller: _page,
              itemCount: widget.files.length,
              onPageChanged: (int i) => setState(() => _at = i),
              itemBuilder: (BuildContext context, int i) => _FilePage(
                file: widget.files[i],
                load: () => _load(widget.files[i]),
                onOpen: _share,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.all(AppSizes.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(
                  facts.join(' · '),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('patient_file_save'),
                      label: PatientFilesStrings.saveToDevice.tr(),
                      icon: AppIcons.download,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(_save()),
                    ),
                    AppButton(
                      key: const ValueKey<String>('patient_file_share'),
                      label: PatientFilesStrings.share.tr(),
                      icon: AppIcons.send,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(_share()),
                    ),
                    if (widget.canEdit)
                      AppButton(
                        key: const ValueKey<String>('patient_file_edit'),
                        label: PatientFilesStrings.edit.tr(),
                        icon: AppIcons.edit,
                        variant: AppButtonVariant.ghost,
                        onPressed: () => unawaited(_edit()),
                      ),
                    if (widget.canEdit)
                      AppButton(
                        key: const ValueKey<String>('patient_file_delete'),
                        label: PatientFilesStrings.delete.tr(),
                        icon: AppIcons.dismiss,
                        variant: AppButtonVariant.ghost,
                        onPressed: () => unawaited(_remove()),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One page of the viewer: the picture (zoomable), or a PDF with a button to open it.
class _FilePage extends StatelessWidget {
  const _FilePage({required this.file, required this.load, required this.onOpen});

  final PatientFile file;
  final Future<_Loaded> Function() load;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return FutureBuilder<_Loaded>(
      future: load(),
      builder: (BuildContext context, AsyncSnapshot<_Loaded> s) {
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final Uint8List? bytes = s.data?.bytes;
        if (bytes == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSizes.s24),
              child: Text(
                PatientFilesStrings.viewerOffline.tr(),
                textAlign: TextAlign.center,
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
            ),
          );
        }
        if (file.isPdf) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s16,
              children: <Widget>[
                Icon(AppIcons.file, size: AppSizes.s32 * 2, color: c.textMuted),
                AppButton(
                  key: const ValueKey<String>('patient_file_open_pdf'),
                  label: PatientFilesStrings.openPdf.tr(),
                  icon: AppIcons.file,
                  onPressed: onOpen,
                ),
              ],
            ),
          );
        }
        return ZoomableBytes(bytes: bytes);
      },
    );
  }
}

/// A picture that can be zoomed and moved (pinch, mouse wheel, drag).
class ZoomableBytes extends StatelessWidget {
  const ZoomableBytes({required this.bytes, super.key});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      maxScale: 8,
      child: Center(child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true)),
    );
  }
}
