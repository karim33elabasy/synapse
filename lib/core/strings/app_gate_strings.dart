/// Keys for the version gate, the offline lease and in-app updates (`app_gate.*`, migration
/// 20270512010000_app_version_gate).
abstract class AppGateStrings {
  static const String versionTitle = 'app_gate.lock.version.title';
  static const String versionBody = 'app_gate.lock.version.body';
  static const String versionCurrent = 'app_gate.lock.version.current';
  static const String versionRequired = 'app_gate.lock.version.required';
  static const String offlineTitle = 'app_gate.lock.offline.title';
  static const String offlineBody = 'app_gate.lock.offline.body';
  static const String clockTitle = 'app_gate.lock.clock.title';
  static const String clockBody = 'app_gate.lock.clock.body';
  static const String noLeaseBody = 'app_gate.lock.no_lease.body';
  static const String updateNow = 'app_gate.action.update_now';
  static const String downloadSite = 'app_gate.action.download_site';
  static const String tryAgain = 'app_gate.action.try_again';
  static const String tryConnect = 'app_gate.action.try_connect';
  static const String update = 'app_gate.action.update';
  static const String later = 'app_gate.action.later';
  static const String pendingVersion = 'app_gate.pending.version';
  static const String pendingOffline = 'app_gate.pending.offline';
  static const String pendingNone = 'app_gate.pending.none';
  static const String checking = 'app_gate.check.checking';
  static const String checkFailed = 'app_gate.check.failed';
  static const String supportTitle = 'app_gate.support.title';
  static const String supportCall = 'app_gate.support.call';
  static const String supportWhatsapp = 'app_gate.support.whatsapp';
  static const String supportEmail = 'app_gate.support.email';
  static const String noticeUpdate = 'app_gate.notice.update';
  static const String noticeOffline = 'app_gate.notice.offline';
  static const String noticeRed = 'app_gate.notice.red';
  static const String noticeUpcoming = 'app_gate.notice.upcoming';
  static const String updateDownloading = 'app_gate.update.downloading';
  static const String updateVerifying = 'app_gate.update.verifying';
  static const String updateStarting = 'app_gate.update.starting';
  static const String updateFailed = 'app_gate.update.failed';
  static const String updateMismatch = 'app_gate.update.mismatch';
  static const String updateOpened = 'app_gate.update.opened';
  static const String leaseRefused = 'app_gate.errors.lease';
  static const String installTitle = 'app_gate.lock.install.title';
  static const String installBody = 'app_gate.lock.install.body';
  static const String openStore = 'app_gate.action.open_store';
  static const String pendingInstall = 'app_gate.pending.install';
}
