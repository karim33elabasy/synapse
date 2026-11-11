import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The local database schema. Tables are added here only when a slice needs them.
const Schema appSchema = Schema(<Table>[
  Table.localOnly(Tables.deviceSettings, <Column>[
    Column.text(DeviceSettingsCols.value),
  ]),
]);
