import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/sign_in/presentation/manager/register_pc_cubit.dart';
import 'package:synapse/features/sign_in/presentation/register_args.dart';
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';
import 'package:synapse/features/sign_in/presentation/widgets/welcome_frame.dart';

/// The Owner chooses which branch this PC is in and names it.
class RegisterPcScreen extends StatefulWidget {
  const RegisterPcScreen({required this.memberId, super.key});

  final String memberId;

  @override
  State<RegisterPcScreen> createState() => _RegisterPcScreenState();
}

class _RegisterPcScreenState extends State<RegisterPcScreen> {
  final TextEditingController _name = TextEditingController();
  String? _branchId;

  @override
  void initState() {
    super.initState();
    context.read<RegisterPcCubit>().load(widget.memberId);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// What is still missing, in plain words; null when the PC can be set up.
  String? get _missing {
    if (_branchId == null) {
      return DevicesStrings.registerPickBranch.tr();
    }
    final ValidationFailure? invalid = AuthValidators.pcName(_name.text);
    return invalid?.messageKey.tr();
  }

  Future<void> _submit() async {
    if (_missing != null) {
      return;
    }
    final RegisterPcCubit cubit = context.read<RegisterPcCubit>();
    final String name = _name.text.trim();
    final bool confirm = await cubit.needsPracticeConfirmation();
    if (!mounted) {
      return;
    }
    if (confirm) {
      context.go(
        AppRoutes.practiceData,
        extra: RegisterArgs(memberId: widget.memberId, branchId: _branchId!, name: name),
      );
    } else {
      await cubit.register(memberId: widget.memberId, branchId: _branchId!, name: name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RegisterPcCubit, RegisterPcState>(
      listener: (BuildContext context, RegisterPcState state) {
        if (state is RegisterPcDone) {
          context.go(AppRoutes.root);
        }
      },
      builder: (BuildContext context, RegisterPcState state) {
        return WelcomeFrame(
          title: DevicesStrings.registerTitle.tr(),
          intro: DevicesStrings.registerIntro.tr(),
          child: switch (state) {
            RegisterPcLoading() => const Padding(
              padding: EdgeInsets.all(AppSizes.s24),
              child: Center(child: CircularProgressIndicator()),
            ),
            RegisterPcLoadFailed(:final Failure failure) => AppErrorState(
              message: failure.messageKey.tr(),
              retryLabel: ErrorStrings.tryAgain.tr(),
              onRetry: () => context.read<RegisterPcCubit>().load(widget.memberId),
            ),
            RegisterPcReady(:final List<BranchEntity> branches, :final Failure? failure) => _form(
              context,
              branches,
              failure,
              busy: false,
            ),
            RegisterPcBusy(:final List<BranchEntity> branches) => _form(
              context,
              branches,
              null,
              busy: true,
            ),
            RegisterPcDone() => const SizedBox.shrink(),
          },
        );
      },
    );
  }

  Widget _form(
    BuildContext context,
    List<BranchEntity> branches,
    Failure? failure, {
    required bool busy,
  }) {
    if (branches.length == 1 && _branchId == null) {
      _branchId = branches.single.id;
    }
    final String? missing = _missing;
    final String? nameError = failure is ValidationFailure ? failure.messageKey.tr() : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (failure != null && failure is! ValidationFailure) ...<Widget>[
          FailureBanner(failure: failure),
          const SizedBox(height: AppSizes.s16),
        ],
        Text(
          DevicesStrings.fieldsBranch.tr(),
          style: context.type.label.copyWith(color: context.colors.textSecondary),
        ),
        const SizedBox(height: AppSizes.s4),
        if (branches.isEmpty)
          Text(
            DevicesStrings.registerNoBranches.tr(),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          )
        else
          for (final BranchEntity b in branches)
            AppListTile(
              key: ValueKey<String>('branch_${b.id}'),
              title: b.name,
              leading: Icon(AppIcons.branch, size: 20, color: context.colors.textMuted),
              trailing: AppStatusChip(label: b.code),
              selected: _branchId == b.id,
              onPressed: busy ? null : () => setState(() => _branchId = b.id),
            ),
        const SizedBox(height: AppSizes.s16),
        AppTextField(
          key: const ValueKey<String>('pc_name'),
          controller: _name,
          label: DevicesStrings.fieldsPcName.tr(),
          hint: DevicesStrings.registerPcNameHint.tr(),
          errorText: nameError,
          enabled: !busy,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSizes.s20),
        AppButton(
          key: const ValueKey<String>('register_button'),
          label: DevicesStrings.registerAction.tr(),
          size: AppButtonSize.lg,
          expand: true,
          isLoading: busy,
          onPressed: missing == null ? _submit : null,
        ),
        if (missing != null) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          Text(
            missing,
            textAlign: TextAlign.center,
            style: context.type.caption.copyWith(color: context.colors.textMuted),
          ),
        ],
      ],
    );
  }
}
