import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/roles/data/datasources/local_roles_datasource.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';
import 'package:synapse/features/roles/presentation/cubit/role_editor_cubit.dart';
import 'package:synapse/features/roles/presentation/role_editor_screen.dart';

/// Loads what the editor needs (the role, the branches, the clinic's discount mode), then shows it.
/// [roleId] is `new` for a new role; [copyOf] a role to start from is not used here (copy has its
/// own action on the list).
class RoleEditorPage extends StatefulWidget {
  const RoleEditorPage({required this.roleId, super.key});

  final String roleId;

  @override
  State<RoleEditorPage> createState() => _RoleEditorPageState();
}

class _Loaded {
  const _Loaded(this.role, this.branches, this.mode, this.currency);

  final Role? role;
  final List<BranchEntity> branches;
  final DiscountLimitMode mode;
  final CurrencyCode currency;
}

class _RoleEditorPageState extends State<RoleEditorPage> {
  late Future<_Loaded?> _load = _fetch();

  Future<_Loaded?> _fetch() async {
    final List<BranchEntity> branches = await getIt<LocalRolesDatasource>().branches();
    final Either<Failure, ClinicRules> rules = await getIt<WatchClinicRulesUsecase>()(
      params: const NoParams(),
    ).first;
    final DiscountLimitMode mode = rules.fold(
      (Failure _) => DiscountLimitMode.percent,
      (ClinicRules r) => r.approval.discountLimitMode,
    );
    final CurrencyCode currency = CurrencyCode.of(
      rules.fold((Failure _) => 'EGP', (ClinicRules r) => r.currency),
    );
    Role? role;
    if (widget.roleId != 'new') {
      final Either<Failure, List<Role>> all = await getIt<WatchRolesUsecase>()(
        params: const NoParams(),
      ).first;
      role = all.fold((Failure _) => null, (List<Role> l) {
        for (final Role r in l) {
          if (r.id == widget.roleId) {
            return r;
          }
        }
        return null;
      });
      if (role == null) {
        return null;
      }
    }
    return _Loaded(role, branches, mode, currency);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Loaded?>(
    future: _load,
    builder: (BuildContext context, AsyncSnapshot<_Loaded?> snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const AppSkeleton(rows: 4);
      }
      final _Loaded? d = snap.data;
      if (d == null) {
        // The role is gone (deleted on another PC) or loading failed: never a skeleton forever.
        return AppErrorState(
          message: (snap.hasError ? ErrorStrings.generic : ErrorStrings.notFound).tr(),
          retryLabel: ErrorStrings.tryAgain.tr(),
          onRetry: () => setState(() => _load = _fetch()),
        );
      }
      return BlocProvider<RoleEditorCubit>(
        create: (_) => RoleEditorCubit(original: d.role, save: getIt()),
        child: RoleEditorScreen(branches: d.branches, mode: d.mode, currency: d.currency),
      );
    },
  );
}
