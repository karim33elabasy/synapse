/// Desktop and phones: a file waiting to go up is kept on the device and sent on the next start, so closing the app
/// loses nothing and there is nothing to warn about.
abstract class LeaveGuard {
  static void set({required bool pending}) {}
}
