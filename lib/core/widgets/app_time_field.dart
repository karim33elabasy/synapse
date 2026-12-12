import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_clock_picker.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A time of day typed the way reception types it (phase 2, review B item 5): «7», «7م», «730», «7:30», «19»,
/// «٧ونص». A bare hour is placed inside [window] (the doctor's hours), else the clinic's usual hours, so «7»
/// is 7 in the evening for an evening clinic; the field says how it read it («= 7:00 م (بالليل)») while
/// typing and shows the clock form once committed (leaving the field or Enter). A value that is not a time
/// keeps the text and shows the message under the field. The clock button opens a picker with [suggestions]
/// (the doctor's start and end, now) and hours, ص / م and minutes.
class AppTimeField extends StatefulWidget {
  const AppTimeField({
    required this.onChanged,
    this.value,
    this.label,
    this.help,
    this.description,
    this.autofocus = false,
    this.window,
    this.anchor,
    this.suggestions = const <TimeSuggestion>[],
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

  /// The hours this time belongs to (the doctor's day); null uses the clinic's usual hours.
  final ({int start, int end})? window;

  /// When 7:00 and 19:00 both fit [window], the one nearest this minute wins (an end field passes its start).
  final int? anchor;

  /// Ready-made times offered at the top of the picker.
  final List<TimeSuggestion> suggestions;

  @override
  State<AppTimeField> createState() => _AppTimeFieldState();
}

class _AppTimeFieldState extends State<AppTimeField> {
  late final TextEditingController _controller = TextEditingController(text: _shown(widget.value));
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);
  String? _errorKey;

  /// How the text being typed was read, shown under the field until it is committed.
  String? _echo;

  @override
  void didUpdateWidget(AppTimeField old) {
    super.didUpdateWidget(old);
    // A value set from outside (a prefilled day, a reset) replaces the text unless the person is typing.
    if (widget.value != old.value && !_focus.hasFocus) {
      final int? parsed = _parse(_controller.text);
      if (parsed != widget.value) {
        _controller.text = _shown(widget.value);
        _echo = null;
        _errorKey = null;
      }
    }
  }

  int? _parse(String text) =>
      TimeInput.parseSmart(text.trim(), window: widget.window, anchor: widget.anchor);

  String _shown(int? minutes) => minutes == null
      ? ''
      : TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

  /// «7:00 م (بالليل)».
  String _read(int minutes) {
    final String part = switch (TimeInput.partOf(minutes)) {
      PartOfClock.morning => TimeStrings.partMorning,
      PartOfClock.afternoon => TimeStrings.partAfternoon,
      PartOfClock.evening => TimeStrings.partEvening,
      PartOfClock.night => TimeStrings.partNight,
    }.tr();
    return TimeStrings.readAs.tr(args: <String>[_shown(minutes), part]);
  }

  /// True from the moment the field gains focus until the tap that focused it has been handled (QA2 F22):
  /// a mouse click focuses on pointer-down and then collapses the selection to the click position on
  /// pointer-up, after the post-frame selection, so the typed text landed beside the old one.
  bool _selectOnTap = false;

  void _selectAll() {
    _controller.selection = TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
  }

  void _onFocus() {
    if (!_focus.hasFocus) {
      _selectOnTap = false;
      _commit();
      return;
    }
    _selectOnTap = true;
    // Typing replaces what is there (a prefilled «9:00 am» no longer turns into «9:00 am9»).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _focus.hasFocus) {
        _selectAll();
      }
    });
  }

  void _onTap() {
    if (_selectOnTap) {
      _selectOnTap = false;
      _selectAll();
    }
  }

  /// A complete, valid time is reported while typing, so a save that follows at once reads it. The text
  /// is only reshaped to the clock form on commit (leaving the field or Enter).
  void _live(String text) {
    final int? minutes = _parse(text);
    setState(() => _echo = minutes == null ? null : _read(minutes));
    if (minutes != null) {
      widget.onChanged(minutes);
    }
  }

  void _commit() {
    final String text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() {
        _errorKey = null;
        _echo = null;
      });
      widget.onChanged(null);
      return;
    }
    final int? minutes = _parse(text);
    if (minutes == null) {
      setState(() {
        _errorKey = TimeStrings.invalid;
        _echo = null;
      });
      return;
    }
    setState(() {
      _errorKey = null;
      _echo = null;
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
      hint: _echo,
      ltr: true,
      autofocus: widget.autofocus,
      errorText: _errorKey?.tr(),
      onChanged: (String t) {
        _selectOnTap = false;
        _live(t);
      },
      onSubmitted: (String _) => _commit(),
      onTap: _onTap,
      suffix: AppIconButton(
        key: const ValueKey<String>('time_field_pick'),
        icon: AppIcons.clock,
        tooltip: TimeStrings.pickTime.tr(),
        onPressed: () async {
          final int? m = await showAppClockPicker(
            context,
            initial: _parse(_controller.text) ?? widget.value,
            window: widget.window,
            suggestions: widget.suggestions,
          );
          if (m == null || !mounted) {
            return;
          }
          setState(() {
            _errorKey = null;
            _echo = null;
            _controller.text = _shown(m);
          });
          widget.onChanged(m);
        },
      ),
    );
  }
}
