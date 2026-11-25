import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';

/// One diagnosis row the owner edits (name in both languages and whether it is in use).
class DiagnosisRow {
  const DiagnosisRow({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.label,
    required this.isActive,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String label;
  final bool isActive;
}

/// What the dialog needs: the live list and a save (add when [id] is null).
class DiagnosesPort {
  const DiagnosesPort({required this.watch, required this.save});

  final Stream<List<DiagnosisRow>> Function() watch;
  final Future<String?> Function(String? id, String nameAr, String nameEn, bool active) save;
}

/// Settings → Services and prices → Diagnoses: add, rename (both languages) and turn off.
Future<void> showDiagnosesDialog(BuildContext context, DiagnosesPort port) {
  return showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _DiagnosesDialog(port: port),
  );
}

class _DiagnosesDialog extends StatefulWidget {
  const _DiagnosesDialog({required this.port});

  final DiagnosesPort port;

  @override
  State<_DiagnosesDialog> createState() => _DiagnosesDialogState();
}

class _DiagnosesDialogState extends State<_DiagnosesDialog> {
  String _ar = '';
  String _en = '';
  String? _error;
  int _fresh = 0;
  bool _busy = false;

  Future<void> _add() async {
    setState(() => _busy = true);
    final String? err = await widget.port.save(null, _ar, _en, true);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _error = err;
      if (err == null) {
        _ar = '';
        _en = '';
        _fresh++;
      }
    });
  }

  /// Turns a diagnosis on or off. A row saved with only its plain name keeps that name in English.
  Future<void> _toggle(DiagnosisRow r, bool active) async {
    setState(() => _busy = true);
    final bool noNames = r.nameAr.isEmpty && r.nameEn.isEmpty;
    final String? err = await widget.port.save(
      r.id,
      r.nameAr,
      noNames ? r.label : r.nameEn,
      active,
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppDialog(
      title: CatalogStrings.diagTitle.tr(),
      body: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    key: ValueKey<String>('diag_ar_$_fresh'),
                    label: CatalogStrings.diagNameAr.tr(),
                    help: CatalogStrings.infoDiagName.tr(),
                    description: CatalogStrings.descDiagName.tr(),
                    onChanged: (String v) => setState(() => _ar = v),
                  ),
                ),
                Expanded(
                  child: AppTextField(
                    key: ValueKey<String>('diag_en_$_fresh'),
                    label: CatalogStrings.diagNameEn.tr(),
                    help: CatalogStrings.infoDiagName.tr(),
                    description: CatalogStrings.descDiagName.tr(),
                    onChanged: (String v) => setState(() => _en = v),
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('diag_add'),
                  label: CatalogStrings.diagAdd.tr(),
                  isLoading: _busy,
                  onPressed: _busy || (_ar.trim().isEmpty && _en.trim().isEmpty) ? null : _add,
                ),
              ],
            ),
            if (_error != null)
              Text(_error!.tr(), style: context.type.body.copyWith(color: c.danger)),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: AppWatchBuilder<List<DiagnosisRow>>(
                watch: widget.port.watch,
                builder: (BuildContext context, AsyncSnapshot<List<DiagnosisRow>> snap) {
                  final List<DiagnosisRow> rows = snap.data ?? const <DiagnosisRow>[];
                  if (rows.isEmpty) {
                    return Text(CatalogStrings.diagEmpty.tr());
                  }
                  return ListView(
                    shrinkWrap: true,
                    children: <Widget>[
                      for (final DiagnosisRow r in rows)
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                r.label,
                                style: context.type.body.copyWith(color: c.textPrimary),
                              ),
                            ),
                            AppCheckbox(
                              key: ValueKey<String>('diag_active_${r.id}'),
                              value: r.isActive,
                              label: CatalogStrings.diagActive.tr(),
                              help: CatalogStrings.infoDiagActive.tr(),
                              onChanged: _busy ? null : (bool v) => _toggle(r, v),
                            ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(label: CommonStrings.back.tr(), onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
