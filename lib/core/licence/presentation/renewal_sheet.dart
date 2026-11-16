import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/usecases/open_renewal_contact.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/renewal_actions.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// "How to renew": the phone, WhatsApp, hours, ways to pay and the clinic reference (FR-021).
Future<void> showRenewalSheet(BuildContext context) {
  final LicenceCubit cubit = context.read<LicenceCubit>();
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext _) =>
        BlocProvider<LicenceCubit>.value(value: cubit, child: const RenewalSheet()),
  );
}

class RenewalSheet extends StatefulWidget {
  const RenewalSheet({super.key});

  @override
  State<RenewalSheet> createState() => _RenewalSheetState();
}

class _RenewalSheetState extends State<RenewalSheet> {
  RenewalClinic _clinic = RenewalClinic.unknown;

  @override
  void initState() {
    super.initState();
    RenewalClinic.load().then((RenewalClinic c) {
      if (mounted) {
        setState(() => _clinic = c);
      }
    });
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      AppToast.show(context, message: LicenceStrings.renewCopied.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool arabic = context.locale.languageCode == 'ar';
    final LicenceContact contact = context.select<LicenceCubit, LicenceContact>(
      (LicenceCubit cubit) => cubit.state.contact,
    );
    final String hours = arabic ? contact.hoursAr : contact.hoursEn;
    return AppSideSheet(
      title: LicenceStrings.renewTitle.tr(),
      closeTooltip: LicenceStrings.readOnlyBack.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _ContactRow(
            label: LicenceStrings.renewPhone.tr(),
            value: contact.phone,
            actionLabel: LicenceStrings.renewCall.tr(),
            icon: AppIcons.phone,
            onAction: () => openRenewal(
              context,
              channel: RenewalChannel.call,
              contact: contact,
              clinic: _clinic,
            ),
            onCopy: () => _copy(contact.phone),
          ),
          const SizedBox(height: AppSizes.s16),
          _ContactRow(
            label: LicenceStrings.renewWhatsapp.tr(),
            value: contact.whatsapp,
            actionLabel: LicenceStrings.renewOpen.tr(),
            icon: AppIcons.chat,
            onAction: () => openRenewal(
              context,
              channel: RenewalChannel.whatsapp,
              contact: contact,
              clinic: _clinic,
            ),
            onCopy: () => _copy(contact.whatsapp),
          ),
          const SizedBox(height: AppSizes.s24),
          Text(LicenceStrings.renewHours.tr(), style: t.label.copyWith(color: c.textSecondary)),
          const SizedBox(height: AppSizes.s4),
          Text(hours, style: t.body.copyWith(color: c.textPrimary)),
          if (contact.methods.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSizes.s24),
            Text(
              LicenceStrings.renewWaysToPay.tr(),
              style: t.label.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: AppSizes.s8),
            for (final PaymentMethod m in contact.methods)
              _MethodTile(
                label: arabic ? m.labelAr : m.labelEn,
                detail: m.detail,
                onCopy: () => _copy(m.detail),
              ),
          ],
          if (_clinic.ref.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSizes.s24),
            Text(
              LicenceStrings.renewClinicCode.tr(),
              style: t.label.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: AppSizes.s4),
            Row(
              children: <Widget>[
                Expanded(
                  child: Directionality(
                    textDirection: ui.TextDirection.ltr,
                    child: Text(
                      _clinic.ref,
                      textAlign: TextAlign.start,
                      style: t.subtitle.copyWith(color: c.textPrimary),
                    ),
                  ),
                ),
                AppButton(
                  label: LicenceStrings.renewCopy.tr(),
                  icon: AppIcons.copy,
                  variant: AppButtonVariant.ghost,
                  onPressed: () => _copy(_clinic.ref),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.label,
    required this.value,
    required this.actionLabel,
    required this.icon,
    required this.onAction,
    required this.onCopy,
  });

  final String label;
  final String value;
  final String actionLabel;
  final IconData icon;
  final VoidCallback onAction;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: t.label.copyWith(color: c.textSecondary)),
              const SizedBox(height: AppSizes.s2),
              // Numbers always read left to right, even inside Arabic text.
              Directionality(
                textDirection: ui.TextDirection.ltr,
                child: Text(value, style: t.subtitle.copyWith(color: c.textPrimary)),
              ),
            ],
          ),
        ),
        AppButton(
          label: LicenceStrings.renewCopy.tr(),
          icon: AppIcons.copy,
          variant: AppButtonVariant.ghost,
          onPressed: onCopy,
        ),
        const SizedBox(width: AppSizes.s8),
        AppButton(label: actionLabel, icon: icon, onPressed: onAction),
      ],
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({required this.label, required this.detail, required this.onCopy});

  final String label;
  final String detail;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: t.bodyStrong.copyWith(color: c.textPrimary)),
                Directionality(
                  textDirection: ui.TextDirection.ltr,
                  child: Text(detail, style: t.body.copyWith(color: c.textSecondary)),
                ),
              ],
            ),
          ),
          AppButton(
            label: LicenceStrings.renewCopy.tr(),
            icon: AppIcons.copy,
            variant: AppButtonVariant.ghost,
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}
