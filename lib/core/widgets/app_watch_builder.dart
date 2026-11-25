import 'dart:async';

import 'package:flutter/widgets.dart';

/// Builds from a live query (a PowerSync/drift watch, a use case's `Stream`) and owns its
/// subscription: [watch] is called when this widget is mounted, and again only when [watchKey]
/// changes, so every mounted element listens to a stream of its own.
///
/// Use it instead of a `StreamBuilder` fed from a field: the watch streams of this app are
/// single-subscription, and a `StreamBuilder` that is mounted again (an ancestor changing shape,
/// an error replaced by the real widget, a `GlobalKey` move) while the field or the widget
/// instance survives listens to the same stream twice and throws "Stream has already been
/// listened to".
///
/// [watch] is a closure and changes on every build, so a new [watch] alone never subscribes
/// again: put what the query depends on (a contact id, a day) in [watchKey]. On a new subscription
/// the last data stays on screen, in [ConnectionState.waiting], until the new stream speaks.
/// Errors arrive in the snapshot, as with a `StreamBuilder`.
class AppWatchBuilder<T> extends StatefulWidget {
  const AppWatchBuilder({
    required this.watch,
    required this.builder,
    this.watchKey,
    this.initialData,
    super.key,
  });

  /// Opens the stream. Called once per mount, and again when [watchKey] changes.
  final Stream<T> Function() watch;

  /// What the stream depends on; a different value (by `==`) cancels it and calls [watch] again.
  final Object? watchKey;

  /// The data shown before the stream's first event.
  final T? initialData;

  /// Builds from the latest snapshot.
  final AsyncWidgetBuilder<T> builder;

  @override
  State<AppWatchBuilder<T>> createState() => _AppWatchBuilderState<T>();
}

class _AppWatchBuilderState<T> extends State<AppWatchBuilder<T>> {
  StreamSubscription<T>? _sub;
  late AsyncSnapshot<T> _snap;

  @override
  void initState() {
    super.initState();
    _snap = widget.initialData == null
        ? AsyncSnapshot<T>.nothing()
        : AsyncSnapshot<T>.withData(ConnectionState.none, widget.initialData as T);
    _subscribe();
  }

  @override
  void didUpdateWidget(AppWatchBuilder<T> old) {
    super.didUpdateWidget(old);
    if (old.watchKey != widget.watchKey) {
      _unsubscribe();
      _subscribe();
    }
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  void _subscribe() {
    _sub = widget.watch().listen(
      (T data) => setState(() => _snap = AsyncSnapshot<T>.withData(ConnectionState.active, data)),
      onError: (Object error, StackTrace stack) =>
          setState(() => _snap = AsyncSnapshot<T>.withError(ConnectionState.active, error, stack)),
      onDone: () => setState(() => _snap = _snap.inState(ConnectionState.done)),
    );
    _snap = _snap.inState(ConnectionState.waiting);
  }

  void _unsubscribe() {
    unawaited(_sub?.cancel());
    _sub = null;
    _snap = _snap.inState(ConnectionState.none);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _snap);
}
