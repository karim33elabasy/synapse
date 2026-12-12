import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_pin_field.dart';
import 'package:synapse/core/widgets/app_pin_pad.dart';

/// PIN typing: the boxes, the number pad, and what went wrong (tries left, needs internet).
/// Digits are never shown. Typed text is cleared after each wrong attempt ([attempt] changes).
class PinEntry extends StatefulWidget {
  const PinEntry({
    required this.onSubmit,
    required this.busy,
    required this.attempt,
    this.failure,
    this.submitLabel,
    this.fieldLabel,
    this.hint,
    super.key,
  });

  final void Function(String pin) onSubmit;
  final bool busy;
  final int attempt;
  final Failure? failure;
  final String? submitLabel;
  final String? fieldLabel;
  final String? hint;

  @override
  State<PinEntry> createState() => _PinEntryState();
}

class _PinEntryState extends State<PinEntry> with SingleTickerProviderStateMixin {
  String _value = '';

  /// A short side-to-side shake of the boxes after a wrong PIN, so it reads as "try again"
  /// and not as the screen resetting. Skipped when the system asks for reduced motion.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void didUpdateWidget(PinEntry old) {
    super.didUpdateWidget(old);
    if (old.attempt != widget.attempt) {
      _value = '';
      if (widget.attempt > old.attempt && !MediaQuery.of(context).disableAnimations) {
        _shake.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  String? get _error {
    final Failure? f = widget.failure;
    if (f is WrongPinFailure) {
      return trCounted(f.messageKey, <String>['${f.triesLeft}']);
    }
    if (f is PinWaitFailure) {
      return trCounted(f.messageKey, <String>['${f.seconds}']);
    }
    if (f != null &&
        (f is ValidationFailure || f is NeedsInternetFailure || f is NotAllowedFailure)) {
      return f.messageKey.tr();
    }
    return null;
  }

  void _submit() {
    if (_value.length >= 4 && !widget.busy) {
      widget.onSubmit(_value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (widget.hint != null) ...<Widget>[
          Text(
            widget.hint!,
            textAlign: TextAlign.center,
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        AnimatedBuilder(
          animation: _shake,
          builder: (BuildContext context, Widget? child) {
            final double t = _shake.value;
            final double dx = math.sin(t * math.pi * 6) * 10 * (1 - t);
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          child: AppPinField(
            key: ValueKey<int>(widget.attempt),
            value: _value,
            semanticLabel: widget.fieldLabel ?? AuthStrings.pinLabel.tr(),
            errorText: _error,
            enabled: !widget.busy,
            onChanged: (String v) => setState(() => _value = v),
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(height: AppSizes.s20),
        AppPinPad(
          enabled: !widget.busy,
          canSubmit: _value.length >= 4,
          onDigit: (String d) {
            if (_value.length < 6) {
              setState(() => _value += d);
            }
          },
          onBackspace: () {
            if (_value.isNotEmpty) {
              setState(() => _value = _value.substring(0, _value.length - 1));
            }
          },
          onSubmit: _submit,
          backspaceLabel: AuthStrings.pinBackspace.tr(),
          submitLabel: widget.submitLabel ?? AuthStrings.lockUnlock.tr(),
        ),
        const SizedBox(height: AppSizes.s16),
        AppButton(
          key: const ValueKey<String>('pin_submit'),
          label: widget.submitLabel ?? AuthStrings.lockUnlock.tr(),
          size: AppButtonSize.lg,
          expand: true,
          isLoading: widget.busy,
          onPressed: _value.length >= 4 ? _submit : null,
        ),
      ],
    );
  }
}
