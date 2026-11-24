/// Spacing, radius, control sizes and breakpoints (docs/DESIGN_SYSTEM.md sections 4 and 5).
abstract class AppSizes {
  // Spacing, 4-point grid.
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;
  static const double s64 = 64;

  // Radius.
  static const double r6 = 6;
  static const double r8 = 8;
  static const double r12 = 12;
  static const double r16 = 16;

  // Controls.
  static const double controlDesktop = 40;
  static const double controlTouch = 48;
  static const double rowDesktop = 44;
  static const double rowTouch = 56;
  static const double iconDesktop = 20;
  static const double iconTouch = 24;

  // Breakpoints (logical pixels).
  static const double bpTablet = 600;
  static const double bpDesktop = 900;
  static const double bpDesktopWide = 1280;

  // Shell.
  static const double railCollapsed = 72;
  static const double railExpanded = 232;
  static const double topBarHeight = 64;
  static const double pageGutterDesktop = 24;
  static const double pageGutterTablet = 16;

  // Sheets and dialogs.
  static const double sheetNarrow = 480;
  static const double sheetWide = 640;

  /// Editors of Automation (a message, a rule): specs/017 ui-contract.
  static const double sheetMedium = 560;
  static const double dialogMax = 560;
  static const double formMax = 720;
  static const double textMax = 920;

  // Inbox (specs/016 ui-contract and the approved mock-up).
  /// The conversation list and the person pane of `AppThreePane`.
  static const double inboxPane = 340;

  /// From this width the person pane sits beside the thread; below it, it is an overlay.
  static const double bpInboxThreePanes = 1600;

  /// The widest a message bubble grows.
  static const double bubbleMax = 560;

  /// Smallest height of a conversation row (`AppConversationTile`).
  static const double conversationRowDesktop = 72;
  static const double conversationRowTouch = 80;

  /// The bar on the start side of a selected row.
  static const double selectionBar = 3;

  /// The small round counter beside a conversation (unread messages).
  static const double countPill = 20;

  /// Icons inside chips and message states.
  static const double chipIcon = 14;

  /// The tag picker card.
  static const double tagPickerWidth = 360;
  static const double tagPickerListMax = 320;

  /// The coach beside the flow editor at 1366 and up (specs/017 ui-contract.md).
  static const double coachPanel = 360;

  /// One preset card in Automation › Presets (specs/017 ui-contract.md); cards wrap in rows.
  static const double presetCard = 360;
}
