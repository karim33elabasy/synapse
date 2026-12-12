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
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';

/// Choosing a PIN: type it, then type it again. The two screens are one widget so the lock
/// screen and "Change my PIN" behave the same. Calls [onSave] with both entries.
///
/// The required [length] (6 for people who approve sensitive actions, else 4) is stated above the
/// boxes before anyone types, the field shows exactly that many boxes, and a shorter PIN cannot
/// be submitted, so the screen never accepts an entry and then silently starts again.
class PinSetup extends StatefulWidget {
  const PinSetup({
    required this.onSave,
    required this.busy,
    this.failure,
    this.length = 4,
    super.key,
  });

  final void Function(String pin, String confirm) onSave;
  final bool busy;
  final Failure? failure;

  /// Exactly how many digits the new PIN has.
  final int length;

  @override
  State<PinSetup> createState() => _PinSetupState();
}

class _PinSetupState extends State<PinSetup> {
  String _first = '';
  String _value = '';
  bool _confirming = false;

  @override
  void didUpdateWidget(PinSetup old) {
    super.didUpdateWidget(old);
    // A refusal (too simple, mismatch, no internet) starts again from the first entry; the
    // reason stays on screen under the boxes.
    if (widget.failure != null && widget.failure != old.failure && !widget.busy) {
      _first = '';
      _value = '';
      _confirming = false;
    }
    if (widget.length != old.length && _value.length > widget.length) {
      _value = _value.substring(0, widget.length);
    }
  }

  bool get _complete => _value.length == widget.length;

  void _next() {
    if (!_complete || widget.busy) {
      return;
    }
    if (!_confirming) {
      setState(() {
        _first = _value;
        _value = '';
        _confirming = true;
      });
    } else {
      widget.onSave(_first, _value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Failure? f = widget.failure;
    final String intro = widget.length >= 6
        ? AuthStrings.pinChooseIntroSix.tr()
        : AuthStrings.pinChooseIntro.counted(widget.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (f != null && f is! ValidationFailure) ...<Widget>[
          FailureBanner(failure: f),
          const SizedBox(height: AppSizes.s16),
        ],
        Text(
          _confirming ? AuthStrings.pinConfirmLabel.tr() : intro,
          key: const ValueKey<String>('pin_intro'),
          textAlign: TextAlign.center,
          style: context.type.body.copyWith(color: context.colors.textSecondary),
        ),
        const SizedBox(height: AppSizes.s16),
        AppPinField(
          key: ValueKey<bool>(_confirming),
          value: _value,
          semanticLabel: AuthStrings.pinLabel.tr(),
          errorText: f is ValidationFailure ? f.messageKey.tr() : null,
          enabled: !widget.busy,
          minLength: widget.length,
          maxLength: widget.length,
          onChanged: (String v) => setState(() => _value = v),
          onSubmitted: (_) => _next(),
        ),
        const SizedBox(height: AppSizes.s8),
        Text(
          AuthStrings.pinProgress.counted(
            widget.length,
            args: <String>['${_value.length}', '${widget.length}'],
          ),
          key: const ValueKey<String>('pin_progress'),
          style: context.type.caption.copyWith(color: context.colors.textMuted),
        ),
        const SizedBox(height: AppSizes.s16),
        AppPinPad(
          enabled: !widget.busy,
          canSubmit: _complete,
          onDigit: (String d) {
            if (_value.length < widget.length) {
              setState(() => _value += d);
            }
          },
          onBackspace: () {
            if (_value.isNotEmpty) {
              setState(() => _value = _value.substring(0, _value.length - 1));
            }
          },
          onSubmit: _next,
          backspaceLabel: AuthStrings.pinBackspace.tr(),
          submitLabel: AuthStrings.pinSave.tr(),
        ),
        const SizedBox(height: AppSizes.s16),
        AppButton(
          key: const ValueKey<String>('pin_save'),
          label: AuthStrings.pinSave.tr(),
          size: AppButtonSize.lg,
          expand: true,
          isLoading: widget.busy,
          onPressed: _complete ? _next : null,
        ),
      ],
    );
  }
}
