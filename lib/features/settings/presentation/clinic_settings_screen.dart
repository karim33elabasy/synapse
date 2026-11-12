import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/staff_forms.dart';

/// Settings > Clinic: "Lock this PC after N minutes". Online only.
class ClinicSettingsScreen extends StatelessWidget {
  const ClinicSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: AppIconButton(
            key: const ValueKey<String>('back_to_settings'),
            icon: AppIcons.back(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => context.go(AppRoutes.settings),
          ),
          title: SettingsStrings.clinicTitle.tr(),
          subtitle: SettingsStrings.clinicIntro.tr(),
        ),
        Expanded(
          child: BlocBuilder<ClinicCubit, StreamState<ClinicEntity?>>(
            builder: (BuildContext context, StreamState<ClinicEntity?> state) {
              if (state is! SuccessStreamState<ClinicEntity?> || state.data == null) {
                return const AppSkeleton(rows: 2);
              }
              return Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                  // Keyed by the saved value, so the field follows a change from another PC.
                  child: _IdleForm(
                    key: ValueKey<int>(state.data!.idleLockMinutes),
                    clinic: state.data!,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _IdleForm extends StatefulWidget {
  const _IdleForm({required this.clinic, super.key});

  final ClinicEntity clinic;

  @override
  State<_IdleForm> createState() => _IdleFormState();
}

class _IdleFormState extends State<_IdleForm> {
  late final TextEditingController _minutes = TextEditingController(
    text: '${widget.clinic.idleLockMinutes}',
  );

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<IdleSaveCubit, IdleSaveState>(
      listener: (BuildContext context, IdleSaveState state) {
        if (state is IdleSaveDone) {
          AppToast.show(context, message: SettingsStrings.idleSaved.tr(), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, IdleSaveState state) {
        final bool busy = state is IdleSaveBusy;
        final Failure? failure = state is IdleSaveIdle ? state.failure : null;
        return OnlineScope(
          builder: (BuildContext context, bool online) {
            return AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s16,
                children: <Widget>[
                  if (!online)
                    AppStatusChip(
                      key: const ValueKey<String>('clinic_offline_hint'),
                      label: SettingsStrings.needsInternetHint.tr(),
                      tone: AppTone.info,
                      icon: AppIcons.syncOffline,
                    ),
                  FormNotice(failure: failure),
                  AppTextField(
                    key: const ValueKey<String>('idle_minutes'),
                    controller: _minutes,
                    label: SettingsStrings.idleLabel.tr(),
                    help: SettingsStrings.idleHelp.tr(),
                    ltr: true,
                    enabled: online,
                    errorText:
                        fieldError(failure, AuthFields.idleMinutes) ??
                        (failure is ValidationFailure ? failure.messageKey.tr() : null),
                    onSubmitted: (_) => _save(context),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AppButton(
                      key: const ValueKey<String>('idle_save'),
                      label: SettingsStrings.idleSave.tr(),
                      isLoading: busy,
                      onPressed: online && !busy ? () => _save(context) : null,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _save(BuildContext context) {
    context.read<IdleSaveCubit>().save(int.tryParse(_minutes.text.trim()));
  }
}
