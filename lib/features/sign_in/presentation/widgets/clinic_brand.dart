import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_lock_screen.dart';

/// The clinic panel of the lock screen (review D item 8): the clinic's name and cached logo, a greeting by the
/// clinic's (trusted) time, whether this PC is up to date, and the line of the day.
ClinicBrand clinicLockBrand(BuildContext context, String clinicName) {
  final DateTime now = getIt.isRegistered<ClockService>()
      ? getIt<ClockService>().now()
      : DateTime.now().toUtc();
  final ClinicNow local = ClinicTime.at(now, ClinicTime.clinicZone);
  final String greeting =
      (local.minutes < 12 * 60 ? AuthStrings.brandGreetMorning : AuthStrings.brandGreetEvening)
          .tr();
  final int day = local.date.difference(DateTime(local.date.year)).inDays;
  String? syncLine;
  bool online = true;
  SyncStatusCubit? sync;
  try {
    sync = context.read<SyncStatusCubit>();
  } on Object {
    sync = null;
  }
  final StreamState<SyncStatusEntity>? s = sync?.state;
  if (s is SuccessStreamState<SyncStatusEntity>) {
    final SyncStatusEntity e = s.data;
    if (e.state == SyncState.offline) {
      online = false;
      syncLine = AuthStrings.brandSyncOffline.tr();
    } else if (e.lastContactAt != null) {
      syncLine = AuthStrings.brandSyncOk.tr(args: <String>[_ago(now.difference(e.lastContactAt!))]);
    }
  }
  return ClinicBrand(
    name: clinicName,
    logo: getIt.isRegistered<LogoCache>() ? () => getIt<LogoCache>().bytes() : null,
    greeting: greeting,
    syncLine: syncLine,
    syncOnline: online,
    dailyIndex: day,
  );
}

String _ago(Duration d) {
  if (d.inMinutes < 60) {
    return DevicesStrings.agoMinutes.tr(args: <String>['${d.inMinutes < 1 ? 1 : d.inMinutes}']);
  }
  if (d.inHours < 48) {
    return DevicesStrings.agoHours.tr(args: <String>['${d.inHours}']);
  }
  return DevicesStrings.agoDays.counted(d.inDays);
}
