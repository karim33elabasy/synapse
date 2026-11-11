import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/cols/local_counters_cols.dart';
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
/// `contacts` and `events` will sync from slice 002; the last two never leave the device.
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
      ..._stamps,
    ],
    indexes: <Index>[
      Index('contacts_code', <IndexedColumn>[IndexedColumn(ContactsCols.code)]),
      Index('contacts_phone', <IndexedColumn>[
        IndexedColumn(ContactsCols.phoneE164),
      ]),
      Index('contacts_family', <IndexedColumn>[
        IndexedColumn(ContactsCols.familyId),
      ]),
      Index('contacts_updated', <IndexedColumn>[
        IndexedColumn(CommonCols.updatedAt),
      ]),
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
      ..._stamps,
    ],
    indexes: <Index>[
      Index('events_contact', <IndexedColumn>[
        IndexedColumn(EventsCols.contactId),
        IndexedColumn(EventsCols.occurredAt),
      ]),
    ],
  ),
  Table.localOnly(Tables.localCounters, <Column>[
    Column.integer(LocalCountersCols.value),
  ]),
  Table.localOnly(Tables.deviceSettings, <Column>[
    Column.text(DeviceSettingsCols.value),
  ]),
]);
