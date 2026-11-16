import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/usecases/open_renewal_contact.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/licence_text.dart';
import 'package:synapse/core/licence/presentation/renewal_actions.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Where a write that the licence does not allow lands (FR-016). It says why the clinic is
/// read-only, that viewing and exporting still work, and how to renew. It leaves by itself the
/// moment writing is allowed again.
class ReadOnlyPage extends StatefulWidget {
  const ReadOnlyPage({super.key});

  @override
  State<ReadOnlyPage> createState() => _ReadOnlyPageState();
}

class _ReadOnlyPageState extends State<ReadOnlyPage> {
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

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.root);
    }
  }

  String _reason(LicenceView v) {
    if (v.offlineReadOnly) {
      return LicenceStrings.readOnlyOffline.tr();
    }
    if (v.state == LicenceState.suspended) {
      return LicenceStrings.readOnlySuspended.tr();
    }
    final DateTime? ended = v.endsOn;
    if (ended == null) {
      return LicenceStrings.readOnlyTitle.tr();
    }
    return LicenceStrings.readOnlyEnded.tr(args: <String>[licenceDate(context, ended)]);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return BlocConsumer<LicenceCubit, LicenceView>(
      listenWhen: (LicenceView a, LicenceView b) => !a.canWrite && b.canWrite,
      listener: (BuildContext _, LicenceView _) => _leave(),
      builder: (BuildContext context, LicenceView v) {
        final bool suspended = v.state == LicenceState.suspended && !v.offlineReadOnly;
        return Scaffold(
          backgroundColor: c.canvas,
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.s32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(color: c.surfaceSunken, shape: BoxShape.circle),
                        child: Icon(AppIcons.lock, size: 40, color: c.textMuted),
                      ),
                    ),
                    const SizedBox(height: AppSizes.s24),
                    Text(
                      LicenceStrings.readOnlyTitle.tr(),
                      textAlign: TextAlign.center,
                      style: t.headline.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSizes.s8),
                    Text(
                      _reason(v),
                      textAlign: TextAlign.center,
                      style: t.body.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSizes.s8),
                    Text(
                      (suspended
                              ? LicenceStrings.readOnlyBodySuspended
                              : LicenceStrings.readOnlyBody)
                          .tr(),
                      textAlign: TextAlign.center,
                      style: t.body.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: AppSizes.s32),
                    AppButton(
                      label: LicenceStrings.readOnlyCall.tr(),
                      icon: AppIcons.phone,
                      onPressed: () => openRenewal(
                        context,
                        channel: RenewalChannel.call,
                        contact: v.contact,
                        clinic: _clinic,
                      ),
                    ),
                    const SizedBox(height: AppSizes.s8),
                    AppButton(
                      label: LicenceStrings.readOnlyWhatsapp.tr(),
                      icon: AppIcons.chat,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => openRenewal(
                        context,
                        channel: RenewalChannel.whatsapp,
                        contact: v.contact,
                        clinic: _clinic,
                      ),
                    ),
                    const SizedBox(height: AppSizes.s8),
                    AppButton(
                      label: LicenceStrings.readOnlyDetails.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => context.go(AppRoutes.settingsLicence),
                    ),
                    AppButton(
                      label: LicenceStrings.readOnlyBack.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: _leave,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
