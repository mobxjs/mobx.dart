part of '../core.dart';

class Computed<T> extends Atom implements Derivation, ObservableValue<T> {
  /// Creates a computed value with an optional [name].
  ///
  /// The passed in function: [fn], is used to give back the computed value.
  /// Computed values can depend on other observables and computed values!
  /// This makes them both an *observable* and an *observer*.
  /// Computed values are also referred to as _derived-values_ because they inherently _derive_ their
  /// value from other observables. Don't underestimate the power of the **computed**.
  /// They are possibly the most powerful observables in your application.
  ///
  /// A computed's value is read with the `value` property.
  ///
  /// It is possible to override equality comparison (when deciding whether to notify observers)
  /// by providing an [equals] comparator.
  ///
  /// [keepAlive]
  /// This avoids suspending computed values when they are not being observed by anything.
  /// Can potentially create memory leaks; call [dispose] when done.
  ///
  /// [requiresReaction]
  /// When true, reading this computed value outside a reactive context (while
  /// unobserved and not [keepAlive]) throws a [MobXException] instead of
  /// performing an uncached recomputation. Overrides [ReactiveConfig.requiresReaction].
  ///
  /// [onDispose]
  /// Optional cleanup callback invoked with the previous value whenever this
  /// computed produces a new value, suspends after losing all observers, or is
  /// explicitly disposed via [dispose]. Useful for releasing heavyweight derived
  /// resources (e.g. images, controllers, subscriptions).
  ///
  /// ```
  /// var x = Observable(10);
  /// var y = Observable(10);
  /// var total = Computed((){
  ///   return x.value + y.value;
  /// });
  ///
  /// x.value = 100; // recomputes total
  /// y.value = 100; // recomputes total again
  ///
  /// print('total = ${total.value}'); // prints "total = 200"
  /// ```
  ///
  /// A computed value is _cached_ and it recomputes only when the dependent observables actually
  /// change. This makes them fast and you are free to use them throughout your application. Internally
  /// MobX uses a 2-phase change propagation that ensures no unnecessary computations are performed.
  factory Computed(
    T Function() fn, {
    String? name,
    ReactiveContext? context,
    EqualityComparer<T>? equals,
    bool? keepAlive,
    bool? requiresReaction,
    void Function(T value)? onDispose,
  }) => Computed._(
    context ?? mainContext,
    fn,
    name: name,
    equals: equals,
    keepAlive: keepAlive,
    requiresReaction: requiresReaction,
    onDispose: onDispose,
  );

  Computed._(
    super.context,
    this._fn, {
    super.name,
    this.equals,
    bool? keepAlive,
    bool? requiresReaction,
    void Function(T value)? onDispose,
  }) : _keepAlive = keepAlive ?? false,
       _requiresReaction = requiresReaction,
       _onDispose = onDispose,
       super._();

  @override
  String get _namePrefix => 'Computed';

  final EqualityComparer<T>? equals;

  final bool _keepAlive;
  final bool? _requiresReaction;
  final void Function(T value)? _onDispose;

  @override
  MobXCaughtException? _errorValue;

  @override
  MobXCaughtException? get errorValue => _errorValue;

  @override
  // ignore: prefer_final_fields
  List<Atom> _observables = const [];

  @override
  List<Atom>? _newObservables;

  @override
  int _trackingId = 0;

  @override
  int _trackingIndex = 0;

  T Function() _fn;

  @override
  // ignore: prefer_final_fields
  DerivationState _dependenciesState = DerivationState.notTracking;

  T? _value;
  bool _hasValue = false;

  bool _isComputing = false;

  void _disposeCurrentValue() {
    if (_hasValue) {
      final oldValue = _value as T;
      _value = null;
      _hasValue = false;
      final disposer = _onDispose;
      if (disposer != null) {
        _context.untracked(() => disposer(oldValue));
      }
    }
  }

  /// Explicitly clears tracked dependencies and invokes [onDispose] (if set)
  /// for the cached value. Useful for cleaning up `keepAlive: true` computeds.
  void dispose() {
    _context
      ..startBatch()
      ..clearObservables(this)
      ..endBatch();
    _disposeCurrentValue();
  }

  @override
  T get value {
    if (_isComputing) {
      throw MobXCyclicReactionException(
        'Cycle detected in computation $name: $_fn',
      );
    }

    final inBatch = _context.isWithinBatch;
    if (!inBatch && !hasObservers && !_keepAlive) {
      return _readUntracked();
    }

    reportObserved();
    if (_dependenciesState != DerivationState.upToDate) {
      if (inBatch || _context.isWithinBatch) {
        if (_context._shouldCompute(this) && _trackAndCompute()) {
          _context._propagateChangeConfirmed(this);
        }
      } else {
        return _retrackInBatch();
      }
    }

    final error = _errorValue;
    if (error != null) {
      Error.throwWithStackTrace(error, error._stackTrace);
    }

    return _value as T;
  }

  T _readUntracked() {
    final requiresRxn = _requiresReaction ?? _context.config.requiresReaction;
    if (requiresRxn && !_context.isComputingDerivation()) {
      throw MobXException(
        'Computed value "$name" cannot be read outside a reactive context when requiresReaction is true.',
      );
    }
    if (_dependenciesState != DerivationState.upToDate &&
        _context._shouldCompute(this)) {
      T? result;
      MobXCaughtException? error;
      _context.startBatch();
      try {
        result = computeValue(track: false);
        _value = result;
        error = _errorValue;
      } finally {
        _context.endBatch();
      }
      if (error != null) {
        Error.throwWithStackTrace(error, error._stackTrace);
      }
      return result as T;
    }
    final error = _errorValue;
    if (error != null) {
      Error.throwWithStackTrace(error, error._stackTrace);
    }
    return _value as T;
  }

  T _retrackInBatch() {
    // Track inside a batch, as reactions do. Outside one, the computeds
    // read here would take the untracked path above and never become
    // dependencies, and those dropped by this run would stay pending
    // unobservation until a later batch suspends them, possibly in the
    // middle of their own untracked read.
    T? result;
    MobXCaughtException? error;
    _context.startBatch();
    try {
      if (_context._shouldCompute(this) && _trackAndCompute()) {
        _context._propagateChangeConfirmed(this);
      }
      result = _value;
      error = _errorValue;
    } finally {
      _context.endBatch();
    }
    if (error != null) {
      Error.throwWithStackTrace(error, error._stackTrace);
    }
    return result as T;
  }

  T? computeValue({required bool track}) {
    _isComputing = true;
    _context.pushComputation();

    try {
      if (track) {
        return _context.trackDerivation(this, _fn);
      } else if (_context.config.disableErrorBoundaries == true) {
        return _fn();
      } else {
        try {
          final value = _fn();
          _errorValue = null;
          return value;
        } on Object catch (e, s) {
          _errorValue = MobXCaughtException(e, stackTrace: s);
          return null;
        }
      }
    } finally {
      _context.popComputation();
      _isComputing = false;
    }
  }

  @override
  void _suspend() {
    if (!_keepAlive) {
      _context.clearObservables(this);
      _disposeCurrentValue();
    }
  }

  @override
  void _onBecomeStale() {
    _context._propagatePossiblyChanged(this);
  }

  bool _trackAndCompute() {
    if (_context.isSpyEnabled) {
      _context.spyReport(ComputedValueSpyEvent(this, name: name));
    }

    final oldValue = _value;
    final wasSuspended = _dependenciesState == DerivationState.notTracking;
    final hadCaughtException = _context._hasCaughtException(this);

    final newValue = computeValue(track: true);

    final changedException =
        hadCaughtException != _context._hasCaughtException(this);
    bool changed;
    try {
      changed =
          wasSuspended || changedException || !_isEqual(oldValue, newValue);
    } on Object catch (error, stack) {
      if (_context.config.disableErrorBoundaries) {
        _dependenciesState = DerivationState.stale;
        rethrow;
      }
      _errorValue = MobXCaughtException(error, stackTrace: stack);
      return true;
    }

    if (changed) {
      final hadValue = _hasValue;
      final disposer = _onDispose;
      final hasException = _errorValue != null;
      if (hasException) {
        _value = null;
        _hasValue = false;
      } else {
        _value = newValue;
        _hasValue = true;
      }
      if (hadValue && disposer != null) {
        _context.untracked(() => disposer(oldValue as T));
      }
    }

    return changed;
  }

  bool _isEqual(T? x, T? y) => equals == null ? x == y : equals!(x, y);

  void Function() observe(
    void Function(ChangeNotification<T>) handler, {
    @Deprecated('fireImmediately has no effect anymore. It is on by default.')
    bool? fireImmediately,
  }) {
    T? prevValue;

    void notifyChange() {
      _context.untracked(() {
        handler(
          ChangeNotification(
            type: OperationType.update,
            object: this,
            oldValue: prevValue,
            newValue: value,
          ),
        );
      });
    }

    return autorun((_) {
      final newValue = value;

      notifyChange();

      prevValue = newValue;
    }, context: _context).call;
  }

  @override
  String toString() =>
      'Computed<$T>(name: $name, identity: ${identityHashCode(this)})';
}
