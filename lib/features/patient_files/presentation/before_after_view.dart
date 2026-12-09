import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patient_files_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';
import 'package:synapse/features/patient_files/presentation/patient_file_viewer.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';

/// Shows a before photo and its after photo side by side, each one zoomable (specs/031 W-12).
Future<void> showBeforeAfter(
  BuildContext context, {
  required PatientFilesCubit cubit,
  required List<PhotoPair> pairs,
}) => showAppDialog<void>(
  context,
  builder: (_) => _BeforeAfter(cubit: cubit, pairs: pairs),
);

class _BeforeAfter extends StatefulWidget {
  const _BeforeAfter({required this.cubit, required this.pairs});

  final PatientFilesCubit cubit;
  final List<PhotoPair> pairs;

  @override
  State<_BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends State<_BeforeAfter> {
  late PhotoPair _pair = widget.pairs.first;

  @override
  Widget build(BuildContext context) {
    final bool narrow = MediaQuery.sizeOf(context).width < AppSizes.bpDesktop;
    final List<Widget> panes = <Widget>[
      Expanded(
        child: _Pane(
          label: PatientFilesStrings.phaseBefore.tr(),
          file: _pair.before,
          cubit: widget.cubit,
        ),
      ),
      Expanded(
        child: _Pane(
          label: PatientFilesStrings.phaseAfter.tr(),
          file: _pair.after,
          cubit: widget.cubit,
        ),
      ),
    ];
    return AppDialog(
      title: PatientFilesStrings.compare.tr(),
      body: SizedBox(
        width: 720,
        height: narrow ? 520 : 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            if (widget.pairs.length > 1)
              AppSelect<PhotoPair>(
                key: const ValueKey<String>('before_after_pick'),
                items: widget.pairs,
                labelOf: (PhotoPair p) => '${p.after.title} · ${p.after.day}',
                value: _pair,
                placeholder: PatientFilesStrings.compare.tr(),
                onChanged: (PhotoPair p) => setState(() => _pair = p),
              ),
            Expanded(
              child: narrow
                  ? Column(spacing: AppSizes.s8, children: panes)
                  : Row(spacing: AppSizes.s8, children: panes),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.close.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _Pane extends StatelessWidget {
  const _Pane({required this.label, required this.file, required this.cubit});

  final String label;
  final PatientFile file;
  final PatientFilesCubit cubit;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String head = '$label · ${file.day}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        Text(head, style: context.type.label.copyWith(color: c.textPrimary)),
        Expanded(
          child: ColoredBox(
            color: c.surfaceSunken,
            child: FutureBuilder<Uint8List?>(
              key: ValueKey<String>('pane_${file.id}'),
              future: cubit.bytesOf(file),
              builder: (BuildContext context, AsyncSnapshot<Uint8List?> s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final Uint8List? b = s.data;
                return b == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsetsDirectional.all(AppSizes.s12),
                          child: Text(
                            PatientFilesStrings.viewerOffline.tr(),
                            textAlign: TextAlign.center,
                            style: context.type.caption.copyWith(color: c.textSecondary),
                          ),
                        ),
                      )
                    : ZoomableBytes(bytes: b);
              },
            ),
          ),
        ),
      ],
    );
  }
}
