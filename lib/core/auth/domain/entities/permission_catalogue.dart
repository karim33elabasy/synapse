/// The groups of the permission catalogue (specs/007 data-model §2; reports since specs/015).
enum PermissionGroup {
  patients,
  appointmentsQueue,
  visits,
  billing,
  cash,
  clinicSetup,
  staffDevices,
  approvalsAudit,
  reports,
  messages,
  automation,
  sites,
}

/// One permission key with its group, the keys it needs and whether it is sensitive.
class PermissionDef {
  const PermissionDef(
    this.key,
    this.group, {
    this.requires = const <String>[],
    this.isSensitive = false,
    this.isOwnerOnly = false,
  });

  final String key;
  final PermissionGroup group;
  final List<String> requires;
  final bool isSensitive;

  /// Held only by the owner and the Synapse team: shown locked in the role editor and never sent in a role
  /// (the server refuses it with `owner_only_permission`, specs/018 R25).
  final bool isOwnerOnly;
}

/// Why a set of keys cannot be saved.
sealed class PermissionProblem {
  const PermissionProblem();
}

class UnknownKey extends PermissionProblem {
  const UnknownKey(this.key);
  final String key;
}

class MissingDependency extends PermissionProblem {
  const MissingDependency(this.key, this.needs);
  final String key;
  final String needs;
}

/// Mirrors `public.permission_catalogue()`; `supabase/tests/fixtures/permissions.json` is the single matrix
/// (every key × every preset role) and tests on both sides compare against it.
abstract final class PermissionCatalogue {
  static const List<PermissionDef> all = <PermissionDef>[
    PermissionDef('patients.view', PermissionGroup.patients),
    PermissionDef('patients.create', PermissionGroup.patients, requires: <String>['patients.view']),
    PermissionDef('patients.edit', PermissionGroup.patients, requires: <String>['patients.view']),
    PermissionDef(
      'patients.alerts.view',
      PermissionGroup.patients,
      requires: <String>['patients.view'],
    ),
    PermissionDef(
      'patients.files',
      PermissionGroup.patients,
      requires: <String>['patients.view'],
      isSensitive: true,
    ),
    PermissionDef(
      'patients.merge',
      PermissionGroup.patients,
      requires: <String>['patients.edit'],
      isSensitive: true,
    ),
    PermissionDef(
      'appointments.manage',
      PermissionGroup.appointmentsQueue,
      requires: <String>['patients.view'],
    ),
    PermissionDef(
      'doctors.absence',
      PermissionGroup.appointmentsQueue,
      requires: <String>['appointments.manage'],
    ),
    PermissionDef(
      'queue.manage',
      PermissionGroup.appointmentsQueue,
      requires: <String>['patients.view'],
    ),
    // Phase 3: the clinic's pronunciation dictionary for the caller voice.
    PermissionDef('tts.words', PermissionGroup.appointmentsQueue),
    PermissionDef('visits.record', PermissionGroup.visits, requires: <String>['patients.view']),
    // Phase 2: record a visit of a past day (needs a reason; the owner gets a task; the server notes it).
    PermissionDef(
      'visits.record_past',
      PermissionGroup.visits,
      requires: <String>['visits.record', 'appointments.manage'],
      isSensitive: true,
    ),
    PermissionDef(
      'appointments.overbook',
      PermissionGroup.appointmentsQueue,
      requires: <String>['appointments.manage'],
      isSensitive: true,
    ),
    PermissionDef(
      'booking.settings',
      PermissionGroup.appointmentsQueue,
      requires: <String>['appointments.manage'],
    ),
    // Specs/024 US8: the online booking presets and settings.
    PermissionDef(
      'booking.online_settings',
      PermissionGroup.appointmentsQueue,
      requires: <String>['booking.settings'],
      isSensitive: true,
    ),
    PermissionDef('room.use', PermissionGroup.visits, requires: <String>['visits.record']),
    PermissionDef('billing.collect', PermissionGroup.billing),
    // Readiness D3: issue invoices without visits.record (no notes, diagnoses or follow-up).
    PermissionDef('billing.issue', PermissionGroup.billing, requires: <String>['patients.view']),
    PermissionDef(
      'billing.void',
      PermissionGroup.billing,
      requires: <String>['billing.collect'],
      isSensitive: true,
    ),
    PermissionDef(
      'billing.refund',
      PermissionGroup.billing,
      requires: <String>['billing.collect'],
      isSensitive: true,
    ),
    PermissionDef('billing.review', PermissionGroup.billing, isSensitive: true),
    // Review D item 21: a price other than the list price at checkout (a typed price for a service with
    // no list price stays with billing.collect). Without it the price field is read-only and the server
    // flags an edited line `no_permission`.
    PermissionDef(
      'billing.price_edit',
      PermissionGroup.billing,
      requires: <String>['billing.collect'],
      isSensitive: true,
    ),
    PermissionDef('cash.manage', PermissionGroup.cash),
    PermissionDef(
      'cash.oversee',
      PermissionGroup.cash,
      requires: <String>['cash.manage'],
      isSensitive: true,
    ),
    PermissionDef('expenses.record', PermissionGroup.cash),
    PermissionDef(
      'expenses.manage',
      PermissionGroup.cash,
      requires: <String>['expenses.record'],
      isSensitive: true,
    ),
    // Review D item 21: the expense categories (split from expenses.manage).
    PermissionDef(
      'expenses.categories',
      PermissionGroup.cash,
      requires: <String>['expenses.record'],
      isSensitive: true,
    ),
    PermissionDef('doctors.pay', PermissionGroup.cash, requires: <String>['cash.manage']),
    // Review C item 20: month-end pay orders, and money put into the drawer.
    PermissionDef(
      'doctors.pay_orders',
      PermissionGroup.cash,
      requires: <String>['doctors.pay'],
      isSensitive: true,
    ),
    PermissionDef('doctors.earnings', PermissionGroup.cash, isSensitive: true),
    PermissionDef(
      'cash.cash_in',
      PermissionGroup.cash,
      requires: <String>['cash.manage'],
      isSensitive: true,
    ),
    PermissionDef('settings.clinic', PermissionGroup.clinicSetup, isSensitive: true),
    PermissionDef('catalog.manage', PermissionGroup.clinicSetup),
    PermissionDef('doctors.manage', PermissionGroup.clinicSetup, isSensitive: true),
    PermissionDef('staff.manage', PermissionGroup.staffDevices, isSensitive: true),
    // Review D item 21: changing what each role may do, apart from adding people (staff.manage).
    PermissionDef('roles.edit', PermissionGroup.staffDevices, isSensitive: true),
    PermissionDef('tasks.manage', PermissionGroup.staffDevices),
    PermissionDef('devices.register', PermissionGroup.staffDevices, isSensitive: true),
    // Review D item 19: Settings › Devices — see the clinic's PCs, rename one, remove one.
    PermissionDef('devices.manage', PermissionGroup.staffDevices, isSensitive: true),
    PermissionDef('sync.discard', PermissionGroup.staffDevices, isSensitive: true),
    PermissionDef(
      'admin.approve_requests',
      PermissionGroup.approvalsAudit,
      requires: <String>['billing.collect'],
      isSensitive: true,
    ),
    PermissionDef('admin.view_audit_log', PermissionGroup.approvalsAudit, isSensitive: true),
    PermissionDef('reports.view', PermissionGroup.reports, isSensitive: true),
    // Review D item 21: Excel files leave the app, so exporting is its own permission.
    PermissionDef(
      'reports.export',
      PermissionGroup.reports,
      requires: <String>['reports.view'],
      isSensitive: true,
    ),
    PermissionDef(
      'reports.money_ads',
      PermissionGroup.reports,
      isSensitive: true,
      isOwnerOnly: true,
    ),
    // Specs/019: needs the Inbox and Automation permissions (decision 17); the role editor turns them on with it.
    PermissionDef(
      'reports.growth',
      PermissionGroup.reports,
      requires: <String>['inbox.view', 'automation.view'],
      isSensitive: true,
    ),
    PermissionDef('inbox.view', PermissionGroup.messages),
    PermissionDef('inbox.reply', PermissionGroup.messages, requires: <String>['inbox.view']),
    PermissionDef(
      'tags.manage',
      PermissionGroup.messages,
      requires: <String>['patients.view'],
      isSensitive: true,
    ),
    PermissionDef('automation.view', PermissionGroup.automation),
    PermissionDef(
      'automation.manage',
      PermissionGroup.automation,
      requires: <String>['automation.view'],
      isSensitive: true,
    ),
    // Specs/024: the clinic's website; each step needs the one before it.
    PermissionDef('sites.view', PermissionGroup.sites, isSensitive: true),
    PermissionDef(
      'sites.edit',
      PermissionGroup.sites,
      requires: <String>['sites.view'],
      isSensitive: true,
    ),
    PermissionDef(
      'sites.publish',
      PermissionGroup.sites,
      requires: <String>['sites.edit'],
      isSensitive: true,
    ),
    PermissionDef(
      'sites.custom_code',
      PermissionGroup.sites,
      requires: <String>['sites.edit'],
      isSensitive: true,
    ),
  ];

  /// Keys no custom role may hold.
  static final Set<String> ownerOnly = <String>{
    for (final PermissionDef d in all)
      if (d.isOwnerOnly) d.key,
  };

  static final Map<String, PermissionDef> byKey = <String, PermissionDef>{
    for (final PermissionDef d in all) d.key: d,
  };

  /// The first problem in [keys], or null when the set can be saved.
  static PermissionProblem? validate(Set<String> keys) {
    for (final String k in keys) {
      if (!byKey.containsKey(k)) {
        return UnknownKey(k);
      }
    }
    for (final String k in keys) {
      for (final String need in byKey[k]!.requires) {
        if (!keys.contains(need)) {
          return MissingDependency(k, need);
        }
      }
    }
    return null;
  }
}
