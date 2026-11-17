import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/profile_extras_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';

String consentChannelLabel(ConsentChannel c) => switch (c) {
  ConsentChannel.sms => PatientsStrings.consentSms,
  ConsentChannel.whatsapp => PatientsStrings.consentWhatsapp,
  ConsentChannel.call => PatientsStrings.consentCall,
  ConsentChannel.email => PatientsStrings.consentEmail,
}.tr();

String consentStatusLabel(ConsentStatus s) => switch (s) {
  ConsentStatus.agreed => PatientsStrings.consentAllowed,
  ConsentStatus.refused => PatientsStrings.consentDenied,
  ConsentStatus.unknown => PatientsStrings.consentUnknown,
}.tr();

String consentSourceLabel(ConsentSource s) => switch (s) {
  ConsentSource.desk => PatientsStrings.consentSrcDesk,
  ConsentSource.phoneCall => PatientsStrings.consentSrcPhoneCall,
  ConsentSource.paperForm => PatientsStrings.consentSrcPaperForm,
  ConsentSource.patientRequest => PatientsStrings.consentSrcPatientRequest,
}.tr();

/// May the clinic reach this patient on each phone and email? One row per address and channel.
class PatientConsentSection extends StatelessWidget {
  const PatientConsentSection({
    required this.patientId,
    required this.phones,
    required this.email,
    required this.canEdit,
    super.key,
  });

  final String patientId;

  /// E.164 phones on the file (first and second).
  final List<String> phones;
  final String? email;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final bool hasEmail = email != null && email!.trim().isNotEmpty;
    if (phones.isEmpty && !hasEmail) {
      return const SizedBox.shrink();
    }
    final PatientsFactory factory = context.read<PatientsFactory>();
    return BlocProvider<ProfileExtrasCubit>(
      create: (_) => factory.createExtrasCubit(),
      child: AppSection(
        title: PatientsStrings.consentTitle.tr(),
        icon: AppIcons.privacy,
        child: BlocConsumer<ProfileExtrasCubit, ProfileExtrasState>(
          listener: (BuildContext context, ProfileExtrasState state) {
            if (state is FailureProfileExtrasState) {
              AppToast.show(context, message: state.failure.messageKey.tr(), tone: AppTone.danger);
            }
          },
          builder: (BuildContext context, ProfileExtrasState extras) {
            final bool writable =
                canEdit &&
                LicenceWriteScope.canWrite(context) &&
                extras is! SavingProfileExtrasState;
            return BlocBuilder<PatientProfileCubit, StreamState<PatientProfile>>(
              builder: (BuildContext context, StreamState<PatientProfile> state) {
                final List<ChannelConsent> consents = state is SuccessStreamState<PatientProfile>
                    ? state.data.consents
                    : const <ChannelConsent>[];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final String phone in phones)
                      for (final ConsentChannel ch in const <ConsentChannel>[
                        ConsentChannel.sms,
                        ConsentChannel.whatsapp,
                        ConsentChannel.call,
                      ])
                        _row(context, consents, ch, phone, writable),
                    if (hasEmail)
                      _row(
                        context,
                        consents,
                        ConsentChannel.email,
                        email!.trim().toLowerCase(),
                        writable,
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    List<ChannelConsent> consents,
    ConsentChannel channel,
    String address,
    bool writable,
  ) {
    final ChannelConsent? record = consents
        .where((ChannelConsent c) => c.channel == channel && c.address == address)
        .firstOrNull;
    final ConsentStatus current = record?.status ?? ConsentStatus.unknown;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(consentChannelLabel(channel), style: context.type.bodyStrong),
                Text(
                  address,
                  style: context.type.caption.copyWith(color: context.colors.textMuted),
                  textDirection: ui.TextDirection.ltr,
                ),
                if (record != null && current != ConsentStatus.unknown)
                  Text(
                    consentSourceLabel(record.source),
                    style: context.type.caption.copyWith(color: context.colors.textMuted),
                  ),
              ],
            ),
          ),
          IgnorePointer(
            ignoring: !writable,
            child: Opacity(
              opacity: writable ? 1 : 0.6,
              child: AppSegmented<ConsentStatus>(
                value: current,
                segments: <AppSegment<ConsentStatus>>[
                  for (final ConsentStatus s in ConsentStatus.values)
                    AppSegment<ConsentStatus>(value: s, label: consentStatusLabel(s)),
                ],
                onChanged: (ConsentStatus s) => context.read<ProfileExtrasCubit>().setConsent(
                  SetConsentParams(
                    contactId: patientId,
                    channel: channel,
                    address: address,
                    status: s,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
