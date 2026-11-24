import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';

/// The kinds of suggestion the coach makes from a flow's numbers (spec US6 scenario 4).
enum FlowSuggestionKind { abWinner, dropOff, readNoReply }

/// One suggestion: its kind, the step it is about (by key; null for the A/B block) and its figures.
class FlowSuggestion extends Equatable {
  const FlowSuggestion.abWinner({
    required String this.winner,
    required String this.loser,
    required this.winnerReplied,
    required this.winnerBooked,
    required this.loserReplied,
    required this.loserBooked,
  }) : kind = FlowSuggestionKind.abWinner,
       stepKey = null,
       percent = 0;

  const FlowSuggestion.step(this.kind, {required String this.stepKey, required this.percent})
    : winner = null,
      loser = null,
      winnerReplied = 0,
      winnerBooked = 0,
      loserReplied = 0,
      loserBooked = 0;

  final FlowSuggestionKind kind;
  final String? stepKey;

  /// Drop-off: the share that stopped at the step; read with no reply: the share that read it.
  final int percent;

  /// A/B: `a` or `b`, and each side's reply and booking rates in percent.
  final String? winner;
  final String? loser;
  final int winnerReplied;
  final int winnerBooked;
  final int loserReplied;
  final int loserBooked;

  @override
  List<Object?> get props => <Object?>[
    kind,
    stepKey,
    percent,
    winner,
    loser,
    winnerReplied,
    winnerBooked,
    loserReplied,
    loserBooked,
  ];
}

/// Suggestions from `flow_step_stats`, computed on the device (T041). Pure.
/// - A/B winner: both sides have at least [minPerSide] people; the side with the higher booking rate wins, the reply
///   rate decides a tie; equal on both says nothing.
/// - Drop-off: a message step where [dropOffPercent]% or more of the people who reached it stopped there (the send
///   failed, expired or was skipped), counted once at least [minPeople] reached it.
/// - Read with almost no replies: a message step read by [readPercent]% or more of those it was sent to and answered
///   by under [almostNonePercent]% of those who read it, once sent to at least [minPeople].
abstract final class FlowSuggestions {
  static const int minPerSide = 50;
  static const int minPeople = 20;
  static const int dropOffPercent = 40;
  static const int readPercent = 80;
  static const int almostNonePercent = 5;

  static List<FlowSuggestion> of(List<StepNumbers> steps, List<SplitSide> sides) {
    final List<FlowSuggestion> out = <FlowSuggestion>[];
    final FlowSuggestion? ab = _ab(sides);
    if (ab != null) {
      out.add(ab);
    }
    for (final StepNumbers s in steps) {
      if (s.kind != 'message') {
        continue;
      }
      final int lost = s.failed + s.expired + s.skippedTotal;
      final int reached = s.entered > 0 ? s.entered : s.sent + lost;
      if (reached >= minPeople && lost * 100 >= dropOffPercent * reached) {
        out.add(
          FlowSuggestion.step(
            FlowSuggestionKind.dropOff,
            stepKey: s.stepKey,
            percent: _pct(lost, reached),
          ),
        );
      }
      if (s.sent >= minPeople &&
          s.read * 100 >= readPercent * s.sent &&
          s.replied * 100 < almostNonePercent * s.read) {
        out.add(
          FlowSuggestion.step(
            FlowSuggestionKind.readNoReply,
            stepKey: s.stepKey,
            percent: _pct(s.read, s.sent),
          ),
        );
      }
    }
    return out;
  }

  static FlowSuggestion? _ab(List<SplitSide> sides) {
    SplitSide? a;
    SplitSide? b;
    for (final SplitSide s in sides) {
      if (s.side == 'a') {
        a = s;
      } else if (s.side == 'b') {
        b = s;
      }
    }
    if (a == null || b == null || a.entered < minPerSide || b.entered < minPerSide) {
      return null;
    }
    // Compared as cross products: no rounding decides a winner.
    final int booked = (a.booked * b.entered).compareTo(b.booked * a.entered);
    final int replied = (a.replied * b.entered).compareTo(b.replied * a.entered);
    final int order = booked != 0 ? booked : replied;
    if (order == 0) {
      return null;
    }
    final (SplitSide w, SplitSide l) = order > 0 ? (a, b) : (b, a);
    return FlowSuggestion.abWinner(
      winner: w.side,
      loser: l.side,
      winnerReplied: _pct(w.replied, w.entered),
      winnerBooked: _pct(w.booked, w.entered),
      loserReplied: _pct(l.replied, l.entered),
      loserBooked: _pct(l.booked, l.entered),
    );
  }

  static int _pct(int part, int whole) => whole <= 0 ? 0 : (part * 100 / whole).round();
}
