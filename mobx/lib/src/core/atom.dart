part of '../core.dart';

enum _ListenerKind { onBecomeObserved, onBecomeUnobserved }

class Atom with DebugCreationStack {
  /// Creates a simple Atom for tracking its usage in a reactive context. This is useful when
  /// you don't need the value but instead a way of knowing when it becomes active and inactive
  /// in a reaction.
  ///
  /// Use the [onObserved] and [onUnobserved] handlers to know when the atom is active and inactive
  /// respectively. Use a debug [name] to identify easily.
  factory Atom({
    String? name,
    Function()? onObserved,
    Function()? onUnobserved,
    ReactiveContext? context,
  }) => Atom._(
    context ?? mainContext,
    name: name,
    onObserved: onObserved,
    onUnobserved: onUnobserved,
  );

  Atom._(
    this._context, {
    String? name,
    Function()? onObserved,
    Function()? onUnobserved,
  }) : _name = name {
    if (_name == null &&
        !identical(_context, mainContext) &&
        _context.runtimeType != ReactiveContext) {
      _name = _context.nameFor(_namePrefix);
    }

    if (onObserved != null) {
      onBecomeObserved(onObserved);
    }

    if (onUnobserved != null) {
      onBecomeUnobserved(onUnobserved);
    }
  }

  final ReactiveContext _context;
  ReactiveContext get context => _context;

  String? _name;
  String get _namePrefix => 'Atom';
  String get name => _name ??= _context.nameFor(_namePrefix);

  // ignore: prefer_final_fields
  bool _isPendingUnobservation = false;

  DerivationState _lowestObserverState = DerivationState.notTracking;

  bool get isBeingObserved => _isBeingObserved;

  // ignore: prefer_final_fields
  bool _isBeingObserved = false;

  // Monomorphic typed fields avoid polymorphic type checks on hot propagation
  // paths: 1 observer uses `_singleObserver` with zero collection allocation;
  // 2..16 observers use a flat FIFO list; >16 adds an identity index map for
  // O(1) swap-remove while keeping zero-allocation indexed iteration.
  Derivation? _singleObserver;
  List<Derivation>? _observersList;
  HashMap<Derivation, int>? _observerIndices;

  // Nested tracking may overwrite this hint; binding still deduplicates reads
  // when the stable dependency order diverges.
  int _lastAccessedBy = 0;

  bool get hasObservers => _singleObserver != null || _observersList != null;

  Map<_ListenerKind, Set<void Function()>>? _observationListeners;

  void reportObserved() {
    _context.reportObserved(this);
  }

  void reportChanged() {
    if (_singleObserver == null &&
        _observersList == null &&
        (identical(_context, mainContext) ||
            _context.runtimeType == ReactiveContext) &&
        !_context.isWithinBatch) {
      return;
    }
    _context
      ..startBatch()
      ..propagateChanged(this)
      ..endBatch();
  }

  void _addObserver(Derivation d) {
    final list = _observersList;
    if (list == null) {
      final single = _singleObserver;
      if (single == null) {
        _singleObserver = d;
      } else if (!identical(single, d)) {
        _observersList = <Derivation>[single, d];
        _singleObserver = null;
      }
    } else {
      final indices = _observerIndices;
      if (indices != null) {
        if (!indices.containsKey(d)) {
          indices[d] = list.length;
          list.add(d);
        }
      } else {
        for (var i = 0; i < list.length; i++) {
          if (identical(list[i], d)) {
            if (_lowestObserverState.index > d._dependenciesState.index) {
              _lowestObserverState = d._dependenciesState;
            }
            return;
          }
        }
        list.add(d);
        if (list.length > 16) {
          final map = HashMap<Derivation, int>.identity();
          for (var i = 0; i < list.length; i++) {
            map[list[i]] = i;
          }
          _observerIndices = map;
        }
      }
    }

    if (_lowestObserverState.index > d._dependenciesState.index) {
      _lowestObserverState = d._dependenciesState;
    }
  }

  void _removeObserver(Derivation d) {
    final single = _singleObserver;
    if (single != null) {
      if (identical(single, d)) {
        _singleObserver = null;
        _context._enqueueForUnobservation(this);
      }
      return;
    }

    final list = _observersList;
    if (list == null) return;

    final indices = _observerIndices;
    if (indices != null) {
      final idx = indices.remove(d);
      if (idx == null) return;
      final lastIdx = list.length - 1;
      if (idx != lastIdx) {
        final moved = list[lastIdx];
        list[idx] = moved;
        indices[moved] = idx;
      }
      list.removeLast();
    } else {
      var idx = -1;
      for (var i = 0; i < list.length; i++) {
        if (identical(list[i], d)) {
          idx = i;
          break;
        }
      }
      if (idx < 0) return;
      list.removeAt(idx);
    }

    if (list.isEmpty) {
      _observersList = null;
      _observerIndices = null;
      _context._enqueueForUnobservation(this);
    } else if (list.length == 1) {
      _singleObserver = list[0];
      _observersList = null;
      _observerIndices = null;
    }
  }

  void _notifyOnBecomeObserved() {
    final listeners = _observationListeners?[_ListenerKind.onBecomeObserved];
    if (listeners != null) {
      _context.untracked(
        () => listeners.toList(growable: false).forEach(_notifyListener),
      );
    }
  }

  static void _notifyListener(void Function() listener) => listener();

  void _notifyOnBecomeUnobserved() {
    final listeners = _observationListeners?[_ListenerKind.onBecomeUnobserved];
    if (listeners != null) {
      _context.untracked(
        () => listeners.toList(growable: false).forEach(_notifyListener),
      );
    }
  }

  void Function() onBecomeObserved(void Function() fn) =>
      _addListener(_ListenerKind.onBecomeObserved, fn);

  void Function() onBecomeUnobserved(void Function() fn) =>
      _addListener(_ListenerKind.onBecomeUnobserved, fn);

  void Function() _addListener(_ListenerKind kind, void Function() fn) {
    ((_observationListeners ??= {})[kind] ??= {}).add(fn);

    return () {
      final listeners = _observationListeners?[kind];
      if (listeners == null) {
        return;
      }

      listeners.removeWhere((f) => f == fn);
      if (listeners.isEmpty) {
        _observationListeners!.remove(kind);
        if (_observationListeners!.isEmpty) _observationListeners = null;
      }
    };
  }

  @override
  String toString() => 'Atom(name: $name, identity: ${identityHashCode(this)})';
}

class WillChangeNotification<T> {
  WillChangeNotification({this.type, this.newValue, this.object});

  /// One of add | update | delete
  final OperationType? type;

  T? newValue;
  final dynamic object;

  static WillChangeNotification unchanged = WillChangeNotification();
}

enum OperationType { add, update, remove }

class ChangeNotification<T> {
  ChangeNotification({this.type, this.newValue, this.oldValue, this.object});

  /// One of add | update | delete
  final OperationType? type;

  final T? oldValue;
  T? newValue;

  dynamic object;
}
