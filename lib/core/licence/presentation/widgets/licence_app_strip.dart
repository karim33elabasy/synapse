import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/licence_text.dart';
import 'package:synapse/core/licence/presentation/renewal_sheet.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';

/// The one licence banner at the top of every screen (ui-contract §2). It shows nothing when
/// there is nothing to say, and it cannot be dismissed.
class LicenceAppStrip extends StatelessWidget {
  const LicenceAppStrip({super.key});

  @override
  Widget build(BuildContext context) {
    // A host with no licence cubit (a bare test shell) simply has no banner.
    try {
      context.read<LicenceCubit>();
    } on Object {
      return const SizedBox.shrink();
    }
    return BlocBuilder<LicenceCubit, LicenceView>(
      buildWhen: (LicenceView a, LicenceView b) => a.strip != b.strip,
      builder: (BuildContext context, LicenceView v) {
        final LicenceStrip strip = v.strip;
        final bool renew = switch (strip) {
          EndingSoonStrip() || InGraceStrip() || PendingExpiryStrip() || ExpiredStrip() => true,
          _ => false,
        };
        final bool contact = strip is SuspendedStrip || strip is PendingSuspensionStrip;
        final String? message = _message(context, v);
        if (message == null) {
          return const SizedBox.shrink();
        }
        return AppAlertStrip(
          message: message,
          tone: _tone(strip),
          actionLabel: renew
              ? LicenceStrings.actionRenew.tr()
              : contact
              ? LicenceStrings.actionContact.tr()
              : null,
          onAction: renew || contact ? () => showRenewalSheet(context) : null,
        );
      },
    );
  }

  static AppAlertTone _tone(LicenceStrip s) => switch (s) {
    EndingSoonStrip() => AppAlertTone.info,
    InGraceStrip() ||
    PendingSuspensionStrip() ||
    PendingExpiryStrip() ||
    OfflineWarnStrip() ||
    ClockWrongStrip() => AppAlertTone.warning,
    ExpiredStrip() || SuspendedStrip() || OfflineReadOnlyStrip() => AppAlertTone.danger,
    NoStrip() => AppAlertTone.info,
  };

  static String? _message(BuildContext context, LicenceView v) {
    final LicenceStrip s = v.strip;
    final bool trial = v.period?.status == 'trial';
    return switch (s) {
      NoStrip() => null,
      SuspendedStrip() => LicenceStrings.stripSuspended.tr(),
      ExpiredStrip(:final DateTime? endedOn) =>
        (trial ? LicenceStrings.stripExpiredTrial : LicenceStrings.stripExpired).tr(
          args: <String>[endedOn == null ? '' : licenceDate(context, endedOn)],
        ),
      OfflineReadOnlyStrip(:final int days) => LicenceStrings.stripOfflineReadOnly.tr(
        args: <String>[licenceDays(days)],
      ),
      PendingSuspensionStrip() => LicenceStrings.stripPendingSuspension.tr(),
      PendingExpiryStrip() => LicenceStrings.stripPendingExpiry.tr(),
      OfflineWarnStrip(:final int days, :final int left) => LicenceStrings.stripOfflineWarn.tr(
        args: <String>[licenceDays(days), licenceDays(left)],
      ),
      InGraceStrip(:final DateTime until) =>
        (trial ? LicenceStrings.stripGraceTrial : LicenceStrings.stripGrace).tr(
          args: <String>[licenceDate(context, until)],
        ),
      EndingSoonStrip() when v.endsOn == null => null,
      EndingSoonStrip(:final int days, :final bool isTrial) =>
        days <= 0
            ? (isTrial ? LicenceStrings.stripEndsTodayTrial : LicenceStrings.stripEndsToday).tr()
            : (isTrial ? LicenceStrings.stripEndingTrial : LicenceStrings.stripEnding).tr(
                args: <String>[licenceDays(days), licenceDate(context, v.endsOn!)],
              ),
      ClockWrongStrip() => LicenceStrings.stripClockWrong.tr(),
    };
  }
}
