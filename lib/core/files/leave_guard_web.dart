import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// The web build keeps a file waiting to go up in memory only (specs/031 W-09): closing or reloading the tab would
/// lose it, so the browser asks "Leave site?" while anything is still waiting.
abstract class LeaveGuard {
  static JSFunction? _handler;

  static void set({required bool pending}) {
    if (pending && _handler == null) {
      _handler = ((web.Event e) {
        e.preventDefault();
        // Older browsers show the prompt only when a value is returned.
        (e as web.BeforeUnloadEvent).returnValue = 'pending';
      }).toJS;
      web.window.addEventListener('beforeunload', _handler);
    } else if (!pending && _handler != null) {
      web.window.removeEventListener('beforeunload', _handler);
      _handler = null;
    }
  }
}
