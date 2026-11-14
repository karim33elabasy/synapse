import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/manager/booking_settings_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/booking_settings_form.dart';

/// The doctor profile's Booking tab (specs/004 T056). Shows nothing without a booking factory.
class DoctorBookingTab extends StatelessWidget {
  const DoctorBookingTab({required this.doctorId, required this.canEdit, super.key});

  final String doctorId;
  final bool canEdit;

  /// Whether the route can show this tab.
  static bool available(BuildContext context) =>
      readOptional<BookingFactory>(context)?.createDoctorBookingCubit != null;

  @override
  Widget build(BuildContext context) {
    final BookingFactory? f = readOptional<BookingFactory>(context);
    if (f?.createDoctorBookingCubit == null) {
      return const SizedBox.shrink();
    }
    return BlocProvider<DoctorBookingCubit>(
      create: (_) => f!.createDoctorBookingCubit!(doctorId)..start(),
      child: BlocConsumer<DoctorBookingCubit, BookingSettingsState>(
        listenWhen: (BookingSettingsState a, BookingSettingsState b) =>
            a.saved != b.saved || (b.failure != null && a.failure != b.failure),
        listener: (BuildContext context, BookingSettingsState s) => s.failure != null
            ? AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger)
            : AppToast.show(
                context,
                message: BookingStrings.settingsSaved.tr(),
                tone: AppTone.success,
              ),
        builder: (BuildContext context, BookingSettingsState s) {
          final BookingSettings? settings = s.settings;
          if (settings == null) {
            return const AppSkeleton(rows: 3);
          }
          final DoctorBookingCubit cubit = context.read<DoctorBookingCubit>();
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s12,
              children: <Widget>[
                if (!s.ownRow) AppStatusChip(label: BookingStrings.settingsUsingClinic.tr()),
                BookingSettingsForm(
                  // A new key rebuilds the fields when the stored values change.
                  key: ValueKey<Object>(settings.toMap().toString()),
                  // Without an own row the doctor follows the specialty or the clinic.
                  initial: s.ownRow ? settings : settings.copyWith(followUpMode: () => null),
                  followUpInherits: true,
                  readOnly: !canEdit,
                  actions: (BookingSettings? Function() current) => <Widget>[
                    if (s.ownRow)
                      AppButton(
                        key: const ValueKey<String>('booking_use_clinic'),
                        label: BookingStrings.settingsUseClinic.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: s.busy ? null : () => unawaited(cubit.save(null)),
                      ),
                    AppButton(
                      key: const ValueKey<String>('booking_save'),
                      label: BookingStrings.settingsSave.tr(),
                      isLoading: s.busy,
                      onPressed: s.busy
                          ? null
                          : () {
                              final BookingSettings? v = current();
                              if (v != null) {
                                unawaited(cubit.save(v));
                              } else {
                                AppToast.show(
                                  context,
                                  message: BookingStrings.settingsInvalid.tr(),
                                  tone: AppTone.danger,
                                );
                              }
                            },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
