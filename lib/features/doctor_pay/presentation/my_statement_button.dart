import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/statement_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/statement_screen.dart';

/// "My statement" in the room (specs/015 US4 T040, R14): shown only to the signed-in doctor, for
/// their own doctor id, while their plan in force lets them see it (`show_statement`). It opens
/// over the room, so a room-only member never leaves it.
class MyStatementButton extends StatefulWidget {
  const MyStatementButton({required this.doctorId, super.key});

  /// The signed-in member's own doctor id (never another doctor's).
  final String doctorId;

  @override
  State<MyStatementButton> createState() => _MyStatementButtonState();
}

class _MyStatementButtonState extends State<MyStatementButton> {
  DoctorPayFactory? _factory;
  bool _looked = false;

  String get doctorId => widget.doctorId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_looked) {
      _looked = true;
      _factory = readDoctorPayFactory(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DoctorPayFactory? f = _factory;
    if (f == null) {
      return const SizedBox.shrink();
    }
    return AppWatchBuilder<List<PayPlan>>(
      watch: () => f.watchPlans(doctorId),
      watchKey: doctorId,
      builder: (BuildContext context, AsyncSnapshot<List<PayPlan>> snap) {
        final PayPlan? plan = planOn(snap.data ?? const <PayPlan>[], f.today());
        if (plan == null || !plan.showStatement) {
          return const SizedBox.shrink();
        }
        return AppButton(
          key: const ValueKey<String>('room_my_statement'),
          label: DoctorPayStrings.myStatement.tr(),
          icon: AppIcons.receipt,
          variant: AppButtonVariant.secondary,
          onPressed: () => unawaited(_open(context, f)),
        );
      },
    );
  }

  Future<void> _open(BuildContext context, DoctorPayFactory f) async {
    final String doctorName = await f.doctorName(doctorId);
    if (!context.mounted) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext pageContext) => RepositoryProvider<DoctorPayFactory>.value(
          value: f,
          child: Scaffold(
            backgroundColor: pageContext.colors.canvas,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.s24),
                child: BlocProvider<StatementCubit>(
                  create: (_) => f.createStatementCubit(doctorId)..start(),
                  child: StatementScreen(
                    doctorId: doctorId,
                    doctorName: doctorName,
                    currency: CurrencyCode.of(f.currency),
                    mine: true,
                    leading: AppIconButton(
                      key: const ValueKey<String>('my_statement_close'),
                      icon: AppIcons.close,
                      tooltip: CommonStrings.close.tr(),
                      onPressed: () => Navigator.of(pageContext).pop(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
