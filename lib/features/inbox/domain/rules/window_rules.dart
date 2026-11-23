/// How the reply window looks right now (specs/016 ui-contract "Window strip").
enum ReplyWindowTone {
  /// The person wrote within the last 24 hours: reply freely.
  open,

  /// Less than an hour left.
  closingSoon,

  /// No message from the person in 24 hours: send by hand, or wait for them to write.
  closed,
}

/// The reply window and the free entry window of one conversation at [now].
class WindowState {
  const WindowState({required this.tone, required this.replyLeft, required this.freeLeft});

  final ReplyWindowTone tone;

  /// Time left to reply freely; zero when closed.
  final Duration replyLeft;

  /// Time left in the free entry window (after an ad click); null when there is none or it ended.
  final Duration? freeLeft;

  bool get canReply => tone != ReplyWindowTone.closed;
}

abstract final class WindowRules {
  /// Under this, the strip turns to a warning.
  static const Duration closingSoon = Duration(hours: 1);

  static WindowState at({
    required DateTime now,
    required DateTime? windowEndsAt,
    required DateTime? freeEndsAt,
  }) {
    final Duration reply = windowEndsAt == null ? Duration.zero : windowEndsAt.difference(now);
    final Duration? free = freeEndsAt == null || !freeEndsAt.isAfter(now)
        ? null
        : freeEndsAt.difference(now);
    if (reply <= Duration.zero) {
      return WindowState(tone: ReplyWindowTone.closed, replyLeft: Duration.zero, freeLeft: free);
    }
    return WindowState(
      tone: reply < closingSoon ? ReplyWindowTone.closingSoon : ReplyWindowTone.open,
      replyLeft: reply,
      freeLeft: free,
    );
  }

  /// Whole minutes left, rounded down, as (days, hours, minutes) for "5 h 12 m" / "2 d 4 h".
  static (int, int, int) parts(Duration d) {
    final int mins = d.isNegative ? 0 : d.inMinutes;
    return (mins ~/ (24 * 60), (mins ~/ 60) % 24, mins % 60);
  }
}
