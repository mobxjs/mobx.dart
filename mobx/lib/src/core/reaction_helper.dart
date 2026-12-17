part of '../core.dart';

/// A callable class that is used to dispose a [reaction], [autorun] or [when]
///
/// ```
/// var dispose = autorun((){
///   // ...
/// });
///
/// dispose(); // dispose the autorun()
/// ```
///
/// In the above code, `dispose` is of type `ReactionDisposer`.
class ReactionDisposer {
  ReactionDisposer(this.reaction, {void Function()? onCancelPending})
    : _onCancelPending = onCancelPending;

  final Reaction reaction;
  final void Function()? _onCancelPending;

  /// Cancels any pending delayed, debounced, or scheduled execution without
  /// disposing the underlying [reaction]. Future observable changes will
  /// continue to trigger this reaction normally.
  void cancelPending() {
    _onCancelPending?.call();
  }

  /// Invoking it will dispose the underlying [reaction]
  void call() => reaction.dispose();
}

/// An internal helper function to create a [autorun]
ReactionDisposer createAutorun(
  ReactiveContext context,
  Function(Reaction) trackingFn, {
  String? name,
  int? delay,
  int? debounce,
  Timer Function(void Function())? scheduler,
  void Function(Object, Reaction)? onError,
}) {
  assert(
    debounce == null || (delay == null && scheduler == null),
    'Cannot specify debounce together with delay or scheduler.',
  );

  late ReactionImpl rxn;

  final rxnName = name ?? context.nameFor('Autorun');
  final runSync = scheduler == null && delay == null && debounce == null;
  var isScheduled = false;

  if (runSync) {
    // Use a sync-scheduler.
    rxn = ReactionImpl(
      context,
      () {
        rxn.track(() => trackingFn(rxn));
      },
      name: rxnName,
      onError: onError,
    );
  } else if (debounce != null) {
    var firstTime = true;
    rxn = ReactionImpl(
      context,
      () {
        if (firstTime) {
          firstTime = false;
          rxn.track(() => trackingFn(rxn));
          return;
        }
        rxn._timer?.cancel();
        rxn._timer = null;
        isScheduled = true;
        // Reset derivation state so subsequent invalidations within the
        // debounce window propagate and reset the timer.
        context._resetDerivationState(rxn);
        rxn._setTimer(
          Timer(ms * debounce, () {
            isScheduled = false;
            rxn._timer = null;
            if (!rxn.isDisposed) {
              rxn.track(() => trackingFn(rxn));
            }
          }),
        );
      },
      name: rxnName,
      onError: onError,
    );
  } else {
    // Use a scheduler or delayed scheduler.
    final schedulerFromOptions =
        scheduler ?? (delay != null ? createDelayedScheduler(delay) : null);

    rxn = ReactionImpl(
      context,
      () {
        if (!isScheduled) {
          isScheduled = true;

          rxn._timer?.cancel();
          rxn._timer = null;

          rxn._setTimer(
            schedulerFromOptions!(() {
              isScheduled = false;
              if (!rxn.isDisposed) {
                rxn.track(() => trackingFn(rxn));
              } else {
                rxn._timer?.cancel();
              }
            }),
          );
        }
      },
      name: rxnName,
      onError: onError,
    );
  }

  rxn.schedule();
  return ReactionDisposer(
    rxn,
    onCancelPending: () {
      rxn._timer?.cancel();
      rxn._timer = null;
      if (isScheduled) {
        isScheduled = false;
        if (!rxn.isDisposed) {
          context._resetDerivationState(rxn);
        }
      }
    },
  );
}

/// An internal helper function to create a [reaction]
ReactionDisposer createReaction<T>(
  ReactiveContext context,
  T Function(Reaction) fn,
  void Function(T) effect, {
  String? name,
  int? delay,
  int? debounce,
  bool? fireImmediately,
  EqualityComparer<T>? equals,
  Timer Function(void Function())? scheduler,
  void Function(Object, Reaction)? onError,
}) {
  assert(
    debounce == null || (delay == null && scheduler == null),
    'Cannot specify debounce together with delay or scheduler.',
  );

  late ReactionImpl rxn;

  final rxnName = name ?? context.nameFor('Reaction');

  void runEffect(T val) {
    if (context.isSpyEnabled) {
      final effectName = '$rxnName-effect';
      context.spyReport(ActionSpyEvent(name: effectName));
      final startTime = DateTime.now();
      final prevDerivation = context.startUntracked();
      context.startBatch();
      final prevAllowStateChanges = context.startAllowStateChanges(allow: true);
      try {
        effect(val);
      } finally {
        context.spyReport(
          EndedSpyEvent(
            type: 'action',
            name: effectName,
            duration: DateTime.now().difference(startTime),
          ),
        );
        context.endAllowStateChanges(allow: prevAllowStateChanges);
        try {
          context.endBatch();
        } finally {
          context.endUntracked(prevDerivation);
        }
      }
      return;
    }

    final prevDerivation = context.startUntracked();
    context.startBatch();
    final prevAllowStateChanges = context.startAllowStateChanges(allow: true);
    try {
      effect(val);
    } finally {
      context.endAllowStateChanges(allow: prevAllowStateChanges);
      try {
        context.endBatch();
      } finally {
        context.endUntracked(prevDerivation);
      }
    }
  }

  final runSync = scheduler == null && delay == null && debounce == null;
  final schedulerFromOptions =
      scheduler ?? (delay != null ? createDelayedScheduler(delay) : null);

  var firstTime = true;
  T? value;

  void reactionRunner() {
    if (rxn.isDisposed) {
      return;
    }

    var changed = false;

    rxn.track(() {
      final nextValue = fn(rxn);

      // Use the equality-comparator if provided
      final isEqual =
          equals != null ? equals(nextValue, value) : (nextValue == value);

      changed = firstTime || !isEqual;
      value = nextValue;
    });

    final canInvokeEffect =
        (firstTime && fireImmediately == true) || (!firstTime && changed);

    if (canInvokeEffect) {
      runEffect(value as T);
    }
    if (firstTime) {
      firstTime = false;
    }
  }

  var isScheduled = false;

  rxn = ReactionImpl(
    context,
    () {
      if (firstTime || runSync) {
        reactionRunner();
      } else if (debounce != null) {
        rxn._timer?.cancel();
        rxn._timer = null;
        isScheduled = true;
        // Reset derivation state so subsequent invalidations within the
        // debounce window propagate and reset the timer.
        context._resetDerivationState(rxn);
        rxn._setTimer(
          Timer(ms * debounce, () {
            isScheduled = false;
            rxn._timer = null;
            if (!rxn.isDisposed) {
              reactionRunner();
            }
          }),
        );
      } else if (!isScheduled) {
        isScheduled = true;

        rxn._timer?.cancel();
        rxn._timer = null;

        rxn._setTimer(
          schedulerFromOptions!(() {
            isScheduled = false;
            if (!rxn.isDisposed) {
              reactionRunner();
            } else {
              rxn._timer?.cancel();
            }
          }),
        );
      }
    },
    name: rxnName,
    onError: onError,
  );

  // ignore: cascade_invocations
  rxn.schedule();

  return ReactionDisposer(
    rxn,
    onCancelPending: () {
      rxn._timer?.cancel();
      rxn._timer = null;
      if (isScheduled) {
        isScheduled = false;
        if (!rxn.isDisposed) {
          context._resetDerivationState(rxn);
        }
      }
    },
  );
}

/// An internal helper function to create a [when]
ReactionDisposer createWhenReaction(
  ReactiveContext context,
  bool Function(Reaction) predicate,
  void Function() effect, {
  String? name,
  int? timeout,
  void Function(Object, Reaction)? onError,
}) {
  final rxnName = name ?? context.nameFor('When');
  final effectAction = Action(
    effect,
    name: '$rxnName-effect',
    context: context,
  );

  Timer? timer;
  late ReactionDisposer dispose;

  // Run a race with a timeout!
  if (timeout != null) {
    timer = Timer(ms * timeout, () {
      // Timed out before a disposal, effectively a Timeout-Error!
      if (!dispose.reaction.isDisposed) {
        dispose();

        final error = MobXException('WHEN_TIMEOUT');
        if (onError != null) {
          onError(error, dispose.reaction);
        } else {
          // TODO(pavanpodila): Should this be reported with onReactionError handler???
          throw error;
        }
      }
    });
  }

  try {
    dispose = createAutorun(
      context,
      (reaction) {
        if (predicate(reaction)) {
          reaction.dispose();
          timer?.cancel();
          timer = null;
          effectAction();
        }
      },
      name: rxnName,
      onError: onError,
    );
    if (timer != null) (dispose.reaction as ReactionImpl)._setTimer(timer!);
    return dispose;
  } catch (_) {
    timer?.cancel();
    rethrow;
  }
}

/// An internal helper function to create an [asyncWhen]
Future<void> createAsyncWhenReaction(
  ReactiveContext context,
  bool Function(Reaction) predicate, {
  String? name,
  int? timeout,
}) {
  final completer = Completer<void>();
  createWhenReaction(
    context,
    predicate,
    completer.complete,
    name: name,
    timeout: timeout,
    onError: (error, reaction) {
      reaction.dispose();
      completer.completeError(error);
    },
  );

  return completer.future;
}
