import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pickers.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A time of day typed as `HH:MM`. Read when the field loses focus or Enter is pressed: rounded to
/// five minutes and shown as a 12-hour clock with the marker of the language. A value that is not a
/// time keeps the text and shows the message under the field.
class AppTimeField extends StatefulWidget {
  const AppTimeField({
    required this.onChanged,
    this.value,
    this.label,
    this.help,
    this.description,
    this.autofocus = false,
    super.key,
  });

  /// Minutes since midnight, or null when no time is set.
  final int? value;
  final ValueChanged<int?> onChanged;
  final String? label;
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;
  final bool autofocus;

  @override
  State<AppTimeField> createState() => _AppTimeFieldState();
}

class _AppTimeFieldState extends State<AppTimeField> {
  late final TextEditingController _controller = TextEditingController(text: _shown(widget.value));
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);
  String? _errorKey;

  String _shown(int? minutes) => minutes == null
      ? ''
      : TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

  void _onFocus() {
    if (!_focus.hasFocus) {
      _commit();
    }
  }

  /// A complete, valid time is reported while typing, so a save that follows at once reads it. The text
  /// is only reshaped to the clock form on commit (leaving the field or Enter).
  void _live(String text) {
    final int? minutes = TimeInput.parse(text.trim());
    if (minutes != null) {
      widget.onChanged(minutes);
    }
  }

  void _commit() {
    final String text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _errorKey = null);
      widget.onChanged(null);
      return;
    }
    final int? minutes = TimeInput.parse(text);
    if (minutes == null) {
      setState(() => _errorKey = TimeStrings.invalid);
      return;
    }
    setState(() {
      _errorKey = null;
      _controller.text = _shown(minutes);
    });
    widget.onChanged(minutes);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: _controller,
      focusNode: _focus,
      label: widget.label,
      help: widget.help,
      description: widget.description,
      ltr: true,
      autofocus: widget.autofocus,
      errorText: _errorKey?.tr(),
      onChanged: _live,
      onSubmitted: (String _) => _commit(),
      suffix: AppIconButton(
        key: const ValueKey<String>('time_field_pick'),
        icon: AppIcons.clock,
        tooltip: TimeStrings.pickTime.tr(),
        onPressed: () async {
          final int? m = await showAppTimePicker(
            context,
            initial: TimeInput.parse(_controller.text.trim()),
          );
          if (m == null || !mounted) {
            return;
          }
          setState(() {
            _errorKey = null;
            _controller.text = _shown(m);
          });
          widget.onChanged(m);
        },
      ),
    );
  }
}
