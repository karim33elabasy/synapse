import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/cols/audit_log_cols.dart';
import 'package:synapse/core/db/cols/branches_cols.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/device_registration_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/cols/devices_cols.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/cols/local_counters_cols.dart';
import 'package:synapse/core/db/cols/member_sessions_cols.dart';
import 'package:synapse/core/db/cols/members_cols.dart';
import 'package:synapse/core/db/cols/organizations_cols.dart';
import 'package:synapse/core/db/cols/roles_cols.dart';
import 'package:synapse/core/db/cols/sync_issues_cols.dart';
import 'package:synapse/core/db/tables.dart';

const List<Column> _stamps = <Column>[
  Column.text(CommonCols.orgId),
  Column.text(CommonCols.createdAt),
  Column.text(CommonCols.updatedAt),
  Column.text(CommonCols.createdBy),
  Column.text(CommonCols.updatedBy),
  Column.text(CommonCols.deviceId),
];

/// The local database schema. Tables are added here only when a slice needs them.
///
/// - `contacts`, `events`: synced both ways; every write carries `_metadata`
///   (`{"m": member id, "t": device time}`, research R4) so each change is uploaded under
///   the session of the member who made it.
/// - `audit_log`: insert-only, uploaded, never downloaded.
/// - `organizations`, `branches`, `roles`, `members`, `devices`: downloaded, never written here.
/// - the rest never leave the PC.
const Schema appSchema = Schema(<Table>[
  Table(
    Tables.contacts,
    <Column>[
      Column.text(ContactsCols.code),
      Column.text(ContactsCols.fullName),
      Column.text(ContactsCols.phoneE164),
      Column.text(ContactsCols.phone2),
      Column.text(ContactsCols.gender),
      Column.text(ContactsCols.birthDate),
      Column.integer(ContactsCols.birthDateIsEstimate),
      Column.text(ContactsCols.area),
      Column.text(ContactsCols.notes),
      Column.text(ContactsCols.familyId),
      Column.text(ContactsCols.source),
      Column.text(ContactsCols.lifecycle),
      Column.text(ContactsCols.firstBranchId),
      Column.text(ContactsCols.searchText),
      Column.text(CommonCols.deletedAt),
      Column.text(CommonCols.serverReceivedAt),
      ..._stamps,
    ],
    trackMetadata: true,
    indexes: <Index>[
      Index('contacts_code', <IndexedColumn>[IndexedColumn(ContactsCols.code)]),
      Index('contacts_phone', <IndexedColumn>[IndexedColumn(ContactsCols.phoneE164)]),
      Index('contacts_family', <IndexedColumn>[IndexedColumn(ContactsCols.familyId)]),
      Index('contacts_updated', <IndexedColumn>[IndexedColumn(CommonCols.updatedAt)]),
    ],
  ),
  Table(
    Tables.events,
    <Column>[
      Column.text(EventsCols.contactId),
      Column.text(EventsCols.eventTypeKey),
      Column.text(EventsCols.occurredAt),
      Column.text(EventsCols.branchId),
      Column.text(EventsCols.actorMemberId),
      Column.text(EventsCols.data),
      Column.text(EventsCols.source),
      Column.text(CommonCols.serverReceivedAt),
      ..._stamps,
    ],
    trackMetadata: true,
    indexes: <Index>[
      Index('events_contact', <IndexedColumn>[
        IndexedColumn(EventsCols.contactId),
        IndexedColumn(EventsCols.occurredAt),
      ]),
    ],
  ),
  Table.insertOnly(Tables.auditLog, <Column>[
    Column.text(AuditLogCols.actorMemberId),
    Column.text(AuditLogCols.entity),
    Column.text(AuditLogCols.entityId),
    Column.text(AuditLogCols.action),
    Column.text(AuditLogCols.reason),
    Column.text(AuditLogCols.diff),
    Column.text(AuditLogCols.at),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.organizations, <Column>[
    Column.text(OrganizationsCols.name),
    Column.text(OrganizationsCols.settings),
    Column.text(OrganizationsCols.currency),
    Column.text(OrganizationsCols.timezone),
  ]),
  Table(Tables.branches, <Column>[
    Column.text(CommonCols.orgId),
    Column.text(BranchesCols.name),
    Column.text(BranchesCols.code),
    Column.integer(BranchesCols.isActive),
  ]),
  Table(Tables.roles, <Column>[
    Column.text(CommonCols.orgId),
    Column.text(RolesCols.key),
    Column.text(RolesCols.name),
    Column.integer(RolesCols.isSystem),
    Column.text(RolesCols.permissions),
  ]),
  Table(Tables.members, <Column>[
    Column.text(CommonCols.orgId),
    Column.text(MembersCols.roleId),
    Column.text(MembersCols.displayName),
    Column.text(MembersCols.signInName),
    Column.text(MembersCols.pinHash),
    Column.integer(MembersCols.mustChangePassword),
    Column.integer(MembersCols.isActive),
  ]),
  Table(Tables.devices, <Column>[
    Column.text(CommonCols.orgId),
    Column.text(DevicesCols.branchId),
    Column.text(DevicesCols.name),
    Column.text(DevicesCols.code),
  ]),
  Table.localOnly(Tables.localCounters, <Column>[Column.integer(LocalCountersCols.value)]),
  Table.localOnly(Tables.deviceSettings, <Column>[Column.text(DeviceSettingsCols.value)]),
  Table.localOnly(Tables.memberSessions, <Column>[
    Column.text(MemberSessionsCols.memberId),
    Column.text(MemberSessionsCols.displayName),
    Column.text(MemberSessionsCols.signedInAt),
    Column.text(MemberSessionsCols.lastUnlockAt),
    Column.integer(MemberSessionsCols.failedPinAttempts),
    Column.integer(MemberSessionsCols.pinBlocked),
    Column.integer(MemberSessionsCols.needsPasswordChange),
    Column.text(MemberSessionsCols.signInName),
    Column.text(MemberSessionsCols.roleKey),
    Column.text(MemberSessionsCols.permissions),
    Column.text(MemberSessionsCols.pinHash),
  ]),
  Table.localOnly(Tables.deviceRegistration, <Column>[
    Column.text(DeviceRegistrationCols.orgId),
    Column.text(DeviceRegistrationCols.branchId),
    Column.text(DeviceRegistrationCols.branchCode),
    Column.text(DeviceRegistrationCols.deviceId),
    Column.text(DeviceRegistrationCols.deviceCode),
    Column.text(DeviceRegistrationCols.deviceName),
    Column.text(DeviceRegistrationCols.registeredAt),
    Column.text(DeviceRegistrationCols.orgName),
    Column.text(DeviceRegistrationCols.branchName),
  ]),
  Table.localOnly(Tables.syncIssues, <Column>[
    Column.text(SyncIssuesCols.kind),
    Column.text(SyncIssuesCols.reasonCode),
    Column.text(SyncIssuesCols.serverCode),
    Column.text(SyncIssuesCols.entries),
    Column.text(SyncIssuesCols.memberId),
    Column.text(SyncIssuesCols.madeAt),
    Column.text(SyncIssuesCols.summary),
    Column.text(SyncIssuesCols.status),
    Column.text(SyncIssuesCols.resolution),
    Column.text(SyncIssuesCols.resolvedBy),
    Column.text(SyncIssuesCols.resolvedAt),
    Column.text(SyncIssuesCols.reason),
    Column.integer(SyncIssuesCols.attempts),
  ]),

  Table(Tables.departments, <Column>[
    Column.text(DepartmentsCols.name),
    Column.text(DepartmentsCols.nameI18n),
    Column.integer(DepartmentsCols.colorIndex),
    Column.text(DepartmentsCols.presetKey),
    Column.integer(DepartmentsCols.isActive),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.catalogItems, <Column>[
    Column.text(CatalogItemsCols.departmentId),
    Column.text(CatalogItemsCols.kind),
    Column.text(CatalogItemsCols.serviceType),
    Column.text(CatalogItemsCols.name),
    Column.text(CatalogItemsCols.nameI18n),
    Column.text(CatalogItemsCols.code),
    Column.integer(CatalogItemsCols.durationMin),
    Column.integer(CatalogItemsCols.defaultPriceMinor),
    Column.text(CatalogItemsCols.presetKey),
    Column.text(CatalogItemsCols.searchText),
    Column.integer(CatalogItemsCols.isActive),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.itemPrices, <Column>[
    Column.text(ItemPricesCols.itemId),
    Column.text(ItemPricesCols.branchId),
    Column.text(ItemPricesCols.doctorId),
    Column.text(ItemPricesCols.payerId),
    Column.integer(ItemPricesCols.priceMinor),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.priceChanges, <Column>[
    Column.text(PriceChangesCols.itemId),
    Column.text(PriceChangesCols.scope),
    Column.text(PriceChangesCols.branchId),
    Column.text(PriceChangesCols.doctorId),
    Column.integer(PriceChangesCols.oldMinor),
    Column.integer(PriceChangesCols.newMinor),
    Column.text(PriceChangesCols.currency),
    Column.text(PriceChangesCols.bulkId),
    Column.text(PriceChangesCols.note),
    Column.text(PriceChangesCols.changedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.doctors, <Column>[
    Column.text(DoctorsCols.name),
    Column.text(DoctorsCols.title),
    Column.text(DoctorsCols.departmentId),
    Column.text(DoctorsCols.phoneE164),
    Column.text(DoctorsCols.notes),
    Column.text(DoctorsCols.branchIds),
    Column.integer(DoctorsCols.offersAllOfSpecialty),
    Column.integer(DoctorsCols.isActive),
    Column.text(DoctorsCols.searchText),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.doctorServices, <Column>[
    Column.text(DoctorServicesCols.doctorId),
    Column.text(DoctorServicesCols.itemId),
    Column.text(DoctorServicesCols.rule),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.doctorSchedules, <Column>[
    Column.text(DoctorSchedulesCols.doctorId),
    Column.text(DoctorSchedulesCols.kind),
    Column.text(DoctorSchedulesCols.validFrom),
    Column.text(DoctorSchedulesCols.validTo),
    Column.text(DoctorSchedulesCols.label),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
  Table(Tables.doctorPeriods, <Column>[
    Column.text(DoctorPeriodsCols.scheduleId),
    Column.text(DoctorPeriodsCols.doctorId),
    Column.text(DoctorPeriodsCols.branchId),
    Column.integer(DoctorPeriodsCols.weekday),
    Column.text(DoctorPeriodsCols.starts),
    Column.text(DoctorPeriodsCols.ends),
    Column.text(DoctorPeriodsCols.room),
    Column.text(DoctorPeriodsCols.label),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
    ..._stamps,
  ], trackMetadata: true),
]);
