import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class ApprovalPolicyState extends Equatable {
  const ApprovalPolicyState({
    this.policy = const ApprovalPolicy(),
    this.busy = false,
    this.failure,
    this.saved = 0,
  });

  final ApprovalPolicy policy;
  final bool busy;
  final Failure? failure;
  final int saved;

  @override
  List<Object?> get props => <Object?>[policy.toJson().toString(), busy, failure, saved];
}

/// Settings → Approvals and limits policy: shows `settings.approval` and saves it through
/// `set_clinic_rules` (online, needs `settings.clinic`; the server validates every key).
class ApprovalPolicyCubit extends Cubit<ApprovalPolicyState> {
  ApprovalPolicyCubit({
    required this.member,
    required WatchClinicRulesUsecase watchRules,
    required this.saveRules,
  }) : super(const ApprovalPolicyState()) {
    _sub = watchRules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
      r.fold(
        (_) {},
        (ClinicRules v) => _emit(
          ApprovalPolicyState(
            policy: v.approval,
            busy: state.busy,
            failure: state.failure,
            saved: state.saved,
          ),
        ),
      );
    });
  }

  final CurrentMember? member;
  final SaveClinicRulesUsecase saveRules;
  StreamSubscription<dynamic>? _sub;

  void _emit(ApprovalPolicyState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> save(ApprovalPolicy p) async {
    if (p.expiry == ExpiryMode.afterHours &&
        (p.expiryHours == null || p.expiryHours! < 1 || p.expiryHours! > 72)) {
      _emit(
        ApprovalPolicyState(
          policy: state.policy,
          saved: state.saved,
          failure: const ValidationFailure(field: 'expiry_hours', messageKey: 'policy.err_hours'),
        ),
      );
      return;
    }
    _emit(ApprovalPolicyState(policy: state.policy, busy: true, saved: state.saved));
    final Either<Failure, Unit> r = await saveRules(
      params: SaveClinicRulesParams(
        patch: <String, dynamic>{'approvals': p.toJson()},
        member: member,
      ),
    );
    _emit(
      r.fold(
        (Failure f) => ApprovalPolicyState(policy: state.policy, failure: f, saved: state.saved),
        (_) => ApprovalPolicyState(policy: p, saved: state.saved + 1),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
