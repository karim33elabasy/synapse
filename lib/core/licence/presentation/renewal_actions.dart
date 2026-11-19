import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/usecases/open_renewal_contact.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// The clinic as the renewal message names it: its name and a short reference taken from the
/// clinic id (the support desk finds the clinic by it).
class RenewalClinic {
  const RenewalClinic({required this.name, required this.ref});

  final String name;
  final String ref;

  static const RenewalClinic unknown = RenewalClinic(name: '', ref: '');

  static RenewalClinic of(DeviceRegistrationEntity? r) {
    if (r == null) {
      return unknown;
    }
    final String id = r.orgId.replaceAll('-', '');
    final String ref = id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();
    return RenewalClinic(name: r.orgName, ref: ref);
  }

  /// Reads the registration once; any failure gives [unknown] (the message then just names no one).
  static Future<RenewalClinic> load() async {
    try {
      final Either<Failure, DeviceRegistrationEntity?> first =
          await getIt<WatchRegistrationUsecase>()(params: const NoParams()).first;
      final RenewalClinic clinic = first.fold((_) => unknown, of);
      return clinic;
    } on Object {
      return unknown;
    }
  }
}

/// Calls or opens WhatsApp; on failure shows a toast and leaves the number on screen to copy.
Future<void> openRenewal(
  BuildContext context, {
  required RenewalChannel channel,
  required LicenceContact contact,
  required RenewalClinic clinic,
}) async {
  final String message = LicenceStrings.renewMessage.tr(args: <String>[clinic.name, clinic.ref]);
  final Either<Failure, Unit> r = await getIt<OpenRenewalContact>()(
    params: OpenRenewalParams(channel: channel, contact: contact, message: message),
  );
  if (!context.mounted) {
    return;
  }
  r.fold(
    (Failure f) =>
        AppToast.show(context, message: LicenceStrings.renewCannotOpen.tr(), tone: AppTone.warning),
    (_) {},
  );
}
