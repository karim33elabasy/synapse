import 'dart:async';

/// Combines the latest value of three streams: emits when each has produced one, then again on any
/// change. Used by the doctor's offered services (doctor, services, exceptions).
Stream<R> combineLatest3<A, B, C, R>(
  Stream<A> a,
  Stream<B> b,
  Stream<C> c,
  R Function(A a, B b, C c) combine,
) {
  late StreamController<R> out;
  A? va;
  B? vb;
  C? vc;
  bool ha = false;
  bool hb = false;
  bool hc = false;
  final List<StreamSubscription<dynamic>> subs = <StreamSubscription<dynamic>>[];

  void emit() {
    if (ha && hb && hc && !out.isClosed) {
      out.add(combine(va as A, vb as B, vc as C));
    }
  }

  out = StreamController<R>(
    onListen: () {
      subs
        ..add(
          a.listen((A v) {
            va = v;
            ha = true;
            emit();
          }, onError: out.addError),
        )
        ..add(
          b.listen((B v) {
            vb = v;
            hb = true;
            emit();
          }, onError: out.addError),
        )
        ..add(
          c.listen((C v) {
            vc = v;
            hc = true;
            emit();
          }, onError: out.addError),
        );
    },
    // Cancelled without waiting, so an inner timer (the minute ticker) stops at once.
    onCancel: () {
      for (final StreamSubscription<dynamic> s in subs) {
        s.cancel();
      }
    },
  );
  return out.stream;
}

/// Two-stream version of [combineLatest3].
Stream<R> combineLatest2<A, B, R>(Stream<A> a, Stream<B> b, R Function(A a, B b) combine) {
  return combineLatest3<A, B, bool, R>(
    a,
    b,
    Stream<bool>.value(true),
    (A x, B y, bool _) => combine(x, y),
  );
}

/// Four-stream version (the doctor profile watches the doctor, the offered services, the clinic's services
/// and the currency).
Stream<R> combineLatest4<A, B, C, D, R>(
  Stream<A> a,
  Stream<B> b,
  Stream<C> c,
  Stream<D> d,
  R Function(A a, B b, C c, D d) combine,
) {
  return combineLatest2<(A, B), (C, D), R>(
    combineLatest2<A, B, (A, B)>(a, b, (A x, B y) => (x, y)),
    combineLatest2<C, D, (C, D)>(c, d, (C x, D y) => (x, y)),
    (ab, cd) => combine(ab.$1, ab.$2, cd.$1, cd.$2),
  );
}

/// Follows the stream built from the latest value of [source], dropping the previous one (like
/// `switchMap`). Unlike `asyncExpand`, a new outer value is never blocked by an inner stream that
/// does not end.
Stream<R> switchLatest<A, R>(Stream<A> source, Stream<R> Function(A value) inner) {
  late StreamController<R> out;
  StreamSubscription<A>? outer;
  StreamSubscription<R>? current;
  out = StreamController<R>(
    onListen: () {
      outer = source.listen((A v) {
        unawaited(current?.cancel());
        current = inner(v).listen(out.add, onError: out.addError);
      }, onError: out.addError);
    },
    onCancel: () async {
      await Future.wait(<Future<void>>[?outer?.cancel(), ?current?.cancel()]);
    },
  );
  return out.stream;
}
