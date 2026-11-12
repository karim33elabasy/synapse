import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/manager/registration_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/sign_out_section.dart';

/// Read-only facts about this PC: clinic, branch, name, code and app version.
class ThisPcScreen extends StatelessWidget {
  const ThisPcScreen({this.showSignOut = false, super.key});

  /// True in the real app, where somebody is signed in and can sign out of this PC.
  final bool showSignOut;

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
          title: DevicesStrings.thisPcTitle.tr(),
          subtitle: DevicesStrings.thisPcIntro.tr(),
        ),
        Expanded(
          child: BlocBuilder<RegistrationCubit, StreamState<DeviceRegistrationEntity?>>(
            builder: (BuildContext context, StreamState<DeviceRegistrationEntity?> state) {
              if (state is! SuccessStreamState<DeviceRegistrationEntity?> || state.data == null) {
                return const AppSkeleton(rows: 4);
              }
              final DeviceRegistrationEntity r = state.data!;
              return Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                  child: AppCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        AppInfoRow(
                          label: DevicesStrings.fieldsClinic.tr(),
                          value: r.orgName.isEmpty ? '—' : r.orgName,
                        ),
                        AppInfoRow(
                          label: DevicesStrings.fieldsBranch.tr(),
                          value: r.branchName.isEmpty ? r.branchCode : r.branchName,
                        ),
                        AppInfoRow(label: DevicesStrings.fieldsPcName.tr(), value: r.deviceName),
                        AppInfoRow(
                          label: DevicesStrings.fieldsPcCode.tr(),
                          value: '${r.branchCode}-${r.deviceCode}',
                          ltrValue: true,
                        ),
                        AppInfoRow(
                          label: DevicesStrings.fieldsVersion.tr(),
                          value: AppEnv.appVersion,
                          ltrValue: true,
                        ),
                        if (showSignOut) const SignOutSection(),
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
