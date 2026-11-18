import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/my_panel/presentation/manager/change_password_cubit.dart';
import 'package:synapse/features/sign_in/presentation/widgets/password_setup.dart';

/// Opens "Change my password" beside the screen (online). The same fields as the forced change
/// after an Owner reset.
Future<void> showChangePasswordSheet(
  BuildContext context, {
  required ChangePasswordCubit Function() createCubit,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<ChangePasswordCubit>(
        create: (_) => createCubit(),
        child: BlocConsumer<ChangePasswordCubit, ChangePasswordState>(
          listener: (BuildContext context, ChangePasswordState state) {
            if (state is ChangePasswordDone) {
              Navigator.of(sheet).pop();
              AppToast.show(
                context,
                message: AuthStrings.panelPasswordSaved.tr(),
                tone: AppTone.success,
              );
            }
          },
          builder: (BuildContext context, ChangePasswordState state) {
            final Failure? failure = state is ChangePasswordIdle ? state.failure : null;
            return AppSideSheet(
              title: AuthStrings.panelChangePassword.tr(),
              closeTooltip: AuthStrings.panelChangePassword.tr(),
              onCloseRequested: () => Navigator.of(sheet).pop(),
              child: PasswordSetup(
                busy: state is ChangePasswordBusy,
                failure: failure,
                onSave: (String password, String confirm) =>
                    context.read<ChangePasswordCubit>().save(password: password, confirm: confirm),
              ),
            );
          },
        ),
      );
    },
  );
}
