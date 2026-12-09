import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/files/image_compress.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';

/// The receipt basics (paper, copies, header and footer, logo, what the receipt shows). Used by
/// Settings → Money and receipts and by the setup guide's money page. Saves the `money` settings
/// online.
class ReceiptsSection extends StatefulWidget {
  const ReceiptsSection({required this.s, required this.online, super.key});

  final MoneySettingsState s;
  final bool online;

  @override
  State<ReceiptsSection> createState() => _ReceiptsSectionState();
}

class _ReceiptsSectionState extends State<ReceiptsSection> {
  late MoneySettings _m = widget.s.money;
  late final TextEditingController _hAr = TextEditingController(text: _m.headerAr);
  late final TextEditingController _hEn = TextEditingController(text: _m.headerEn);
  late final TextEditingController _fAr = TextEditingController(text: _m.footerAr);
  late final TextEditingController _fEn = TextEditingController(text: _m.footerEn);

  @override
  void dispose() {
    _hAr.dispose();
    _hEn.dispose();
    _fAr.dispose();
    _fEn.dispose();
    super.dispose();
  }

  Future<void> _chooseLogo(BuildContext context) async {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'images', extensions: <String>['png', 'jpg', 'jpeg', 'webp']),
      ],
    );
    if (file == null) {
      return;
    }
    // Any size is taken: the picture is made small here (512 px, no metadata) before it is uploaded.
    final CompressResult r = await ImageCompress.run(
      await file.readAsBytes(),
      profile: CompressProfile.logo,
    );
    if (!context.mounted) {
      return;
    }
    final Uint8List? bytes = r.bytes;
    if (bytes == null) {
      AppToast.show(context, message: CashStrings.logoTooBig.tr(), tone: AppTone.danger);
      return;
    }
    await cubit.uploadLogo(bytes, r.extension);
  }

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    return AppSection(
      title: MoneySettingsStrings.sectionReceipts.tr(),
      description: MoneySettingsStrings.descReceipts.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSegmented<bool>(
            label: MoneySettingsStrings.paper.tr(),
            help: MoneySettingsStrings.infoPaper.tr(),
            description: MoneySettingsStrings.descPaper.tr(),
            segments: const <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: 'A5'),
              AppSegment<bool>(value: true, label: 'A4'),
            ],
            value: _m.paperA4,
            onChanged: (bool v) => setState(() => _m = _m.copyWith(paperA4: v)),
          ),
          AppSegmented<int>(
            label: MoneySettingsStrings.copies.tr(),
            help: MoneySettingsStrings.infoCopies.tr(),
            description: MoneySettingsStrings.descCopies.tr(),
            segments: const <AppSegment<int>>[
              AppSegment<int>(value: 1, label: '1'),
              AppSegment<int>(value: 2, label: '2'),
            ],
            value: _m.copies,
            onChanged: (int v) => setState(() => _m = _m.copyWith(copies: v)),
          ),
          AppTextField(
            controller: _hAr,
            label: MoneySettingsStrings.headerAr.tr(),
            help: MoneySettingsStrings.infoHeader.tr(),
            description: MoneySettingsStrings.descHeader.tr(),
            maxLength: 200,
          ),
          AppTextField(
            controller: _hEn,
            label: MoneySettingsStrings.headerEn.tr(),
            help: MoneySettingsStrings.infoHeader.tr(),
            description: MoneySettingsStrings.descHeader.tr(),
            maxLength: 200,
            ltr: true,
          ),
          AppTextField(
            controller: _fAr,
            label: MoneySettingsStrings.footerAr.tr(),
            help: MoneySettingsStrings.infoFooter.tr(),
            description: MoneySettingsStrings.descFooter.tr(),
            maxLength: 200,
          ),
          AppTextField(
            controller: _fEn,
            label: MoneySettingsStrings.footerEn.tr(),
            help: MoneySettingsStrings.infoFooter.tr(),
            description: MoneySettingsStrings.descFooter.tr(),
            maxLength: 200,
            ltr: true,
          ),
          Row(
            spacing: AppSizes.s12,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('logo_choose'),
                label: CashStrings.logoChoose.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: widget.online && !widget.s.busy
                    ? () => unawaited(_chooseLogo(context))
                    : null,
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppInfoLabel(
                    label: CashStrings.logoHint.tr(),
                    help: MoneySettingsStrings.infoLogo.tr(),
                    description: MoneySettingsStrings.descLogo.tr(),
                    helpTitle: CashStrings.logoChoose.tr(),
                    style: context.type.caption,
                  ),
                ),
              ),
            ],
          ),
          AppCheckbox(
            value: _m.showBalance,
            label: MoneySettingsStrings.showBalance.tr(),
            help: MoneySettingsStrings.infoShowBalance.tr(),
            description: MoneySettingsStrings.descShowBalance.tr(),
            onChanged: (bool v) => setState(() => _m = _m.copyWith(showBalance: v)),
          ),
          AppCheckbox(
            value: _m.showListPrice,
            label: MoneySettingsStrings.showListPrice.tr(),
            help: MoneySettingsStrings.infoShowListPrice.tr(),
            description: MoneySettingsStrings.descShowListPrice.tr(),
            onChanged: (bool v) => setState(() => _m = _m.copyWith(showListPrice: v)),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('receipts_save'),
              label: MoneySettingsStrings.saveButton.tr(),
              isLoading: widget.s.busy,
              onPressed: widget.online && !widget.s.busy
                  ? () => unawaited(
                      cubit.saveMoney(
                        _m.copyWith(
                          headerAr: _hAr.text.trim(),
                          headerEn: _hEn.text.trim(),
                          footerAr: _fAr.text.trim(),
                          footerEn: _fEn.text.trim(),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
