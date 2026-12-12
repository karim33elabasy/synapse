import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/utils/whatsapp_link.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/desk/presentation/desk_money.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalment_agreement_pdf.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';
import 'package:url_launcher/url_launcher.dart';

/// The instalment screens' wiring (specs/032 §D), kept out of app_router.dart.
///
/// Seeing figures needs a role whose PC holds the payments (billing.collect, billing.review, reports.view);
/// making or editing a plan needs billing.collect or billing.issue (the server checks the same).
InstalmentsFactory? buildInstalmentsFactory(
  BuildContext context, {
  required bool lock,
  required CurrentMember? member,
  required bool canWrite,
}) {
  if (!getIt.isRegistered<InstalmentsDatasource>()) {
    return null;
  }
  bool can(Permission p) => !lock || (member?.can(p) ?? false);
  final InstalmentsDatasource data = getIt<InstalmentsDatasource>();
  DateTime today() => ClinicTime.at(getIt<ClockService>().now(), ClinicTime.clinicZone).date;
  Future<String> currency() async =>
      (await getIt<LoadClinicCurrencyUsecase>()(params: const NoParams())).getOrElse(() => 'EGP');
  return InstalmentsFactory(
    data: data,
    currency: currency,
    today: today,
    weekStart: getIt.isRegistered<ClinicRulesWatcher>()
        ? getIt<ClinicRulesWatcher>().current.weekStart
        : DateTime.saturday,
    canSee:
        can(Permission.billingCollect) ||
        can(Permission.billingReview) ||
        can(Permission.reportsView),
    canEdit: canWrite && (can(Permission.billingCollect) || can(Permission.billingIssue)),
    canCollect: can(Permission.billingCollect),
    canSetEarningMode: canWrite && can(Permission.doctorsManage),
    collect:
        (
          BuildContext ctx, {
          required String contactId,
          String? invoiceId,
          int? amountMinor,
          String? scheduleId,
          int? scheduleSeq,
          DateTime? dueOn,
        }) => collectFromPatient(
          ctx,
          contactId: contactId,
          invoiceId: invoiceId,
          amountMinor: amountMinor,
          scheduleId: scheduleId,
          scheduleSeq: scheduleSeq,
          dueOn: dueOn,
        ),
    openInvoices: (String contactId) async => <SplittableInvoice>[
      for (final (String id, String number, int total, int owed) in await data.openInvoices(
        contactId,
      ))
        SplittableInvoice(id: id, number: number, totalMinor: total, owedMinor: owed),
    ],
    printAgreement: (InstalmentPlan plan) async {
      final String lang = context.mounted ? context.locale.languageCode : 'ar';
      final Uint8List bytes = await InstalmentAgreementPdf.build(
        plan,
        clinicName: await data.clinicName(),
        currency: await currency(),
        language: lang,
        today: today(),
      );
      await getIt<DocumentPrinter>().print(bytes, name: 'instalments-${plan.id}');
    },
    call: (String phone) async {
      await launchUrl(Uri(scheme: 'tel', path: phone));
    },
    whatsapp: (String phone, String text) async {
      final Uri? link = WhatsappLink.web(phone, text: text);
      if (link != null) {
        await launchUrl(link, mode: LaunchMode.externalApplication);
      }
    },
    recordReminder: (String contactId, int owedMinor) async {
      await getIt<RecordBalanceReminderUsecase>()(
        params: (contactId: contactId, owedMinor: owedMinor, appointmentId: null),
      );
    },
    openPatient: (BuildContext ctx, String contactId) => ctx.go(AppRoutes.patient(contactId)),
  );
}

/// The receipt's instalment line for [receiptNo] (null: the patient has no live plan, or no plans here).
Future<String?> instalmentNoteForReceipt(String receiptNo, String currency) async {
  if (!getIt.isRegistered<InstalmentsDatasource>()) {
    return null;
  }
  try {
    final List<InstalmentPlan> plans = await getIt<InstalmentsDatasource>().forReceipt(receiptNo);
    return InstalmentAgreementPdf.receiptLine(plans, currency);
  } on Object {
    return null;
  }
}
