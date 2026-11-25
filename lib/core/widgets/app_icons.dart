import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The one icon set (Lucide). Screens use these names, never the package directly,
/// so the set can be changed in one place.
abstract class AppIcons {
  static const IconData today = LucideIcons.house;
  static const IconData patients = LucideIcons.users;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData clock = LucideIcons.clock;
  static const IconData doctors = LucideIcons.stethoscope;
  static const IconData chevronsUpDown = LucideIcons.chevronsUpDown;
  static const IconData queue = LucideIcons.listOrdered;
  static const IconData tasks = LucideIcons.listChecks;
  static const IconData money = LucideIcons.coins;
  static const IconData reports = LucideIcons.chartColumn;
  static const IconData settings = LucideIcons.settings;
  static const IconData gallery = LucideIcons.paintbrush;

  static const IconData search = LucideIcons.search;
  static const IconData bell = LucideIcons.bell;
  static const IconData language = LucideIcons.languages;
  static const IconData sun = LucideIcons.sun;
  static const IconData moon = LucideIcons.moon;
  static const IconData add = LucideIcons.plus;
  static const IconData minus = LucideIcons.minus;
  static const IconData wallet = LucideIcons.wallet;

  /// Expenses (money paid out): the rail entry and the empty list.
  static const IconData receipt = LucideIcons.receipt;
  static const IconData close = LucideIcons.x;
  static const IconData megaphone = LucideIcons.megaphone;
  static const IconData pin = LucideIcons.pin;
  static const IconData pinOff = LucideIcons.pinOff;
  static const IconData userX = LucideIcons.userX;
  static const IconData check = LucideIcons.check;
  static const IconData checkCircle = LucideIcons.circleCheck;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData info = LucideIcons.info;
  static const IconData error = LucideIcons.circleAlert;
  static const IconData copy = LucideIcons.copy;
  static const IconData more = LucideIcons.ellipsisVertical;
  // Growth reports (specs/019): the change against the period before.
  static const IconData deltaUp = LucideIcons.arrowUp;
  static const IconData deltaDown = LucideIcons.arrowDown;
  static const IconData deltaSame = LucideIcons.equal;
  static const IconData printer = LucideIcons.printer;
  static const IconData edit = LucideIcons.pencil;
  static const IconData dragHandle = LucideIcons.gripVertical;
  static const IconData saved = LucideIcons.hardDrive;
  static const IconData syncUpToDate = LucideIcons.cloudCheck;
  static const IconData syncOffline = LucideIcons.cloudOff;
  static const IconData syncWaiting = LucideIcons.cloudUpload;
  static const IconData syncAttention = LucideIcons.triangleAlert;
  static const IconData user = LucideIcons.user;
  static const IconData family = LucideIcons.usersRound;
  static const IconData phone = LucideIcons.phone;
  static const IconData chat = LucideIcons.messageCircle;
  static const IconData history = LucideIcons.history;

  /// "Undo last step" on a queue ticket (the arrow mirrors in RTL).
  static const IconData undo = LucideIcons.undo2Dir;
  static const IconData lock = LucideIcons.lockKeyhole;
  static const IconData privacy = LucideIcons.shieldCheck;
  static const IconData pulse = LucideIcons.activity;
  static const IconData backspace = LucideIcons.delete;
  static const IconData userSwitch = LucideIcons.userRoundCog;
  static const IconData myPanel = LucideIcons.circleUserRound;
  static const IconData password = LucideIcons.keyRound;
  static const IconData signOut = LucideIcons.logOut;
  static const IconData chevronDown = LucideIcons.chevronDown;
  static const IconData chevronUp = LucideIcons.chevronUp;
  static const IconData eye = LucideIcons.eye;
  static const IconData eyeOff = LucideIcons.eyeOff;
  static const IconData branch = LucideIcons.building2;
  static const IconData pc = LucideIcons.monitor;
  static const IconData hint = LucideIcons.circleQuestionMark;
  static const IconData emptyPatients = LucideIcons.userRoundPlus;
  static const IconData comingSoon = LucideIcons.hammer;
  static const IconData filter = LucideIcons.listFilter;
  static const IconData sort = LucideIcons.arrowDownUp;
  static const IconData savedView = LucideIcons.bookmark;
  static const IconData speaker = LucideIcons.volume2;
  static const IconData play = LucideIcons.play;
  static const IconData stop = LucideIcons.square;
  static const IconData download = LucideIcons.download;
  static const IconData fileImport = LucideIcons.fileUp;
  static const IconData retry = LucideIcons.rotateCw;
  static const IconData camera = LucideIcons.camera;
  static const IconData image = LucideIcons.image;
  static const IconData testTools = LucideIcons.flaskConical;
  static const IconData speech = LucideIcons.speech;

  // Inbox (specs/016).
  static const IconData hot = LucideIcons.flame;
  static const IconData warm = LucideIcons.thermometer;
  static const IconData cold = LucideIcons.snowflake;
  static const IconData notInterested = LucideIcons.ban;
  static const IconData unreachable = LucideIcons.wifiOff;
  static const IconData timer = LucideIcons.timer;
  static const IconData tick = LucideIcons.check;
  static const IconData doubleTick = LucideIcons.checkCheck;
  static const IconData byHand = LucideIcons.hand;
  static const IconData unknownNumber = LucideIcons.hash;
  static const IconData tag = LucideIcons.tag;
  static const IconData temporary = LucideIcons.hourglass;
  static const IconData details = LucideIcons.panelRight;
  static const IconData voice = LucideIcons.mic;
  static const IconData video = LucideIcons.video;
  static const IconData file = LucideIcons.file;
  static const IconData location = LucideIcons.mapPin;
  static const IconData sticker = LucideIcons.sticker;
  static const IconData contactCard = LucideIcons.contact;
  static const IconData send = LucideIcons.send;

  static const IconData _back = LucideIcons.arrowLeft;
  static const IconData _next = LucideIcons.arrowRight;
  static const IconData _chevronStart = LucideIcons.chevronLeft;
  static const IconData _chevronEnd = LucideIcons.chevronRight;

  /// Icons that imply direction mirror in right-to-left.
  static IconData back(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? _next : _back;

  static IconData next(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? _back : _next;

  static IconData chevronStart(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? _chevronEnd : _chevronStart;

  static IconData chevronEnd(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl ? _chevronStart : _chevronEnd;

  // Automation (specs/017): step kinds, template states, the coach.
  static const IconData automation = LucideIcons.zap;
  static const IconData stepMessage = LucideIcons.messageSquare;
  static const IconData stepWait = LucideIcons.hourglass;
  static const IconData stepBranch = LucideIcons.gitBranch;
  static const IconData stepStage = LucideIcons.route;
  static const IconData stepTask = LucideIcons.phoneCall;
  static const IconData stepNotify = LucideIcons.bellRing;
  static const IconData stepSplit = LucideIcons.split;
  static const IconData stepGoto = LucideIcons.cornerDownRight;
  static const IconData stepEnd = LucideIcons.flag;
  static const IconData stepStart = LucideIcons.circleDot;
  static const IconData coach = LucideIcons.graduationCap;
  static const IconData suggestion = LucideIcons.sparkles;
  static const IconData draft = LucideIcons.squarePen;
  static const IconData submitted = LucideIcons.hourglass;
  static const IconData paused = LucideIcons.pause;
  static const IconData disabled = LucideIcons.ban;
  static const IconData archived = LucideIcons.archive;
  static const IconData moveUp = LucideIcons.arrowUp;
  static const IconData moveDown = LucideIcons.arrowDown;

  // Ad spend and the ad-to-cash report (specs/018): value marks.
  static const IconData mayChange = LucideIcons.refreshCw;
  static const IconData stillCounting = LucideIcons.hourglass;
  static const IconData sampleData = LucideIcons.flaskConical;
  static const IconData removedAtMeta = LucideIcons.archiveX;
  static const IconData rate = LucideIcons.arrowLeftRight;
}
