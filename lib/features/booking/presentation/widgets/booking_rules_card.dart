import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_hint.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Where a resolved value came from, in plain words: "Set for this doctor", "From the Dental
/// department", "From the Nasr City branch", "From the institution" or "Clinic default".
/// [from] is a `BookingSettings.from` entry (`doctor|department|branch|institution|default`).
String ruleSourceText(String? from, {String? departmentName, String? branchName}) {
  switch (PolicyLevel.fromWire(from)) {
    case PolicyLevel.doctor:
      return BookingStrings.rulesSetDoctor.tr();
    case PolicyLevel.department:
      return (departmentName ?? '').isEmpty
          ? BookingStrings.rulesFromDepartmentAny.tr()
          : BookingStrings.rulesFromDepartment.tr(args: <String>[departmentName!]);
    case PolicyLevel.branch:
      return (branchName ?? '').isEmpty
          ? BookingStrings.rulesFromBranchAny.tr()
          : BookingStrings.rulesFromBranch.tr(args: <String>[branchName!]);
    case PolicyLevel.institution:
      return BookingStrings.rulesFromInstitution.tr();
    case null:
      return BookingStrings.rulesFromDefault.tr();
  }
}

/// The booking system in one plain line ("By exact time, 20-minute slots").
String ruleSystemText(BookingSettings s) => switch (s.policy) {
  BookingPolicy.fixedTime => BookingStrings.rulesFixed.tr(args: <String>['${s.slotMinutes}']),
  BookingPolicy.mixed => BookingStrings.rulesMixed.tr(args: <String>['${s.slotMinutes}']),
  BookingPolicy.period => BookingStrings.rulesPeriod.tr(),
  BookingPolicy.bookingOrder => BookingStrings.rulesOrder.tr(),
  BookingPolicy.walkIn => BookingStrings.rulesWalkIn.tr(),
};

/// One rule of the card: what it says and the keys it is made of (for "where it comes from").
class _Rule {
  const _Rule(this.text, this.keys);

  final String text;
  final List<PolicyKey> keys;
}

/// The rules that matter for [s]'s system, in the order reception needs them.
List<_Rule> _rules(BookingSettings s, {required bool canOverbook}) {
  final List<_Rule> out = <_Rule>[
    _Rule(ruleSystemText(s), <PolicyKey>[
      PolicyKey.policy,
      if (s.policy == BookingPolicy.fixedTime || s.policy == BookingPolicy.mixed)
        PolicyKey.slotMinutes,
    ]),
  ];
  final bool inPeriods = s.policy == BookingPolicy.period || s.policy == BookingPolicy.bookingOrder;
  if (inPeriods) {
    final int? max = s.periodMax;
    out.add(
      _Rule(
        max == null
            ? BookingStrings.rulesNoMax.tr()
            : BookingStrings.rulesMax.tr(args: <String>['$max']),
        const <PolicyKey>[PolicyKey.periodMax],
      ),
    );
    if (max != null) {
      out.add(
        _Rule(
          !s.allowOver
              ? BookingStrings.rulesExtrasOff.tr()
              : (canOverbook ? BookingStrings.rulesExtrasYou : BookingStrings.rulesExtrasApproval)
                    .tr(args: <String>['${s.overMax}']),
          <PolicyKey>[PolicyKey.allowOver, if (s.allowOver) PolicyKey.overMax],
        ),
      );
    }
  }
  if (s.policy == BookingPolicy.fixedTime || s.policy == BookingPolicy.mixed) {
    out.add(
      _Rule(BookingStrings.rulesLate.tr(args: <String>['${s.lateAfterMin}']), const <PolicyKey>[
        PolicyKey.lateAfterMin,
      ]),
    );
  }
  if (s.policy != BookingPolicy.walkIn && s.policy != BookingPolicy.mixed) {
    out.add(
      _Rule(
        (s.walkInsBetween ? BookingStrings.rulesWalkInsYes : BookingStrings.rulesWalkInsNo).tr(),
        const <PolicyKey>[PolicyKey.walkInsBetween],
      ),
    );
  }
  return out;
}

/// "How Dr X takes bookings": the chosen doctor's booking system in one line, and on tap every rule
/// that applies with where it comes from (doctor > department > branch > institution).
class BookingRulesCard extends StatefulWidget {
  const BookingRulesCard({
    required this.doctorName,
    required this.settings,
    this.departmentName,
    this.branchName,
    this.canOverbook = false,
    this.keyPrefix = 'book',
    super.key,
  });

  final String doctorName;

  /// The resolved settings; their `from` says where each value comes from.
  final BookingSettings settings;
  final String? departmentName;
  final String? branchName;

  /// The member may add extra patients without asking a manager.
  final bool canOverbook;
  final String keyPrefix;

  @override
  State<BookingRulesCard> createState() => _BookingRulesCardState();
}

class _BookingRulesCardState extends State<BookingRulesCard> {
  bool _open = false;

  String _source(List<PolicyKey> keys) {
    final List<String> texts = <String>[];
    for (final PolicyKey k in keys) {
      final String t = ruleSourceText(
        widget.settings.from[k],
        departmentName: widget.departmentName,
        branchName: widget.branchName,
      );
      if (!texts.contains(t)) {
        texts.add(t);
      }
    }
    return texts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<_Rule> rules = _rules(widget.settings, canOverbook: widget.canOverbook);
    return AppCard(
      key: ValueKey<String>('${widget.keyPrefix}_rules_card'),
      padding: const EdgeInsets.all(AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.info, size: 16, color: c.info),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text:
                            '${BookingStrings.rulesTitle.tr(args: <String>[widget.doctorName])}: ',
                        style: context.type.label.copyWith(color: c.textPrimary),
                      ),
                      TextSpan(
                        text: rules.first.text,
                        style: context.type.body.copyWith(color: c.textPrimary),
                      ),
                    ],
                  ),
                  maxLines: _open ? null : 1,
                  overflow: _open ? null : TextOverflow.ellipsis,
                ),
              ),
              AppHint(BookingStrings.rulesOrderHelp.tr()),
              AppButton(
                key: ValueKey<String>('${widget.keyPrefix}_rules_toggle'),
                label: (_open ? BookingStrings.rulesLess : BookingStrings.rulesDetails).tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _open = !_open),
              ),
            ],
          ),
          if (_open)
            for (final _Rule r in rules) _RuleLine(text: r.text, source: _source(r.keys)),
        ],
      ),
    );
  }
}

class _RuleLine extends StatelessWidget {
  const _RuleLine({required this.text, required this.source});

  final String text;
  final String source;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSizes.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(text, style: context.type.body.copyWith(color: c.textPrimary)),
          Text(source, style: context.type.caption.copyWith(color: c.textMuted)),
        ],
      ),
    );
  }
}
