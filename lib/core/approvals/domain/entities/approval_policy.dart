enum ExpiryMode { dayChange, afterHours }

enum ApprovalMode { both, pinOnly, remoteOnly }

enum AuditVisibility { byPermission, ownerOnly }

enum DaysBackMode { working, calendar }

enum DiscountLimitMode { percent, amount, both }

/// The clinic's approval rules (`organizations.settings.approval`). Any missing or unknown value
/// falls back to the default, which mirrors `approval_policy()` on the server.
class ApprovalPolicy {
  const ApprovalPolicy({
    this.expiry = ExpiryMode.dayChange,
    this.expiryHours,
    this.mode = ApprovalMode.both,
    this.auditVisibility = AuditVisibility.byPermission,
    this.daysBackMode = DaysBackMode.working,
    this.weeklyOffDays = const <int>[5],
    this.discountLimitMode = DiscountLimitMode.percent,
    this.newRoleDefaults = const <String, dynamic>{
      'max_discount_pct': 0,
      'edit_days_back': 0,
      'branch_ids': 'all',
      'can_approve_up_to_pct': 0,
    },
  });

  final ExpiryMode expiry;
  final int? expiryHours;
  final ApprovalMode mode;
  final AuditVisibility auditVisibility;
  final DaysBackMode daysBackMode;

  /// ISO weekdays (1 = Monday … 7 = Sunday).
  final List<int> weeklyOffDays;
  final DiscountLimitMode discountLimitMode;
  final Map<String, dynamic> newRoleDefaults;

  factory ApprovalPolicy.fromJson(Map<String, dynamic>? j) {
    if (j == null) {
      return const ApprovalPolicy();
    }
    const ApprovalPolicy d = ApprovalPolicy();
    final Object? hours = j['expiry_hours'];
    final Object? off = j['weekly_off_days'];
    final Object? defaults = j['new_role_defaults'];
    final ExpiryMode expiry = j['expiry'] == 'after_hours' ? ExpiryMode.afterHours : d.expiry;
    return ApprovalPolicy(
      expiry: expiry,
      expiryHours: hours is num && hours > 0 ? hours.toInt() : null,
      mode: switch (j['mode']) {
        'pin_only' => ApprovalMode.pinOnly,
        'remote_only' => ApprovalMode.remoteOnly,
        _ => d.mode,
      },
      auditVisibility: j['audit_visibility'] == 'owner_only'
          ? AuditVisibility.ownerOnly
          : d.auditVisibility,
      daysBackMode: j['days_back_mode'] == 'calendar' ? DaysBackMode.calendar : d.daysBackMode,
      weeklyOffDays: off is List
          ? <int>[
              for (final Object? v in off)
                if (v is num && v >= 1 && v <= 7) v.toInt(),
            ]
          : d.weeklyOffDays,
      discountLimitMode: switch (j['discount_limit_mode']) {
        'amount' => DiscountLimitMode.amount,
        'both' => DiscountLimitMode.both,
        _ => d.discountLimitMode,
      },
      newRoleDefaults: defaults is Map ? Map<String, dynamic>.from(defaults) : d.newRoleDefaults,
    );
  }

  /// The server keys, ready for `set_clinic_rules` (`{'approvals': toJson()}`).
  Map<String, dynamic> toJson() => <String, dynamic>{
    'expiry': expiry == ExpiryMode.afterHours ? 'after_hours' : 'day_change',
    if (expiry == ExpiryMode.afterHours && expiryHours != null) 'expiry_hours': expiryHours,
    'mode': switch (mode) {
      ApprovalMode.both => 'both',
      ApprovalMode.pinOnly => 'pin_only',
      ApprovalMode.remoteOnly => 'remote_only',
    },
    'audit_visibility': auditVisibility == AuditVisibility.ownerOnly
        ? 'owner_only'
        : 'by_permission',
    'days_back_mode': daysBackMode == DaysBackMode.calendar ? 'calendar' : 'working',
    'weekly_off_days': weeklyOffDays,
    'discount_limit_mode': switch (discountLimitMode) {
      DiscountLimitMode.percent => 'percent',
      DiscountLimitMode.amount => 'amount',
      DiscountLimitMode.both => 'both',
    },
    'new_role_defaults': newRoleDefaults,
  };

  ApprovalPolicy copyWith({
    ExpiryMode? expiry,
    int? Function()? expiryHours,
    ApprovalMode? mode,
    AuditVisibility? auditVisibility,
    DaysBackMode? daysBackMode,
    List<int>? weeklyOffDays,
    DiscountLimitMode? discountLimitMode,
    Map<String, dynamic>? newRoleDefaults,
  }) => ApprovalPolicy(
    expiry: expiry ?? this.expiry,
    expiryHours: expiryHours != null ? expiryHours() : this.expiryHours,
    mode: mode ?? this.mode,
    auditVisibility: auditVisibility ?? this.auditVisibility,
    daysBackMode: daysBackMode ?? this.daysBackMode,
    weeklyOffDays: weeklyOffDays ?? this.weeklyOffDays,
    discountLimitMode: discountLimitMode ?? this.discountLimitMode,
    newRoleDefaults: newRoleDefaults ?? this.newRoleDefaults,
  );
}
