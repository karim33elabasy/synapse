import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/presentation/expense_form_sheet.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_photo_view.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';
import 'package:synapse/features/vendors/data/local_vendors_datasource.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';
import 'package:synapse/features/vendors/presentation/manager/vendor_cubit.dart';
import 'package:synapse/features/vendors/presentation/manager/vendors_cubit.dart';
import 'package:synapse/features/vendors/presentation/vendor_bill_sheet.dart';
import 'package:synapse/features/vendors/presentation/vendor_screen.dart';
import 'package:synapse/features/vendors/presentation/vendor_statement_pdf.dart';
import 'package:synapse/features/vendors/presentation/vendors_screen.dart';
import 'package:uuid/uuid.dart';

/// Vendors and labs (accounts round): the list with what the clinic owes, and one vendor's statement.
/// Open to whoever records expenses or oversees money.
List<RouteBase> vendorsRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required CurrentMember? Function(BuildContext context) member,
  required DateTime Function() today,
}) {
  bool canSee(CurrentMember? m) =>
      m != null && (ExpenseRules.canRecord(m) || m.can(Permission.cashOversee));
  String currency() => getIt<ClinicRulesWatcher>().current.currency;

  return <RouteBase>[
    GoRoute(
      path: AppRoutes.vendors,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            final CurrentMember? m = lock ? member(c) : null;
            if (lock && !canSee(m)) {
              return page(s, denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]));
            }
            return page(
              s,
              BlocProvider<VendorsCubit>(
                create: (_) => VendorsCubit(
                  watchVendors: getIt(),
                  watchTotals: getIt(),
                  watchCategories: getIt(),
                  saveVendor: getIt(),
                )..start(),
                child: VendorsScreen(
                  currency: currency(),
                  canEdit: !lock || ExpenseRules.canRecord(m),
                  onBack: () => c.go(AppRoutes.expenses),
                  onOpen: (BuildContext ctx, Vendor v) => ctx.push(AppRoutes.vendorOf(v.id)),
                ),
              ),
            );
          }),
    ),
    GoRoute(
      path: AppRoutes.vendor,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            final CurrentMember? m = lock ? member(c) : null;
            if (lock && !canSee(m)) {
              return page(s, denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.accountant]));
            }
            final String id = s.pathParameters['id'] ?? '';
            final bool record = !lock || ExpenseRules.canRecord(m);
            return page(
              s,
              BlocProvider<VendorCubit>(
                create: (_) => VendorCubit(
                  vendorId: id,
                  watchVendors: getIt(),
                  watchBills: getIt(),
                  watchPayments: getIt(),
                  watchCategories: getIt(),
                  saveVendor: getIt(),
                  recordBill: getIt(),
                  reverseBill: getIt(),
                )..start(),
                child: VendorScreen(
                  currency: currency(),
                  canEdit: record,
                  onBack: () => c.canPop() ? c.pop() : c.go(AppRoutes.vendors),
                  onAddBill: record ? _addBill(today) : null,
                  onPay: record
                      ? (BuildContext ctx, Vendor v, int owedMinor) => openExpenseForm(
                          ctx,
                          payVendor: (
                            id: v.id,
                            name: v.name,
                            amountMinor: owedMinor,
                            categoryId: v.defaultCategoryId,
                          ),
                        )
                      : null,
                  onPrint: _print,
                  photoBuilder: getIt.isRegistered<UploadQueue>()
                      ? (VendorBill b) => b.photoPath == null
                            ? null
                            : ExpensePhotoView(
                                expenseId: b.id,
                                photoPath: b.photoPath!,
                                uploads: getIt<UploadQueue>(),
                              )
                      : null,
                  canReverse: (VendorBill b) => _canReverse(lock ? m : null, b, today()),
                ),
              ),
            );
          }),
    ),
  ];
}

/// The owner and `expenses.manage` any time; the author the same day or the day after.
bool _canReverse(CurrentMember? m, VendorBill b, DateTime today) {
  if (m == null) {
    return true;
  }
  if (ExpenseRules.canManage(m)) {
    return true;
  }
  final DateTime made = b.createdAt.toLocal();
  return ExpenseRules.canRecord(m) &&
      b.createdBy == m.memberId &&
      !DateTime(made.year, made.month, made.day).isBefore(today.subtract(const Duration(days: 1)));
}

void Function(BuildContext context, Vendor vendor) _addBill(DateTime Function() today) =>
    (BuildContext context, Vendor vendor) async {
      final VendorCubit cubit = context.read<VendorCubit>();
      final CurrentIdentity who = getIt<CurrentIdentity>();
      final List<DoctorEntity> doctors = (await getIt<WatchDoctorsUsecase>()(
        params: const WatchDoctorsParams(),
      ).first).getOrElse(() => const <DoctorEntity>[]);
      final UploadQueue? uploads = getIt.isRegistered<UploadQueue>() ? getIt<UploadQueue>() : null;
      if (!context.mounted) {
        return;
      }
      await openVendorBillSheet(
        context,
        vendor: vendor,
        deps: VendorBillDeps(
          currency: CurrencyCode.of(getIt<ClinicRulesWatcher>().current.currency),
          today: today(),
          categories: cubit.state.categories,
          doctors: <String, String>{for (final DoctorEntity d in doctors) d.id: d.displayName},
          keepFile: uploads?.keep,
          discardFile: uploads?.discard,
          linkableLines: getIt.isRegistered<WatchLinkableLinesUsecase>()
              ? getIt<WatchLinkableLinesUsecase>()
              : null,
          save: (VendorBillDraft d) {
            final String id = const Uuid().v4();
            final String? local = uploads == null ? null : d.photoLocalPath;
            return cubit.record(
              RecordVendorBillParams(
                id: id,
                draft: d,
                branchId: who.branchId,
                photoLocalPath: local,
                photoPath: local == null
                    ? null
                    : LocalVendorsDatasource.billFilePath(
                        who.orgId,
                        id,
                        extension: UploadQueue.extensionOf(local),
                      ),
              ),
            );
          },
        ),
      );
      uploads?.kick();
    };

Future<bool> _print(
  BuildContext context,
  Vendor vendor,
  VendorStatement statement, {
  required bool save,
}) async {
  final String lang = context.locale.languageCode;
  final ({String clinic, String branch}) h = await getIt<LocalVendorsDatasource>().header();
  // The clinic's logo on the header, like the invoices and the reports (null: the name only).
  List<int>? logo;
  try {
    logo = getIt.isRegistered<LogoCache>() ? await getIt<LogoCache>().bytes() : null;
  } on Object {
    logo = null;
  }
  final Uint8List bytes;
  try {
    bytes = await VendorStatementPdf.build(
      statement,
      vendor: vendor,
      clinicName: h.clinic,
      branchName: h.branch,
      currency: getIt<ClinicRulesWatcher>().current.currency,
      language: lang,
      printedAt: getIt<ClockService>().now().toLocal(),
      logo: logo,
    );
  } on Object {
    return false;
  }
  final DocumentPrinter printer = getIt<DocumentPrinter>();
  final String name = '${VendorStrings.pdfFile.tr()}-${vendor.name}';
  return save ? printer.save(bytes, fileName: '$name.pdf') : printer.print(bytes, name: name);
}
