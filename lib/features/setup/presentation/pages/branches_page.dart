import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';
import 'package:synapse/features/setup/domain/branch_usecases.dart';
import 'package:synapse/features/setup/domain/rules/branch_rules.dart';
import 'package:synapse/features/setup/presentation/manager/branches_cubit.dart';
import 'package:synapse/features/setup/presentation/widgets/branch_card.dart';
import 'package:synapse/features/setup/presentation/widgets/branch_sheet.dart';

/// Setup page 2, "Where does your clinic work?": a card per branch with its PCs, "Add branch",
/// "Edit" and "Turn off". Changes go online through `manage_branch`; the list is read from this PC.
/// The page provides its own cubit, so it can be placed in the guide or anywhere else.
class BranchesPage extends StatelessWidget {
  const BranchesPage({super.key, this.reviewMode = false});

  /// The guide is finished: the page shows what is saved, without the first-time hint.
  final bool reviewMode;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BranchesCubit>(
      create: (_) => BranchesCubit(
        watchBranches: getIt<WatchBranchesWithDevicesUsecase>(),
        manageBranch: getIt<ManageBranchUsecase>(),
      )..watch(),
      child: _BranchesBody(reviewMode: reviewMode, now: getIt<ClockService>().now),
    );
  }
}

class _BranchesBody extends StatefulWidget {
  const _BranchesBody({required this.reviewMode, required this.now});

  final bool reviewMode;
  final DateTime Function() now;

  @override
  State<_BranchesBody> createState() => _BranchesBodyState();
}

class _BranchesBodyState extends State<_BranchesBody> {
  /// A turn off / turn on is on its way: the buttons wait for it.
  bool _busy = false;

  Future<void> _turnOff(BranchInfo b) async {
    final String body = <String>[
      if (b.doctorNames.isNotEmpty)
        SetupBranchesStrings.doctorsStill.tr(
          args: <String>[b.doctorNames.join(SetupBranchesStrings.nameSeparator.tr())],
        ),
      SetupBranchesStrings.turnOffBody.tr(),
    ].join('\n\n');
    final bool ok = await showAppConfirm(
      context,
      title: SetupBranchesStrings.turnOffTitle.tr(args: <String>[b.name]),
      body: body,
      confirmLabel: SetupBranchesStrings.turnOff.tr(),
      cancelLabel: SetupBranchesStrings.back.tr(),
      danger: true,
    );
    if (ok && mounted) {
      await _setActive(b, active: false);
    }
  }

  Future<void> _setActive(BranchInfo b, {required bool active}) async {
    setState(() => _busy = true);
    final Failure? f = await context.read<BranchesCubit>().manage(
      ManageBranchParams.setActive(branchId: b.id, active: active),
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    AppToast.show(
      context,
      message: f == null
          ? (active ? SetupBranchesStrings.turnedOn : SetupBranchesStrings.turnedOff).tr()
          : branchFailureText(f),
      tone: f == null
          ? AppTone.success
          : (f is NeedsInternetFailure ? AppTone.info : AppTone.danger),
    );
  }

  void _openSheet(List<BranchInfo> all, {BranchInfo? branch}) {
    showBranchSheet(
      context,
      cubit: context.read<BranchesCubit>(),
      branch: branch,
      takenCodes: all.map((BranchInfo b) => b.code).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnlineScope(
      builder: (BuildContext context, bool online) =>
          BlocBuilder<BranchesCubit, StreamState<List<BranchInfo>>>(
            builder: (BuildContext context, StreamState<List<BranchInfo>> state) => switch (state) {
              SuccessStreamState<List<BranchInfo>>(:final List<BranchInfo> data) => _list(
                data,
                online,
              ),
              FailureStreamState<List<BranchInfo>>() => AppErrorState(
                message: SetupBranchesStrings.loadError.tr(),
                retryLabel: SetupBranchesStrings.retry.tr(),
                onRetry: context.read<BranchesCubit>().watch,
              ),
              _ => const AppSkeleton(rows: 3),
            },
          ),
    );
  }

  Widget _list(List<BranchInfo> branches, bool online) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int active = branches.where((BranchInfo b) => b.isActive).length;
    final DateTime now = widget.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        if (!online)
          Text(
            SetupBranchesStrings.offlineHint.tr(),
            key: const ValueKey<String>('branches_offline'),
            style: t.body.copyWith(color: c.warning),
          ),
        if (active == 1 && !widget.reviewMode)
          Text(
            SetupBranchesStrings.singleDone.tr(),
            key: const ValueKey<String>('branches_single_done'),
            style: t.body.copyWith(color: c.textSecondary),
          ),
        for (final BranchInfo b in branches)
          BranchCard(
            key: ValueKey<String>('branch_card_${b.id}'),
            branch: b,
            now: now,
            canTurnOff: BranchRules.canTurnOff(active),
            enabled: !_busy,
            onEdit: () => _openSheet(branches, branch: b),
            onTurnOff: () => _turnOff(b),
            onTurnOn: () => _setActive(b, active: true),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: const ValueKey<String>('setup_branches_add'),
            label: SetupBranchesStrings.addBranch.tr(),
            icon: AppIcons.add,
            variant: AppButtonVariant.secondary,
            onPressed: _busy ? null : () => _openSheet(branches),
          ),
        ),
      ],
    );
  }
}
