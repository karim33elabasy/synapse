import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

/// The one icon set (Lucide, weight 300: about a 1.5-px stroke at 20 px, specs/020 research R13). Screens use these names, never the package directly,
/// so the set can be changed in one place.
abstract class AppIcons {
  static const IconData today = LucideIcons300.house;
  static const IconData patients = LucideIcons300.users;
  static const IconData calendar = LucideIcons300.calendar;
  static const IconData clock = LucideIcons300.clock;
  static const IconData doctors = LucideIcons300.stethoscope;
  static const IconData chevronsUpDown = LucideIcons300.chevronsUpDown;
  static const IconData queue = LucideIcons300.listOrdered;
  static const IconData tasks = LucideIcons300.listChecks;
  static const IconData money = LucideIcons300.coins;
  static const IconData reports = LucideIcons300.chartColumn;
  static const IconData settings = LucideIcons300.settings;
  static const IconData gallery = LucideIcons300.paintbrush;

  static const IconData search = LucideIcons300.search;
  static const IconData bell = LucideIcons300.bell;
  static const IconData language = LucideIcons300.languages;
  static const IconData sun = LucideIcons300.sun;
  static const IconData moon = LucideIcons300.moon;
  static const IconData add = LucideIcons300.plus;
  static const IconData minus = LucideIcons300.minus;
  static const IconData wallet = LucideIcons300.wallet;

  /// Expenses (money paid out): the rail entry and the empty list.
  static const IconData receipt = LucideIcons300.receipt;
  static const IconData close = LucideIcons300.x;
  static const IconData megaphone = LucideIcons300.megaphone;

  /// Help and support (the Synapse team's contact details), an email, a website and any other link.
  static const IconData lifeBuoy = LucideIcons300.lifeBuoy;
  static const IconData mail = LucideIcons300.mail;
  static const IconData globe = LucideIcons300.globe;
  static const IconData link = LucideIcons300.link;
  static const IconData pin = LucideIcons300.pin;
  static const IconData pinOff = LucideIcons300.pinOff;
  static const IconData userX = LucideIcons300.userX;
  static const IconData check = LucideIcons300.check;
  static const IconData checkCircle = LucideIcons300.circleCheck;
  static const IconData warning = LucideIcons300.triangleAlert;
  static const IconData info = LucideIcons300.info;
  static const IconData error = LucideIcons300.circleAlert;
  static const IconData copy = LucideIcons300.copy;
  static const IconData more = LucideIcons300.ellipsisVertical;
  // Growth reports (specs/019): the change against the period before.
  static const IconData deltaUp = LucideIcons300.arrowUp;
  static const IconData deltaDown = LucideIcons300.arrowDown;
  static const IconData deltaSame = LucideIcons300.equal;
  static const IconData printer = LucideIcons300.printer;
  static const IconData edit = LucideIcons300.pencil;
  static const IconData dragHandle = LucideIcons300.gripVertical;
  static const IconData saved = LucideIcons300.hardDrive;
  static const IconData syncUpToDate = LucideIcons300.cloudCheck;
  static const IconData syncOffline = LucideIcons300.cloudOff;
  static const IconData syncWaiting = LucideIcons300.cloudUpload;
  static const IconData syncAttention = LucideIcons300.triangleAlert;
  static const IconData user = LucideIcons300.user;
  static const IconData family = LucideIcons300.usersRound;
  static const IconData phone = LucideIcons300.phone;
  static const IconData chat = LucideIcons300.messageCircle;
  static const IconData history = LucideIcons300.history;

  /// "Undo last step" on a queue ticket (the arrow mirrors in RTL).
  static const IconData undo = LucideIcons300.undo2Dir;
  static const IconData lock = LucideIcons300.lockKeyhole;
  static const IconData privacy = LucideIcons300.shieldCheck;
  static const IconData pulse = LucideIcons300.activity;
  static const IconData backspace = LucideIcons300.delete;
  static const IconData userSwitch = LucideIcons300.userRoundCog;
  static const IconData myPanel = LucideIcons300.circleUserRound;
  static const IconData password = LucideIcons300.keyRound;
  static const IconData signOut = LucideIcons300.logOut;
  static const IconData chevronDown = LucideIcons300.chevronDown;
  static const IconData chevronUp = LucideIcons300.chevronUp;
  static const IconData eye = LucideIcons300.eye;
  static const IconData eyeOff = LucideIcons300.eyeOff;
  static const IconData branch = LucideIcons300.building2;
  static const IconData pc = LucideIcons300.monitor;
  static const IconData hint = LucideIcons300.circleQuestionMark;
  static const IconData emptyPatients = LucideIcons300.userRoundPlus;
  static const IconData comingSoon = LucideIcons300.hammer;
  static const IconData filter = LucideIcons300.listFilter;
  static const IconData sort = LucideIcons300.arrowDownUp;
  static const IconData savedView = LucideIcons300.bookmark;
  static const IconData speaker = LucideIcons300.volume2;
  static const IconData play = LucideIcons300.play;
  static const IconData stop = LucideIcons300.square;
  static const IconData download = LucideIcons300.download;
  static const IconData fileImport = LucideIcons300.fileUp;
  static const IconData retry = LucideIcons300.rotateCw;
  static const IconData reload = LucideIcons300.rotateCw;
  static const IconData openExternal = LucideIcons300.externalLink;
  static const IconData deviceDesktop = LucideIcons300.monitor;
  static const IconData deviceTablet = LucideIcons300.tablet;
  static const IconData devicePhone = LucideIcons300.smartphone;
  static const IconData dismiss = LucideIcons300.trash2;
  static const IconData camera = LucideIcons300.camera;
  static const IconData image = LucideIcons300.image;
  static const IconData testTools = LucideIcons300.flaskConical;
  static const IconData speech = LucideIcons300.speech;

  // Inbox (specs/016).
  static const IconData hot = LucideIcons300.flame;
  static const IconData warm = LucideIcons300.thermometer;
  static const IconData cold = LucideIcons300.snowflake;
  static const IconData notInterested = LucideIcons300.ban;
  static const IconData unreachable = LucideIcons300.wifiOff;
  static const IconData timer = LucideIcons300.timer;
  static const IconData tick = LucideIcons300.check;
  static const IconData doubleTick = LucideIcons300.checkCheck;
  static const IconData byHand = LucideIcons300.hand;
  static const IconData unknownNumber = LucideIcons300.hash;
  static const IconData tag = LucideIcons300.tag;
  static const IconData temporary = LucideIcons300.hourglass;
  static const IconData details = LucideIcons300.panelRight;
  static const IconData voice = LucideIcons300.mic;
  static const IconData video = LucideIcons300.video;
  static const IconData file = LucideIcons300.file;
  static const IconData location = LucideIcons300.mapPin;
  static const IconData sticker = LucideIcons300.sticker;
  static const IconData contactCard = LucideIcons300.contact;
  static const IconData send = LucideIcons300.send;

  static const IconData _back = LucideIcons300.arrowLeft;
  static const IconData _next = LucideIcons300.arrowRight;
  static const IconData _chevronStart = LucideIcons300.chevronLeft;
  static const IconData _chevronEnd = LucideIcons300.chevronRight;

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
  static const IconData automation = LucideIcons300.zap;
  static const IconData stepMessage = LucideIcons300.messageSquare;
  static const IconData stepWait = LucideIcons300.hourglass;
  static const IconData stepBranch = LucideIcons300.gitBranch;
  static const IconData stepStage = LucideIcons300.route;
  static const IconData stepTask = LucideIcons300.phoneCall;
  static const IconData stepNotify = LucideIcons300.bellRing;
  static const IconData stepSplit = LucideIcons300.split;
  static const IconData stepGoto = LucideIcons300.cornerDownRight;
  static const IconData stepEnd = LucideIcons300.flag;
  static const IconData stepStart = LucideIcons300.circleDot;
  static const IconData coach = LucideIcons300.graduationCap;
  static const IconData suggestion = LucideIcons300.sparkles;
  static const IconData draft = LucideIcons300.squarePen;
  static const IconData submitted = LucideIcons300.hourglass;
  static const IconData paused = LucideIcons300.pause;
  static const IconData disabled = LucideIcons300.ban;
  static const IconData archived = LucideIcons300.archive;
  static const IconData moveUp = LucideIcons300.arrowUp;
  static const IconData moveDown = LucideIcons300.arrowDown;

  // Ad spend and the ad-to-cash report (specs/018): value marks.
  static const IconData mayChange = LucideIcons300.refreshCw;
  static const IconData stillCounting = LucideIcons300.hourglass;
  static const IconData sampleData = LucideIcons300.flaskConical;
  static const IconData removedAtMeta = LucideIcons300.archiveX;
  static const IconData rate = LucideIcons300.arrowLeftRight;
}
