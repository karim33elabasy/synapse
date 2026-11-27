import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/specialty_setup_cubit.dart';
import 'package:synapse/features/catalog/presentation/service_sheet.dart';
import 'package:synapse/features/catalog/presentation/specialties_setup_view.dart';

/// Page 3 of the setup guide, "Which specialties does your clinic have?" (specs/012 US4): the
/// body only, for the guide's page frame (which scrolls). It builds its own cubit from the
/// service locator, the same constructors the catalog screens use, and writes offline.
class SpecialtiesPage extends StatelessWidget {
  const SpecialtiesPage({super.key, this.reviewMode = false});

  /// The guide was finished: the page shows what is saved, still editable.
  final bool reviewMode;

  static CurrentMember? _member(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked ? s.member : null;
  }

  /// "+ Add" on the Services tab: the catalog's service form, on that department.
  static Future<void> _addService(
    BuildContext context,
    String departmentId,
    CurrentMember? member,
  ) async {
    final Either<Failure, List<DepartmentEntity>> depts = await getIt<WatchDepartmentsUsecase>()(
      params: const NoParams(),
    ).first;
    final Either<Failure, CurrencyCode> currency = await getIt<WatchClinicCurrencyUsecase>()(
      params: const NoParams(),
    ).first;
    if (!context.mounted) {
      return;
    }
    await showServiceSheet(
      context,
      departments: depts
          .getOrElse(() => const <DepartmentEntity>[])
          .where((DepartmentEntity d) => d.isActive)
          .toList(),
      departmentsLive: getIt<WatchDepartmentsUsecase>()(params: const NoParams()).map(
        (Either<Failure, List<DepartmentEntity>> r) => r
            .getOrElse(() => const <DepartmentEntity>[])
            .where((DepartmentEntity d) => d.isActive)
            .toList(),
      ),
      languageCode: context.locale.languageCode,
      member: member,
      departmentId: departmentId,
      currency: currency.fold((_) => null, (CurrencyCode c) => c),
      createCubit: () => ManageCatalogCubit(
        saveServiceUsecase: getIt(),
        saveDepartmentUsecase: getIt(),
        setServiceActiveUsecase: getIt(),
        setDepartmentActiveUsecase: getIt(),
        setDepartmentFollowUpUsecase: getIt(),
        setConsultPriceUsecase: getIt(),
      ),
      savePrice: (String itemId, Money price) async {
        await getIt<SetClinicPriceUsecase>()(
          params: SetClinicPriceParams(itemId: itemId, price: price, member: member),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final CurrentMember? member = _member(context);
    return BlocProvider<SpecialtySetupCubit>(
      create: (_) => SpecialtySetupCubit(
        loadPresetUsecase: getIt(),
        watchSetupUsecase: getIt(),
        tickUsecase: getIt(),
        untickUsecase: getIt(),
        turnOnUsecase: getIt(),
        renameUsecase: getIt(),
        setActiveUsecase: getIt(),
        addDiagnosisUsecase: getIt(),
        saveDepartmentUsecase: getIt(),
        member: member,
      )..load(),
      child: SpecialtiesSetupView(
        reviewMode: reviewMode,
        onAddService: (BuildContext c, String departmentId) => _addService(c, departmentId, member),
      ),
    );
  }
}
