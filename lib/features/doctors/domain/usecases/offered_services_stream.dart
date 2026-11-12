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
    onCancel: () async {
      for (final StreamSubscription<dynamic> s in subs) {
        await s.cancel();
      }
    },
  );
  return out.stream;
}
