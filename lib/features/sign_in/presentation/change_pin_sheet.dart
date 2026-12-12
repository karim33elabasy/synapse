import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/sign_in/presentation/manager/change_pin_cubit.dart';
import 'package:synapse/features/sign_in/presentation/widgets/pin_setup.dart';

/// Opens "Change my PIN" beside the screen. The new PIN replaces the old one on every PC where
/// the member is signed in, the next time each PC is online (FR-008a).
Future<void> showChangePinSheet(
  BuildContext context, {
  required ChangePinCubit Function() createCubit,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<ChangePinCubit>(
        create: (_) => createCubit(),
        child: BlocConsumer<ChangePinCubit, ChangePinState>(
          listener: (BuildContext context, ChangePinState state) {
            if (state is ChangePinDone) {
              Navigator.of(sheet).pop();
              AppToast.show(context, message: AuthStrings.pinSaved.tr(), tone: AppTone.success);
            }
          },
          builder: (BuildContext context, ChangePinState state) {
            final Failure? failure = state is ChangePinIdle ? state.failure : null;
            return AppSideSheet(
              title: AuthStrings.pinChooseTitle.tr(),
              closeTooltip: AuthStrings.pinChooseTitle.tr(),
              onCloseRequested: () => Navigator.of(sheet).pop(),
              child: PinSetup(
                length: context.read<ChangePinCubit>().pinLength,
                busy: state is ChangePinBusy,
                failure: failure,
                onSave: (String pin, String confirm) =>
                    context.read<ChangePinCubit>().save(pin: pin, confirm: confirm),
              ),
            );
          },
        ),
      );
    },
  );
}
