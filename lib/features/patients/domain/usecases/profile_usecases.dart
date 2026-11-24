import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';

bool _badText(String text) {
  final int n = text.trim().length;
  return n == 0 || n > AlertRule.maxText;
}

const ValidationFailure _textRequired = ValidationFailure(
  field: 'text',
  messageKey: PatientsStrings.alertText,
);

class WatchPatientAlertsUsecase extends StreamUsecase<List<PatientAlert>, String> {
  const WatchPatientAlertsUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Stream<Either<Failure, List<PatientAlert>>> call({required String params}) =>
      repo.watchAlerts(contactId: params);
}

class WatchPayerUsecase extends StreamUsecase<Payer?, String> {
  const WatchPayerUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Stream<Either<Failure, Payer?>> call({required String params}) =>
      repo.watchPayer(contactId: params);
}

class WatchPayersUsecase extends StreamUsecase<List<Payer>, NoParams> {
  const WatchPayersUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Stream<Either<Failure, List<Payer>>> call({required NoParams params}) => repo.watchPayers();
}

class WatchConsentsUsecase extends StreamUsecase<List<ChannelConsent>, String> {
  const WatchConsentsUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Stream<Either<Failure, List<ChannelConsent>>> call({required String params}) =>
      repo.watchConsents(contactId: params);
}

class AddAlertParams {
  const AddAlertParams({
    required this.contactId,
    required this.kind,
    required this.text,
    this.recheckOn,
    this.isFemale = true,
  });
  final String contactId;
  final AlertKind kind;
  final String text;
  final DateTime? recheckOn;

  /// The server refuses a pregnancy alert on a non-female patient (P0011); this lets the
  /// cubit stop it first.
  final bool isFemale;
}

class AddAlertUsecase extends MainUsecase<PatientAlert, AddAlertParams> {
  const AddAlertUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, PatientAlert>> call({required AddAlertParams params}) async {
    if (_badText(params.text)) {
      return const Left<Failure, PatientAlert>(_textRequired);
    }
    if (params.kind == AlertKind.pregnancy && !params.isFemale) {
      return const Left<Failure, PatientAlert>(
        ValidationFailure(field: 'kind', messageKey: PatientsStrings.pregnancyNeedsFemale),
      );
    }
    return repo.addAlert(
      contactId: params.contactId,
      kind: params.kind,
      text: params.text.trim(),
      recheckOn: params.recheckOn,
    );
  }
}

class EditAlertParams {
  const EditAlertParams({required this.alertId, required this.text, this.recheckOn});
  final String alertId;
  final String text;
  final DateTime? recheckOn;
}

class EditAlertUsecase extends MainUsecase<PatientAlert, EditAlertParams> {
  const EditAlertUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, PatientAlert>> call({required EditAlertParams params}) async {
    if (_badText(params.text)) {
      return const Left<Failure, PatientAlert>(_textRequired);
    }
    return repo.editAlert(
      alertId: params.alertId,
      text: params.text.trim(),
      recheckOn: params.recheckOn,
    );
  }
}

class KeepPregnancyParams {
  const KeepPregnancyParams({required this.alert, required this.months, this.today});
  final PatientAlert alert;

  /// The clinic date the question was answered; the next check counts from here.
  /// Without it the original record date is used.
  final DateTime? today;

  /// Clinic setting `pregnancy_recheck_months`.
  final int months;
}

/// "Still pregnant?" answered yes: push the re-check date out again.
class KeepPregnancyUsecase extends MainUsecase<PatientAlert, KeepPregnancyParams> {
  const KeepPregnancyUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, PatientAlert>> call({required KeepPregnancyParams params}) {
    return repo.editAlert(
      alertId: params.alert.id,
      text: params.alert.text,
      recheckOn: AlertRule.recheckDate(params.today ?? params.alert.recordedAt, params.months),
    );
  }
}

class RemoveAlertUsecase extends MainUsecase<Unit, String> {
  const RemoveAlertUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, Unit>> call({required String params}) => repo.removeAlert(alertId: params);
}

class SetPayerParams {
  const SetPayerParams({required this.contactId, this.payerId, this.memberNo});
  final String contactId;
  final String? payerId;
  final String? memberNo;
}

class SetPayerUsecase extends MainUsecase<Unit, SetPayerParams> {
  const SetPayerUsecase({required this.repo});
  final ProfileRepo repo;

  /// Longest member / policy number.
  static const int maxMemberNo = 40;

  @override
  Future<Either<Failure, Unit>> call({required SetPayerParams params}) async {
    final String? no = params.memberNo?.trim();
    if (no != null && no.length > maxMemberNo) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'memberNo', messageKey: PatientsStrings.payerMemberBad),
      );
    }
    final bool none = params.payerId == null;
    return repo.setPayer(
      contactId: params.contactId,
      payerId: params.payerId,
      memberNo: none || no == null || no.isEmpty ? null : no,
    );
  }
}

class SavePayerParams {
  const SavePayerParams({
    this.id,
    required this.kind,
    required this.name,
    this.nameI18n = const <String, String>{},
    this.isActive = true,
  });
  final String? id;
  final PayerKind kind;
  final String name;
  final Map<String, String> nameI18n;
  final bool isActive;
}

/// Creates a payer (id null) or edits one; also retires / restores it.
class SavePayerUsecase extends MainUsecase<Payer, SavePayerParams> {
  const SavePayerUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, Payer>> call({required SavePayerParams params}) async {
    final int n = params.name.trim().length;
    if (n == 0 || n > 80) {
      return const Left<Failure, Payer>(
        ValidationFailure(field: 'name', messageKey: PatientsStrings.payerNameBad),
      );
    }
    return repo.savePayer(
      id: params.id,
      kind: params.kind,
      name: params.name.trim(),
      nameI18n: params.nameI18n,
      isActive: params.isActive,
    );
  }
}

class WatchAllPayersUsecase extends StreamUsecase<List<Payer>, NoParams> {
  const WatchAllPayersUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Stream<Either<Failure, List<Payer>>> call({required NoParams params}) => repo.watchAllPayers();
}

class PayerUseUsecase extends MainUsecase<int, String> {
  const PayerUseUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, int>> call({required String params}) => repo.payerUse(params);
}

class SetConsentParams {
  const SetConsentParams({
    required this.contactId,
    required this.channel,
    required this.address,
    required this.status,
    this.source = ConsentSource.desk,
  });
  final String contactId;
  final ConsentChannel channel;
  final String address;
  final ConsentStatus status;
  final ConsentSource source;
}

class SetConsentUsecase extends MainUsecase<ChannelConsent, SetConsentParams> {
  const SetConsentUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, ChannelConsent>> call({required SetConsentParams params}) =>
      repo.setConsent(
        contactId: params.contactId,
        channel: params.channel,
        address: params.address,
        status: params.status,
        source: params.source,
      );
}
