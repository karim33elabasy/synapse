import 'package:equatable/equatable.dart';

/// The member's Help switch (specs/013 R6): explanations under every step and field.
class HelpState extends Equatable {
  const HelpState({this.mode, this.days = 0, this.noteShown = false});

  /// Sign-in days after which automatic Help turns itself off.
  static const int autoDays = 10;

  /// null = automatic, `on` or `off`.
  final String? mode;

  /// Sign-in days counted so far (across every PC).
  final int days;

  /// This PC already said "Help is now off".
  final bool noteShown;

  bool get on => mode == 'on' || (mode == null && days < autoDays);

  /// Automatic Help has just turned itself off: say so once.
  bool get showOffNote => mode == null && days >= autoDays && !noteShown;

  @override
  List<Object?> get props => <Object?>[mode, days, noteShown];
}
