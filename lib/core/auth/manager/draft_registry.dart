import 'package:flutter/foundation.dart';

/// One open form that may hold typed text the person has not saved.
class DraftHandle {
  const DraftHandle({required this.hasContent, required this.discard});

  /// True when something was typed that would be lost.
  final bool Function() hasContent;

  /// Closes the form without saving (used when somebody else takes over the PC).
  final VoidCallback discard;
}

/// Forms register here while they are open, so "Switch user" can ask once whether to discard
/// what was typed, and nothing typed by one person is ever saved under the next person's name
/// (FR-012).
class DraftRegistry {
  final List<DraftHandle> _handles = <DraftHandle>[];

  void add(DraftHandle handle) {
    if (!_handles.contains(handle)) {
      _handles.add(handle);
    }
  }

  void remove(DraftHandle handle) => _handles.remove(handle);

  /// True when any open form holds typed text.
  bool get hasDrafts => _handles.any((DraftHandle h) => h.hasContent());

  /// Closes every open form without saving.
  void discardAll() {
    for (final DraftHandle h in List<DraftHandle>.of(_handles)) {
      h.discard();
    }
    _handles.clear();
  }
}
