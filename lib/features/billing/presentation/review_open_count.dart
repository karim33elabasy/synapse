import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';

/// The rail badge of Settings (QA fix B, F31): how many "To review" entries are open on this PC, live.
class ReviewOpenCount extends ValueNotifier<int> {
  ReviewOpenCount(WatchReviewFlagsUsecase watch) : super(0) {
    _sub = watch(params: const NoParams()).listen((Either<Failure, List<ReviewFlagEntity>> r) {
      r.fold((_) {}, (List<ReviewFlagEntity> v) {
        value = v.where((ReviewFlagEntity f) => f.isOpen).length;
      });
    });
  }

  late final StreamSubscription<Either<Failure, List<ReviewFlagEntity>>> _sub;

  @override
  void dispose() {
    unawaited(_sub.cancel());
    super.dispose();
  }
}
