import 'package:synapse/core/strings/automation_help_strings.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';

/// The variables a message may use (FR-017), written `{{key}}` in a template; each has a fallback text.
abstract final class MessageVariables {
  static const List<CatalogueEntry> all = <CatalogueEntry>[
    CatalogueEntry(
      key: 'patient_name',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variablePatientNameName,
      description: AutomationHelpStrings.variablePatientNameDescription,
      example: AutomationHelpStrings.variablePatientNameExample,
    ),
    CatalogueEntry(
      key: 'first_name',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableFirstNameName,
      description: AutomationHelpStrings.variableFirstNameDescription,
      example: AutomationHelpStrings.variableFirstNameExample,
    ),
    CatalogueEntry(
      key: 'clinic_name',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableClinicNameName,
      description: AutomationHelpStrings.variableClinicNameDescription,
      example: AutomationHelpStrings.variableClinicNameExample,
    ),
    CatalogueEntry(
      key: 'clinic_phone',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableClinicPhoneName,
      description: AutomationHelpStrings.variableClinicPhoneDescription,
      example: AutomationHelpStrings.variableClinicPhoneExample,
    ),
    CatalogueEntry(
      key: 'branch_name',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableBranchNameName,
      description: AutomationHelpStrings.variableBranchNameDescription,
      example: AutomationHelpStrings.variableBranchNameExample,
    ),
    CatalogueEntry(
      key: 'branch_map_link',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableBranchMapLinkName,
      description: AutomationHelpStrings.variableBranchMapLinkDescription,
      example: AutomationHelpStrings.variableBranchMapLinkExample,
    ),
    CatalogueEntry(
      key: 'doctor_name',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableDoctorNameName,
      description: AutomationHelpStrings.variableDoctorNameDescription,
      example: AutomationHelpStrings.variableDoctorNameExample,
    ),
    CatalogueEntry(
      key: 'appointment_date',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableAppointmentDateName,
      description: AutomationHelpStrings.variableAppointmentDateDescription,
      example: AutomationHelpStrings.variableAppointmentDateExample,
    ),
    CatalogueEntry(
      key: 'appointment_time',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableAppointmentTimeName,
      description: AutomationHelpStrings.variableAppointmentTimeDescription,
      example: AutomationHelpStrings.variableAppointmentTimeExample,
    ),
    CatalogueEntry(
      key: 'service_name',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableServiceNameName,
      description: AutomationHelpStrings.variableServiceNameDescription,
      example: AutomationHelpStrings.variableServiceNameExample,
    ),
    CatalogueEntry(
      key: 'booking_code',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableBookingCodeName,
      description: AutomationHelpStrings.variableBookingCodeDescription,
      example: AutomationHelpStrings.variableBookingCodeExample,
    ),
    // Review A item 12: wording that follows the person's gender; unknown keeps «حضرتك».
    CatalogueEntry(
      key: 'salutation',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variableSalutationName,
      description: AutomationHelpStrings.variableSalutationDescription,
      example: AutomationHelpStrings.variableSalutationExample,
    ),
    CatalogueEntry(
      key: 'please',
      group: CatalogueGroup.messages,
      name: AutomationHelpStrings.variablePleaseName,
      description: AutomationHelpStrings.variablePleaseDescription,
      example: AutomationHelpStrings.variablePleaseExample,
    ),
  ];

  /// The variables named in a template's text (`{{patient_name}}`), in order, without repeats.
  static List<String> usedIn(String text) {
    final List<String> found = <String>[];
    for (final RegExpMatch m in RegExp(r'\{\{([a-z_]+)\}\}').allMatches(text)) {
      final String k = m.group(1)!;
      if (!found.contains(k)) {
        found.add(k);
      }
    }
    return found;
  }

  static CatalogueEntry? byKey(String? key) => entryByKey(all, key);
}
