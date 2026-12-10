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
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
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
import 'package:synapse/features/settings/presentation/search/settings_anchor.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/settings/presentation/widgets/clinic_rules_sections.dart';
import 'package:synapse/features/settings/presentation/widgets/idle_device_card.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/staff_forms.dart';
import 'package:synapse/features/settings/presentation/widgets/storage_meter_card.dart';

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
              final Widget idle = _IdleForm(
                // Keyed by the saved value, so the field follows a change from another PC.
                key: ValueKey<int>(state.data!.idleLockMinutes),
                clinic: state.data!,
              );
              if (!ClinicRulesSections.available(context)) {
                return SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSizes.s16,
                        children: <Widget>[
                          SettingsAnchor(id: SettingsAnchors.clinicIdle, child: idle),
                          IdleDeviceCard(clinicMinutes: state.data!.idleLockMinutes),
                          const StorageMeterCard(),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return SingleChildScrollView(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s16,
                      children: <Widget>[
                        SettingsAnchor(id: SettingsAnchors.clinicIdle, child: idle),
                        IdleDeviceCard(clinicMinutes: state.data!.idleLockMinutes),
                        const ClinicRulesSections(),
                        const StorageMeterCard(),
                      ],
                    ),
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
  /// Quick choices shown above the field.
  static const List<int> _presets = <int>[3, 5, 10, 15, 30];

  late final TextEditingController _minutes = TextEditingController(
    text: '${widget.clinic.idleLockMinutes}',
  )..addListener(_onTyped);

  void _onTyped() => setState(() {});

  @override
  void dispose() {
    _minutes
      ..removeListener(_onTyped)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocConsumer<IdleSaveCubit, IdleSaveState>(
      listener: (BuildContext context, IdleSaveState state) {
        if (state is IdleSaveDone) {
          AppToast.show(context, message: SettingsStrings.idleSaved.tr(), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, IdleSaveState state) {
        final bool busy = state is IdleSaveBusy;
        final Failure? failure = state is IdleSaveIdle ? state.failure : null;
        final int? typed = int.tryParse(_minutes.text.trim());
        return OnlineScope(
          builder: (BuildContext context, bool online) {
            return AppCard(
              padding: const EdgeInsets.all(AppSizes.s24),
              child: Column(
                // Only as tall as its content: the card must not run to the bottom.
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _Header(colors: c),
                  const SizedBox(height: AppSizes.s20),
                  if (!online) ...<Widget>[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppStatusChip(
                        key: const ValueKey<String>('clinic_offline_hint'),
                        label: SettingsStrings.needsInternetHint.tr(),
                        tone: AppTone.info,
                        icon: AppIcons.syncOffline,
                      ),
                    ),
                    const SizedBox(height: AppSizes.s16),
                  ],
                  FormNotice(failure: failure),
                  Text(
                    SettingsStrings.idleQuick.tr(),
                    style: context.type.label.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: AppSizes.s8),
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      for (final int m in _presets)
                        AppChip(
                          key: ValueKey<String>('idle_preset_$m'),
                          label: SettingsStrings.idlePreset.tr(args: <String>['$m']),
                          selected: typed == m,
                          onPressed: online && !busy ? () => _minutes.text = '$m' : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSizes.s20),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: AppTextField(
                        key: const ValueKey<String>('idle_minutes'),
                        controller: _minutes,
                        label: SettingsStrings.idleLabel.tr(),
                        help: SettingsStrings.infoIdle.tr(),
                        description: SettingsStrings.descIdle.tr(),
                        ltr: true,
                        enabled: online,
                        suffix: Text(
                          SettingsStrings.idleUnit.tr(),
                          style: context.type.label.copyWith(color: c.textMuted),
                        ),
                        errorText:
                            fieldError(failure, AuthFields.idleMinutes) ??
                            (failure is ValidationFailure ? failure.messageKey.tr() : null),
                        onSubmitted: (_) => _save(context),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSizes.s24),
                  Divider(height: 1, thickness: 1, color: c.border),
                  const SizedBox(height: AppSizes.s16),
                  Row(
                    children: <Widget>[
                      Icon(AppIcons.pc, size: AppSizes.iconDesktop, color: c.textMuted),
                      const SizedBox(width: AppSizes.s8),
                      Expanded(
                        child: Text(
                          SettingsStrings.idleCurrent.tr(
                            args: <String>['${widget.clinic.idleLockMinutes}'],
                          ),
                          style: context.type.caption.copyWith(color: c.textMuted),
                        ),
                      ),
                      const SizedBox(width: AppSizes.s16),
                      AppButton(
                        key: const ValueKey<String>('idle_save'),
                        label: SettingsStrings.idleSave.tr(),
                        isLoading: busy,
                        onPressed: online && !busy ? () => _save(context) : null,
                      ),
                    ],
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

/// The card's title: a lock in a soft tile, "Auto-lock" and what the setting does.
class _Header extends StatelessWidget {
  const _Header({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final AppColors c = colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: AppSizes.s40,
          height: AppSizes.s40,
          decoration: BoxDecoration(
            color: c.primarySoft,
            borderRadius: BorderRadius.circular(AppSizes.rLg),
          ),
          child: Icon(AppIcons.lock, size: AppSizes.iconDesktop, color: c.primary),
        ),
        const SizedBox(width: AppSizes.s16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                SettingsStrings.idleTitle.tr(),
                style: context.type.title.copyWith(color: c.textPrimary),
              ),
              const SizedBox(height: AppSizes.s4),
              Text(
                SettingsStrings.idleHelp.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
