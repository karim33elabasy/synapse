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

  // Radius (Obsidian Glass, specs/020 data-model section 2.1).
  /// Progress bars, small marks.
  static const double rXs = 5;

  /// Tags, tooltips, small inner marks.
  static const double rSm = 9;

  /// Buttons, inputs, rail items, segmented controls.
  static const double rMd = 12;

  /// Cards, panels, tables, KPI tiles.
  static const double rLg = 18;

  /// Dialogs, side sheets, the lock card.
  static const double rXl = 26;

  /// Chips and pills, avatars, dots.
  static const double rFull = 999;

  /// The old names keep the new values; nothing uses them any more (specs/020 T085).
  @Deprecated('Use rSm (specs/020)')
  static const double r6 = rSm;
  @Deprecated('Use rMd (specs/020)')
  static const double r8 = rMd;
  @Deprecated('Use rLg (specs/020)')
  static const double r12 = rLg;
  @Deprecated('Use rXl (specs/020)')
  static const double r16 = rXl;

  // Glass and light (specs/020).
  /// Blur of floating layers at the Full effects level (standard deviation).
  static const double glassBlurSigma = 18;

  /// Blur radius of the primary button's glow.
  static const double glowBlur = 22;

  /// Blur radius of the halo around the keyboard focus ring.
  static const double focusHalo = 18;

  /// Height of the gradient thread on a hero card.
  static const double heroThread = 2;

  /// The widest a Hairline figure is drawn.
  static const double figureMaxWidth = 420;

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
