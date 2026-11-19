import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/price_exceptions_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/prices_setup_cubit.dart';
import 'package:synapse/features/catalog/presentation/prices_setup_view.dart';

/// Page 4 of the setup guide, "How much does each service cost?" (specs/012 US5): the body only,
/// for the guide's page frame (which scrolls). It builds its own cubits from the service locator,
/// the same constructors the catalog screens use, and writes offline.
class PricesPage extends StatelessWidget {
  const PricesPage({super.key, this.reviewMode = false});

  /// The guide was finished: the page shows what is saved, still editable.
  final bool reviewMode;

  static CurrentMember? _member(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked ? s.member : null;
  }

  /// The clinic's money rule ("round to") as a bulk rounding step: the step of exactly that size,
  /// else the largest one under it, else none.
  static RoundingStep stepFor(int roundMinor, CurrencyCode currency) {
    RoundingStep best = RoundingStep.none;
    for (final RoundingStep s in RoundingStep.values) {
      final int unit = s.mainUnits * currency.scale;
      if (unit > 0 && unit <= roundMinor) {
        best = s;
      }
    }
    return best;
  }

  static Future<void> _applyClinicRounding(BulkChangeCubit cubit, CurrencyCode currency) async {
    final Either<Failure, MoneySettings> r = await getIt<LoadMoneySettingsUsecase>()(
      params: const NoParams(),
    );
    final MoneySettings? settings = r.fold((_) => null, (MoneySettings m) => m);
    if (settings != null && !cubit.isClosed) {
      cubit.setStep(stepFor(settings.roundMinor, currency));
    }
  }

  @override
  Widget build(BuildContext context) {
    final CurrentMember? member = _member(context);
    return BlocProvider<PricesSetupCubit>(
      create: (_) => PricesSetupCubit(
        watchServicesUsecase: getIt(),
        watchDepartmentsUsecase: getIt(),
        watchCurrencyUsecase: getIt(),
        watchExceptionsUsecase: getIt(),
        setClinicPriceUsecase: getIt(),
        member: member,
      )..watch(),
      child: Builder(
        builder: (BuildContext context) => PricesSetupView(
          reviewMode: reviewMode,
          createBulkCubit: (BulkMode mode) {
            final BulkChangeCubit cubit = BulkChangeCubit(
              planUsecase: getIt(),
              applyUsecase: getIt(),
              planSetAllUsecase: getIt(),
              member: member,
              mode: mode,
            );
            final CurrencyCode? currency = context.read<PricesSetupCubit>().state.currency;
            if (currency != null) {
              unawaited(_applyClinicRounding(cubit, currency));
            }
            return cubit;
          },
          createExceptionsCubit: (String itemId) => PriceExceptionsCubit(
            itemId: itemId,
            member: member,
            watchOverridesUsecase: getIt(),
            watchBranchesUsecase: getIt(),
            watchDoctorsUsecase: getIt(),
            watchCurrencyUsecase: getIt(),
            setBranchPriceUsecase: getIt(),
            setDoctorPriceUsecase: getIt(),
          ),
        ),
      ),
    );
  }
}
