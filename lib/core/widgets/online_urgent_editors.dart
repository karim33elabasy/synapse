import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';

/// A catalog service the urgent visit can use: its price is the urgent fee.
class OnlineServiceOption {
  const OnlineServiceOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// The clinic's working services by name, live from the local catalog; empty when no database is registered
/// (a widget test) so the picker still builds.
Stream<List<OnlineServiceOption>> watchOnlineServices() {
  if (!GetIt.I.isRegistered<AppDatabase>()) {
    return Stream<List<OnlineServiceOption>>.value(const <OnlineServiceOption>[]);
  }
  return GetIt.I<AppDatabase>()
      .watch(
        'SELECT id, name FROM ${Tables.catalogItems} '
        "WHERE kind = 'service' AND deleted_at IS NULL AND is_active = 1 ORDER BY name",
      )
      .map(
        (List<DbRow> rows) => <OnlineServiceOption>[
          for (final DbRow r in rows)
            OnlineServiceOption(id: r['id']! as String, name: (r['name'] as String?) ?? ''),
        ],
      );
}

/// `online_urgent_item`: a service picker. The id is what is stored; "follow the level above" clears it.
class UrgentItemEditor extends StatelessWidget {
  const UrgentItemEditor({required this.value, required this.busy, required this.onSet, super.key});

  final Object? value;
  final bool busy;
  final ValueChanged<Object> onSet;

  @override
  Widget build(BuildContext context) {
    return AppWatchBuilder<List<OnlineServiceOption>>(
      watch: watchOnlineServices,
      builder: (BuildContext context, AsyncSnapshot<List<OnlineServiceOption>> snap) {
        final List<OnlineServiceOption> items = snap.data ?? const <OnlineServiceOption>[];
        OnlineServiceOption? chosen;
        for (final OnlineServiceOption o in items) {
          if (o.id == value) {
            chosen = o;
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            IgnorePointer(
              ignoring: busy,
              child: AppSelect<OnlineServiceOption>(
                key: const ValueKey<String>('urgent_item_select'),
                items: items,
                labelOf: (OnlineServiceOption o) => o.name,
                value: chosen,
                placeholder: BookingPolicyStrings.bpUrgentItemPlaceholder.tr(),
                onChanged: (OnlineServiceOption o) => onSet(o.id),
              ),
            ),
            if (value == null)
              Text(
                BookingPolicyStrings.bpUrgentItemNone.tr(),
                key: const ValueKey<String>('urgent_item_none'),
                style: context.type.caption.copyWith(color: context.colors.textMuted),
              ),
          ],
        );
      },
    );
  }
}

/// `online_urgent_hours`: from and to (the app's time field), or the doctor's periods (stored as "follow").
class UrgentHoursEditor extends StatefulWidget {
  const UrgentHoursEditor({
    required this.value,
    required this.busy,
    required this.canClear,
    required this.onSet,
    required this.onClear,
    super.key,
  });

  final Object? value;
  final bool busy;

  /// "The doctor's periods" can be chosen: the value is set here and the level above has none.
  final bool canClear;
  final ValueChanged<Object> onSet;
  final VoidCallback onClear;

  @override
  State<UrgentHoursEditor> createState() => _UrgentHoursEditorState();
}

class _UrgentHoursEditorState extends State<UrgentHoursEditor> {
  int? _from;
  int? _to;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(UrgentHoursEditor old) {
    super.didUpdateWidget(old);
    // A value from outside (saved, or "follow the level above") replaces what is shown, never half-typed times.
    if (old.value != widget.value &&
        (widget.value == null || PolicyKey.urgentHoursOf(widget.value) != null)) {
      _read();
    }
  }

  void _read() {
    final (String, String)? h = PolicyKey.urgentHoursOf(widget.value);
    _from = h == null ? null : minutesOf(h.$1);
    _to = h == null ? null : minutesOf(h.$2);
  }

  /// "HH:MM" as minutes since midnight.
  static int minutesOf(String hhmm) {
    final List<String> p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  /// Minutes since midnight as "HH:MM".
  static String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  bool get _bad => _from != null && _to != null && _from! >= _to!;

  void _changed() {
    setState(() {});
    final int? from = _from;
    final int? to = _to;
    if (from != null && to != null && from < to) {
      widget.onSet(<String, String>{'from': clock(from), 'to': clock(to)});
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppChip(
            key: const ValueKey<String>('urgent_hours_all'),
            label: BookingPolicyStrings.bpUrgentHoursAll.tr(),
            selected: widget.value == null,
            onPressed: widget.busy || widget.value == null || !widget.canClear
                ? null
                : widget.onClear,
          ),
        ),
        IgnorePointer(
          ignoring: widget.busy,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s12,
            children: <Widget>[
              Expanded(
                child: AppTimeField(
                  key: const ValueKey<String>('urgent_hours_from'),
                  label: BookingPolicyStrings.bpUrgentFrom.tr(),
                  value: _from,
                  onChanged: (int? v) {
                    _from = v;
                    _changed();
                  },
                ),
              ),
              Expanded(
                child: AppTimeField(
                  key: const ValueKey<String>('urgent_hours_to'),
                  label: BookingPolicyStrings.bpUrgentTo.tr(),
                  value: _to,
                  anchor: _from,
                  onChanged: (int? v) {
                    _to = v;
                    _changed();
                  },
                ),
              ),
            ],
          ),
        ),
        if (_bad)
          Text(
            BookingPolicyStrings.bpUrgentHoursBad.tr(),
            key: const ValueKey<String>('urgent_hours_bad'),
            style: context.type.caption.copyWith(color: c.danger),
          ),
      ],
    );
  }
}
