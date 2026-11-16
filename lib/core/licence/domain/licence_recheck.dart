import 'dart:async';

/// A nudge to work the licence out again now: a PC unlock, a member switch, a server contact.
class LicenceRecheck {
  final StreamController<Object?> _controller = StreamController<Object?>.broadcast();

  Stream<Object?> get stream => _controller.stream;

  void trigger() {
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  Future<void> dispose() => _controller.close();
}
