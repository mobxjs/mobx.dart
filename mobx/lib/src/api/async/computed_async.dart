part of '../async.dart';

/// A reactive async derivation that tracks observables read synchronously in
/// [fn] (before its first `await`), executes the resulting [Future], and
/// exposes reactive [value], [status], [error], and [future] properties.
///
/// Key behaviors:
/// - **Lazy & auto-suspending**: By default (`keepAlive: false`), computation
///   starts only when observed by a reaction/computed and automatically disposes
///   its internal reaction when all observers go away.
/// - **Stale-result cancellation**: If tracked observables change while a
///   previous [Future] is still in flight, the stale completion/error is
///   silently discarded so out-of-order responses never overwrite newer state.
/// - **Previous-value retention**: When [keepPreviousValue] is `true` (default),
///   [value] keeps the last fulfilled value while a new request is pending.
/// - **Optional [debounce]**: Debounces re-evaluations by the given number of
///   milliseconds (e.g. for reactive search queries).
///
/// ```dart
/// final query = Observable('');
/// final results = ComputedAsync<List<String>>(
///   () {
///     final q = query.value;
///     return api.search(q);
///   },
///   initialValue: const [],
///   debounce: 300,
/// );
/// ```
class ComputedAsync<T> implements ObservableValue<T?> {
  ComputedAsync(
    Future<T> Function() fn, {
    T? initialValue,
    bool keepPreviousValue = true,
    bool keepAlive = false,
    int? debounce,
    String? name,
    ReactiveContext? context,
    void Function(Object error, StackTrace stackTrace)? onError,
  }) : _fn = fn,
       _context = context ?? mainContext,
       _initialValue = initialValue,
       _value = initialValue,
       _keepPreviousValue = keepPreviousValue,
       _keepAlive = keepAlive,
       _debounce = debounce,
       _onError = onError,
       _name = name ?? (context ?? mainContext).nameFor('ComputedAsync<$T>') {
    _atom = Atom(
      context: _context,
      name: _name,
      onObserved: _startTracking,
      onUnobserved: _stopTrackingIfNotKeepAlive,
    );
    if (_keepAlive) {
      _startTracking();
    }
  }

  final Future<T> Function() _fn;
  final ReactiveContext _context;
  final T? _initialValue;
  final bool _keepPreviousValue;
  final bool _keepAlive;
  final int? _debounce;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final String _name;

  late final Atom _atom;
  ReactionDisposer? _reactionDisposer;
  bool _isDisposed = false;
  int _generation = 0;

  T? _value;
  FutureStatus _status = FutureStatus.pending;
  Object? _error;
  StackTrace? _stackTrace;
  ObservableFuture<T>? _future;

  String get name => _name;
  bool get isDisposed => _isDisposed;

  /// The current value: the last fulfilled result, or [initialValue] before the
  /// first completion (or while pending if [keepPreviousValue] is `false`).
  @override
  T? get value {
    _observe();
    return _value;
  }

  /// The current [FutureStatus] (`pending`, `fulfilled`, or `rejected`).
  FutureStatus get status {
    _observe();
    return _status;
  }

  /// Whether an async evaluation is currently in progress.
  bool get isPending => status == FutureStatus.pending;

  /// Whether the latest evaluation completed successfully.
  bool get isFulfilled => status == FutureStatus.fulfilled;

  /// Whether the latest evaluation failed with an error.
  bool get isRejected => status == FutureStatus.rejected;

  /// The error from the latest evaluation if [isRejected], otherwise `null`.
  Object? get error {
    _observe();
    return _error;
  }

  /// The stack trace associated with [error], if available.
  StackTrace? get stackTrace {
    _observe();
    return _stackTrace;
  }

  /// The current [ObservableFuture] representing the latest evaluation, or
  /// `null` if not yet evaluated.
  ObservableFuture<T>? get future {
    _observe();
    return _future;
  }

  void _observe() {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    if (_reactionDisposer == null && !_isDisposed && !_context.isComputingDerivation()) {
      // Untracked read triggers a one-shot evaluation if not already started.
      if (_future == null) {
        _evaluate();
      }
    }
  }

  void _startTracking() {
    if (_isDisposed || _reactionDisposer != null) return;
    var isInitialRun = true;
    _reactionDisposer = createAutorun(
      _context,
      (_) {
        final notifyPending = !isInitialRun;
        isInitialRun = false;
        _evaluate(notifyOnPending: notifyPending);
      },
      name: '$_name-reaction',
      debounce: _debounce,
    );
  }

  void _stopTrackingIfNotKeepAlive() {
    if (_keepAlive) return;
    _reactionDisposer?.call();
    _reactionDisposer = null;
    // Invalidate any in-flight request so it won't mutate state while suspended.
    _generation++;
  }

  /// Forces a fresh evaluation immediately, discarding any in-flight request
  /// and cancelling any pending debounce timer.
  Future<T> refresh() {
    if (_isDisposed) {
      throw MobXException('Cannot refresh a disposed ComputedAsync "$_name".');
    }
    _reactionDisposer?.cancelPending();
    return _evaluate();
  }

  Future<T> _evaluate({bool notifyOnPending = true}) {
    final gen = ++_generation;

    Future<T> nextFuture;
    try {
      nextFuture = _fn();
    } on Object catch (e, s) {
      _applyError(gen, e, s);
      return Future<T>.error(e, s);
    }

    final obsFuture = ObservableFuture<T>(nextFuture, context: _context);
    _context.conditionallyRunInAction(() {
      _future = obsFuture;
      _status = FutureStatus.pending;
      _error = null;
      _stackTrace = null;
      if (!_keepPreviousValue) {
        _value = _initialValue;
      }
      if (notifyOnPending) {
        _atom.reportChanged();
      }
    }, _atom);

    nextFuture.then(
      (result) {
        if (_isDisposed || _generation != gen) return;
        _context.conditionallyRunInAction(() {
          _value = result;
          _status = FutureStatus.fulfilled;
          _error = null;
          _stackTrace = null;
          _atom.reportChanged();
        }, _atom);
      },
      onError: (Object err, StackTrace st) {
        if (_isDisposed || _generation != gen) return;
        _applyError(gen, err, st);
      },
    );

    return nextFuture;
  }

  void _applyError(int gen, Object err, StackTrace st) {
    if (_isDisposed || _generation != gen) return;
    _context.conditionallyRunInAction(() {
      _status = FutureStatus.rejected;
      _error = err;
      _stackTrace = st;
      if (!_keepPreviousValue) {
        _value = _initialValue;
      }
      _atom.reportChanged();
    }, _atom);
    _onError?.call(err, st);
  }

  /// Permanently disposes this [ComputedAsync], cancelling any pending debounce
  /// timer and ignoring any in-flight future completions.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _generation++;
    _reactionDisposer?.call();
    _reactionDisposer = null;
  }
}

/// Convenience factory for creating a [ComputedAsync].
ComputedAsync<T> computedAsync<T>(
  Future<T> Function() fn, {
  T? initialValue,
  bool keepPreviousValue = true,
  bool keepAlive = false,
  int? debounce,
  String? name,
  ReactiveContext? context,
  void Function(Object error, StackTrace stackTrace)? onError,
}) => ComputedAsync<T>(
  fn,
  initialValue: initialValue,
  keepPreviousValue: keepPreviousValue,
  keepAlive: keepAlive,
  debounce: debounce,
  name: name,
  context: context,
  onError: onError,
);
