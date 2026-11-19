import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';
import 'package:synapse/features/settings/presentation/documents/password_slip_pdf.dart';

/// Shown once, right after a member is added: their sign-in name and temporary password, with
/// "Copy" and "Print slip" (specs/012 ui-contract Page 8). The password is never shown again.
class TemporaryPasswordPanel extends StatelessWidget {
  const TemporaryPasswordPanel({
    required this.memberName,
    required this.signInName,
    required this.temporaryPassword,
    super.key,
  });

  final String memberName;
  final String signInName;
  final String temporaryPassword;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(
        text:
            '${StaffStrings.fieldSignIn.tr()}: $signInName\n'
            '${StaffStrings.fieldPassword.tr()}: $temporaryPassword',
      ),
    );
    if (context.mounted) {
      AppToast.show(context, message: StaffStrings.slipCopied.tr(), tone: AppTone.success);
    }
  }

  Future<void> _print(BuildContext context) async {
    final DocumentPrinter printer = getIt<DocumentPrinter>();
    if (!printer.canPrint()) {
      AppToast.show(context, message: LicenceStrings.printOff.tr(), tone: AppTone.warning);
      return;
    }
    final String lang = context.locale.languageCode;
    final String clinic = await _clinicName();
    final Uint8List bytes = await PasswordSlipPdf.build(
      clinicName: clinic,
      memberName: memberName,
      signInName: signInName,
      temporaryPassword: temporaryPassword,
      language: lang,
    );
    final bool ok = await printer.print(bytes, name: signInName);
    if (!ok && context.mounted) {
      AppToast.show(context, message: StaffStrings.slipPrintFailed.tr(), tone: AppTone.warning);
    }
  }

  static Future<String> _clinicName() async {
    try {
      final Either<Failure, ClinicEntity?> r = await getIt<WatchClinicUsecase>()(
        params: const NoParams(),
      ).first;
      return r.fold<String>((Failure _) => '', (ClinicEntity? c) => c?.name ?? '');
    } on Object {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    Widget value(String label, String text, String key) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: context.type.caption.copyWith(color: c.textMuted)),
        AppCodeText(text, key: ValueKey<String>(key), style: context.type.title),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        Text(StaffStrings.slipTitle.tr(), style: context.type.title),
        AppStatusChip(
          label: StaffStrings.slipOnce.tr(),
          tone: AppTone.warning,
          icon: AppIcons.info,
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(memberName, style: context.type.bodyStrong),
              value(StaffStrings.fieldSignIn.tr(), signInName, 'slip_sign_in'),
              value(StaffStrings.fieldPassword.tr(), temporaryPassword, 'slip_password'),
              Text(
                StaffStrings.slipFirstSignIn.tr(),
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            AppButton(
              key: const ValueKey<String>('slip_copy'),
              label: StaffStrings.slipCopy.tr(),
              icon: AppIcons.copy,
              variant: AppButtonVariant.secondary,
              onPressed: () => _copy(context),
            ),
            AppButton(
              key: const ValueKey<String>('slip_print'),
              label: StaffStrings.slipPrint.tr(),
              icon: AppIcons.printer,
              variant: AppButtonVariant.secondary,
              onPressed: () => _print(context),
            ),
          ],
        ),
      ],
    );
  }
}
