part of '../observable_collections.dart';

Atom _observableSetAtom<T>(ReactiveContext context, String? name) =>
    Atom(name: name ?? context.nameFor('ObservableSet<$T>'), context: context);

/// ObservableSet provides a reactive set that notifies changes when a member is added or removed.
///
/// ```dart
/// final set = ObservableSet.of([1, 2, 3]);
///
/// const disposer = autorun((_){
///   print(set);
/// });
///
/// set.add(4); // prints {1, 2, 3, 4}
///
/// ```
class ObservableSet<T>
    with
        // ignore:prefer_mixin
        SetMixin<T>
    implements Listenable<SetChange<T>> {
  ObservableSet({
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._(context ?? mainContext, <T>{}, name, equals);

  ObservableSet.of(
    Iterable<T> other, {
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._(
         context ?? mainContext,
         equals == null ? Set<T>.of(other) : _dedupSet(other, equals),
         name,
         equals,
       );

  ObservableSet.splayTreeSetFrom(
    Iterable<T> other, {
    int Function(T, T)? compare,
    // ignore:avoid_annotating_with_dynamic
    bool Function(dynamic)? isValidKey,
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._(
         context ?? mainContext,
         SplayTreeSet.of(
           equals == null ? other : _dedupSet(other, equals),
           compare,
           isValidKey,
         ),
         name,
         equals,
         enableFineGrainedTracking: equals == null && compare == null,
       );

  ObservableSet._wrap(
    this._context,
    this._atom,
    this._set, {
    EqualityComparer<T>? equals,
    bool enableFineGrainedTracking = false,
    ObservableSet<dynamic>? elementAtomOwner,
  }) : _equals = equals,
       _enableFineGrainedTracking = enableFineGrainedTracking,
       _elementAtomOwner = elementAtomOwner;

  ObservableSet._(
    this._context,
    Set<T> wrapped,
    String? name,
    EqualityComparer<T>? equals, {
    bool? enableFineGrainedTracking,
  }) : _atom = _observableSetAtom(_context, name),
       _set = wrapped,
       _equals = equals,
       _enableFineGrainedTracking =
           enableFineGrainedTracking ?? (equals == null),
       _elementAtomOwner = null;

  static Set<T> _dedupSet<T>(Iterable<T> other, EqualityComparer<T> equals) {
    final result = <T>{};
    for (final item in other) {
      if (!result.any((existing) => equals(existing, item))) {
        result.add(item);
      }
    }
    return result;
  }

  final ReactiveContext _context;
  final Atom _atom;
  final Set<T> _set;
  final EqualityComparer<T>? _equals;
  final bool _enableFineGrainedTracking;
  final ObservableSet<dynamic>? _elementAtomOwner;
  Map<Object?, Atom>? _elementAtomsField;

  Map<Object?, Atom>? get _activeElementAtoms =>
      _elementAtomOwner != null
          ? _elementAtomOwner._elementAtomsField
          : _elementAtomsField;

  void _observeElement(Object? element) {
    if (!_enableFineGrainedTracking) {
      _atom.reportObserved();
      return;
    }
    if (!_context.isComputingDerivation()) return;
    final owner = _elementAtomOwner ?? this;
    final atoms = owner._elementAtomsField ??= <Object?, Atom>{};
    var elemAtom = atoms[element];
    if (elemAtom == null) {
      late final Atom created;
      created = Atom(
        context: _context,
        name: _memberAtomName(name, element),
        onUnobserved: () {
          final current = owner._elementAtomsField;
          if (current != null && identical(current[element], created)) {
            current.remove(element);
            if (current.isEmpty) owner._elementAtomsField = null;
          }
        },
      );
      atoms[element] = created;
      elemAtom = created;
    }
    elemAtom.reportObserved();
  }

  void _notifyElementChanged(Object? element) {
    if (!_enableFineGrainedTracking) return;
    _activeElementAtoms?[element]?.reportChanged();
  }

  void _notifyAllElementsChanged() {
    if (!_enableFineGrainedTracking) return;
    final atoms = _activeElementAtoms;
    if (atoms == null || atoms.isEmpty) return;
    final snapshot = atoms.values.toList(growable: false);
    for (var i = 0; i < snapshot.length; i++) {
      snapshot[i].reportChanged();
    }
  }

  Set<T> get nonObservableInner => _set;

  String get name => _atom.name;

  Listeners<SetChange<T>>? _listenersField;

  Listeners<SetChange<T>> get _listeners =>
      _listenersField ??= Listeners(_context);

  bool get _hasListeners =>
      _listenersField != null && _listenersField!.hasHandlers;

  @override
  bool add(T value) {
    var result = false;

    _context.conditionallyRunInAction(() {
      if (_equals != null) {
        for (final existing in _set) {
          if (_equals(existing, value)) {
            result = false;
            return;
          }
        }
      }
      result = _set.add(value);

      if (result) {
        if (_context.isSpyEnabled) {
          _context.spyReport(
            ObservableSetSpyEvent(
              this,
              name: name,
              operation: OperationType.add,
              value: value,
            ),
          );
        }
        _atom.reportChanged();
        _notifyElementChanged(value);
        if (_hasListeners) _reportAdd(value);
      }
    }, _atom);

    return result;
  }

  @override
  void addAll(Iterable<T> elements) =>
      _context.conditionallyRunInAction(() => super.addAll(elements), _atom);

  @override
  void removeAll(Iterable<Object?> elements) =>
      _context.conditionallyRunInAction(() => super.removeAll(elements), _atom);

  @override
  void retainAll(Iterable<Object?> elements) =>
      _context.conditionallyRunInAction(() => super.retainAll(elements), _atom);

  @override
  void removeWhere(bool Function(T element) test) =>
      _context.conditionallyRunInAction(() => super.removeWhere(test), _atom);

  @override
  void retainWhere(bool Function(T element) test) =>
      _context.conditionallyRunInAction(() => super.retainWhere(test), _atom);

  @override
  bool contains(Object? element) {
    _context.enforceReadPolicy(_atom);

    _observeElement(element);
    if (_equals != null) {
      if (element is! T) return false;
      for (final existing in _set) {
        if (_equals(existing, element)) return true;
      }
      return false;
    }
    return _set.contains(element);
  }

  @override
  Iterator<T> get iterator => ObservableIterator(_atom, _set.iterator);

  @override
  int get length {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _set.length;
  }

  @override
  T? lookup(Object? element) {
    _context.enforceReadPolicy(_atom);

    _observeElement(element);
    if (_equals != null) {
      if (element is! T) return null;
      for (final existing in _set) {
        if (_equals(existing, element)) return existing;
      }
      return null;
    }
    return _set.lookup(element);
  }

  @override
  bool remove(Object? value) {
    var removed = false;

    _context.conditionallyRunInAction(() {
      Object? actualValue = value;
      if (_equals != null) {
        if (value is! T) {
          removed = false;
          return;
        }
        T? matched;
        var found = false;
        for (final existing in _set) {
          if (_equals(existing, value)) {
            matched = existing;
            found = true;
            break;
          }
        }
        if (!found) {
          removed = false;
          return;
        }
        actualValue = matched;
        removed = _set.remove(matched);
      } else {
        removed = _set.remove(value);
      }

      if (removed) {
        if (_context.isSpyEnabled) {
          _context.spyReport(
            ObservableSetSpyEvent(
              this,
              name: name,
              operation: OperationType.remove,
              value: actualValue,
            ),
          );
        }
        if (_hasListeners) {
          _reportRemove(actualValue as T?);
        }
        _atom.reportChanged();
        _notifyElementChanged(actualValue);
      }
    }, _atom);

    return removed;
  }

  @override
  void clear() {
    _context.conditionallyRunInAction(() {
      if (_set.isEmpty) {
        return;
      }
      if (_hasListeners || _context.isSpyEnabled) {
        final items = _set.toList(growable: false);
        _set.clear();
        if (_context.isSpyEnabled) {
          for (final item in items) {
            _context.spyReport(
              ObservableSetSpyEvent(
                this,
                name: name,
                operation: OperationType.remove,
                value: item,
              ),
            );
          }
        }
        if (_hasListeners) {
          items.forEach(_reportRemove);
        }
      } else {
        _set.clear();
      }
      _atom.reportChanged();
      _notifyAllElementsChanged();
    }, _atom);
  }

  @override
  Set<R> cast<R>() => ObservableSet<R>._wrap(
    _context,
    _atom,
    _set.cast<R>(),
    equals: _equals == null ? null : (R? a, R? b) => _equals(a as T?, b as T?),
    enableFineGrainedTracking: _enableFineGrainedTracking,
    elementAtomOwner: _elementAtomOwner ?? this,
  );

  @override
  Set<T> toSet() {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return Set.from(_set);
  }

  /// Attaches a listener to changes happening in the [ObservableSet]. You have
  /// the option to be notified immediately ([fireImmediately]) or wait for until the first change.
  @override
  Dispose observe(
    SetChangeListener<T> listener, {
    bool fireImmediately = false,
  }) {
    if (fireImmediately == true) {
      for (final value in _set) {
        listener(
          SetChange(object: this, type: OperationType.add, value: value),
        );
      }
    }
    return _listeners.add(listener);
  }

  void _reportAdd(T value) {
    _listeners.notifyListeners(
      SetChange(object: this, type: OperationType.add, value: value),
    );
  }

  void _reportRemove(T? value) {
    _listeners.notifyListeners(
      SetChange(object: this, type: OperationType.remove, value: value),
    );
  }
}

/// A convenience method used during unit testing. It creates an [ObservableSet] with a custom instance
/// of an [Atom]
@visibleForTesting
ObservableSet<T> wrapInObservableSet<T>(Atom atom, Set<T> set) =>
    ObservableSet._wrap(mainContext, atom, set);

/// An internal iterator used to ensure that every read is tracked as part of the
/// MobX reactivity system.
///
/// It does this be keeping an instance of an [Atom] and calling the [Atom.reportObserved]
/// method for every read.
class ObservableIterator<T> implements Iterator<T> {
  ObservableIterator(this._atom, this._iterator);

  final Iterator<T> _iterator;
  final Atom _atom;

  @override
  T get current {
    _atom.context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _iterator.current;
  }

  @override
  bool moveNext() {
    _atom.context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _iterator.moveNext();
  }
}

typedef SetChangeListener<T> = void Function(SetChange<T>);

/// Capture the change related information for an [ ObservableSet]. This is used
/// as the notification instance.
class SetChange<T> {
  SetChange({required this.object, required this.type, required this.value});

  final ObservableSet<T> object;
  final OperationType type;
  final T? value;
}
