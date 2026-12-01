import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/online_booking_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/online_booking_block.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_key_editor.dart';

/// The online booking of one specialty (specs/024 US8), from the specialty form: the same block as Settings ›
/// Booking, for the specialty's value in every branch. Changes are saved at once (online).
Future<void> showSpecialtyOnlineBooking(
  BuildContext context, {
  required String departmentId,
  required PolicyRepository repo,
  required AppDatabase db,
  required bool canEdit,
  OnlinePresetRemote? presets,
}) {
  return showAppDialog<void>(
    context,
    builder: (BuildContext _) => BlocProvider<BookingPoliciesCubit>(
      create: (_) => BookingPoliciesCubit(repo: repo, db: db, presets: presets),
      child: _SpecialtyOnline(departmentId: departmentId, canEdit: canEdit),
    ),
  );
}

class _SpecialtyOnline extends StatelessWidget {
  const _SpecialtyOnline({required this.departmentId, required this.canEdit});

  final String departmentId;
  final bool canEdit;

  PolicyNode? _node(BookingPoliciesState s) {
    for (final PolicyNode n in s.nodes) {
      if (n.level == PolicyLevel.department && n.id == departmentId) {
        return n;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BookingPoliciesCubit, BookingPoliciesState>(
      listener: (BuildContext context, BookingPoliciesState s) {
        final PolicyNode? n = _node(s);
        if (n != null && s.selected?.key != n.key) {
          context.read<BookingPoliciesCubit>().select(n);
        }
      },
      builder: (BuildContext context, BookingPoliciesState s) {
        final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>();
        final PolicyNode? n = _node(s);
        return AppDialog(
          title: n == null
              ? OnlineBookingStrings.obTitle.tr()
              : '${OnlineBookingStrings.obTitle.tr()} · ${n.name}',
          body: SizedBox(
            width: 720,
            height: 560,
            child: n == null || s.loading
                ? const AppSkeleton()
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        if (s.failure != null)
                          Text(
                            s.failure!.messageKey.tr(),
                            style: context.type.body.copyWith(color: context.colors.danger),
                          ),
                        OnlineBookingBlock(
                          inForce: s.settingsAt(n),
                          above: s.settingsAbove(n),
                          sourceText: (PolicyKey k) =>
                              policySourceText(s, n, s.settingsAt(n).from[k], s.overrides(n, k)),
                          overridden: (PolicyKey k) => s.overrides(n, k),
                          level: PolicyLevel.department,
                          canEdit: canEdit,
                          busy: s.busy,
                          onSet: (PolicyKey k, Object v) => cubit.setValue(k, v),
                          onFollow: cubit.follow,
                          onPreset: cubit.applyPreset,
                          doctors: <OnlineDoctorFit>[
                            for (final PolicyNode d in s.doctorsUnder(n))
                              OnlineDoctorFit(name: d.name, policy: s.settingsAt(d).policy),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.close.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}
