part of '../observable_collections.dart';

Atom _observableListAtom<T>(ReactiveContext? context, String? name) {
  final ctx = context ?? mainContext;
  return Atom(name: name ?? ctx.nameFor('ObservableList<$T>'), context: ctx);
}

/// The ObservableList tracks the various read-methods (eg: [List.first], [List.last]) and
/// write-methods (eg: [List.add], [List.insert]) making it easier to use it inside reactions.
///
/// As the name suggests, this is the Observable-counterpart to the standard Dart `List<T>`.
///
/// ```dart
/// final list = ObservableList<int>.of([1]);
///
/// autorun((_) {
///   print(list.first);
/// }) // prints 1
///
/// list[0] = 100; // autorun prints 100
/// ```
class ObservableList<T>
    with
        // ignore: prefer_mixin
        ListMixin<T>
    implements Listenable<ListChange<T>> {
  ObservableList({
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._wrapWithEquals(
         context,
         _observableListAtom<T>(context, name),
         [],
         equals: equals,
       );

  ObservableList.of(
    Iterable<T> elements, {
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._wrapWithEquals(
         context,
         _observableListAtom<T>(context, name),
         List<T>.of(elements, growable: true),
         equals: equals,
       );

  ObservableList._wrap(
    ReactiveContext? context,
    this._atom,
    this._list, [
    this._notificationSource,
  ]) : _context = context ?? mainContext,
       _equals = null;

  ObservableList._wrapWithEquals(
    ReactiveContext? context,
    this._atom,
    this._list, {
    ObservableList<dynamic>? notificationSource,
    EqualityComparer<T>? equals,
  }) : _context = context ?? mainContext,
       _notificationSource = notificationSource,
       _equals = equals;

  final ReactiveContext _context;
  final Atom _atom;
  final List<T> _list;
  final EqualityComparer<T>? _equals;

  bool _areEqual(T? a, T? b) => _equals != null ? _equals(a, b) : a == b;

  List<T> get nonObservableInner => _list;

  // Cast views share one notification owner as well as the same storage/atom.
  final ObservableList<dynamic>? _notificationSource;
  Listeners<ListChange<dynamic>>? _listenersField;

  Listeners<ListChange<dynamic>> get _listeners =>
      _notificationSource?._listeners ??
      (_listenersField ??= Listeners(_context));

  bool get _hasListeners =>
      _notificationSource?._hasListeners ??
      (_listenersField?.hasHandlers ?? false);

  /// The name used to identify for debugging purposes
  String get name => _atom.name;

  @override
  int get length {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.length;
  }

  @override
  set length(int value) {
    /// There is no need to enforceWritePolicy since we are conditionally wrapping in an Action.
    _context.conditionallyRunInAction(() {
      if (value < _list.length) {
        final removed = _list.sublist(value);
        _list.length = value;
        _notifyRangeUpdate(value, null, removed);
      } else if (value > _list.length) {
        final index = _list.length;
        _list.length = value;
        _notifyRangeUpdate(index, _list.sublist(index), null);
      }
    }, _atom);
  }

  @override
  List<T> operator +(List<T> other) {
    _context.enforceReadPolicy(_atom);

    final newList = _list + other;
    _atom.reportObserved();
    return newList;
  }

  @override
  T operator [](int index) {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list[index];
  }

  @override
  void operator []=(int index, T value) {
    _context.conditionallyRunInAction(() {
      final oldValue = _list[index];

      if (!_areEqual(oldValue, value)) {
        _list[index] = value;
        _notifyElementUpdate(index, value, oldValue);
      }
    }, _atom);
  }

  @override
  void add(T element) {
    _context.conditionallyRunInAction(() {
      final index = _list.length;
      _list.add(element);
      _notifyElementUpdate(index, element, null, type: OperationType.add);
    }, _atom);
  }

  @override
  void addAll(Iterable<T> iterable) {
    _context.conditionallyRunInAction(() {
      final list = iterable.toList(growable: false);

      if (list.isNotEmpty) {
        final index = _list.length;

        _list.addAll(list);
        _notifyRangeUpdate(index, list, null);
      }
    }, _atom);
  }

  @override
  Iterator<T> get iterator {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.iterator;
  }

  @override
  int lastIndexWhere(bool Function(T element) test, [int? start]) {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.lastIndexWhere(test, start);
  }

  @override
  T lastWhere(bool Function(T element) test, {T Function()? orElse}) {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.lastWhere(test, orElse: orElse);
  }

  @override
  T get single {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.single;
  }

  @override
  List<T> sublist(int start, [int? end]) {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.sublist(start, end);
  }

  @override
  Map<int, T> asMap() => ObservableMap._wrap(
    _context,
    _list.asMap(),
    _atom,
    equals: _equals,
  );

  @override
  List<R> cast<R>() => ObservableList<R>._wrapWithEquals(
    _context,
    _atom,
    _list.cast<R>(),
    notificationSource: _notificationSource ?? this,
    equals: _equals == null ? null : (R? a, R? b) => _equals(a as T?, b as T?),
  );

  @override
  List<T> toList({bool growable = true}) {
    _context.enforceReadPolicy(_atom);

    _atom.reportObserved();
    return _list.toList(growable: growable);
  }

  @override
  set first(T value) {
    _context.conditionallyRunInAction(() {
      final oldValue = _list.first;
      if (!_areEqual(oldValue, value)) {
        _list.first = value;
        _notifyElementUpdate(0, value, oldValue);
      }
    }, _atom);
  }

  @override
  void clear() {
    _context.conditionallyRunInAction(() {
      if (_list.isNotEmpty) {
        final oldItems =
            (_hasListeners || _context.isSpyEnabled)
                ? _list.toList(growable: false)
                : null;
        _list.clear();
        _notifyRangeUpdate(0, null, oldItems);
      }
    }, _atom);
  }

  @override
  void fillRange(int start, int end, [T? fill]) {
    _context.conditionallyRunInAction(() {
      RangeError.checkValidRange(start, end, _list.length);
      if (end > start) {
        final oldContents = _list.sublist(start, end);
        _list.fillRange(start, end, fill);
        final newContents = _list.sublist(start, end);
        _notifyRangeUpdate(start, newContents, oldContents);
      }
    }, _atom);
  }

  @override
  void insert(int index, T element) {
    _context.conditionallyRunInAction(() {
      _list.insert(index, element);
      _notifyElementUpdate(index, element, null, type: OperationType.add);
    }, _atom);
  }

  @override
  void insertAll(int index, Iterable<T> iterable) {
    _context.conditionallyRunInAction(() {
      final list = iterable.toList(growable: false);

      if (list.isNotEmpty) {
        _list.insertAll(index, list);
        _notifyRangeUpdate(index, list, null);
      }
    }, _atom);
  }

  @override
  bool remove(Object? element) {
    var didRemove = false;

    _context.conditionallyRunInAction(() {
      final index = _list.indexWhere((value) => value == element);
      if (index >= 0) {
        final removed = _list.removeAt(index);
        _notifyElementUpdate(index, null, removed, type: OperationType.remove);
        didRemove = true;
      }
    }, _atom);

    return didRemove;
  }

  @override
  T removeAt(int index) {
    late T value;

    _context.conditionallyRunInAction(() {
      value = _list.removeAt(index);
      _notifyElementUpdate(index, null, value, type: OperationType.remove);
    }, _atom);

    return value;
  }

  @override
  T removeLast() {
    late T value;

    _context.conditionallyRunInAction(() {
      value = _list.removeLast();
      // Index is _list.length as it points to the index before the last element is removed
      _notifyElementUpdate(
        _list.length,
        null,
        value,
        type: OperationType.remove,
      );
    }, _atom);

    return value;
  }

  @override
  void removeRange(int start, int end) {
    _context.conditionallyRunInAction(() {
      RangeError.checkValidRange(start, end, _list.length);
      if (end > start) {
        final removedItems = _list.sublist(start, end);
        _list.removeRange(start, end);
        _notifyRangeUpdate(start, null, removedItems);
      }
    }, _atom);
  }

  @override
  void removeWhere(bool Function(T element) test) {
    _filter(test, removeMatching: true);
  }

  @override
  void replaceRange(int start, int end, Iterable<T> newContents) {
    _context.conditionallyRunInAction(() {
      RangeError.checkValidRange(start, end, _list.length);
      final list = newContents.toList(growable: false);

      if (end > start || list.isNotEmpty) {
        final oldContents = _list.sublist(start, end);

        _list.replaceRange(start, end, list);
        _notifyRangeUpdate(start, list, oldContents);
      }
    }, _atom);
  }

  @override
  void retainWhere(bool Function(T element) test) {
    _filter(test, removeMatching: false);
  }

  void _filter(bool Function(T element) test, {required bool removeMatching}) {
    _context.conditionallyRunInAction(() {
      final length = _list.length;
      final removed = <int>[];
      // Preserve the existing reverse predicate order. Evaluate before moving
      // elements so a throwing predicate cannot leave an unreported mutation.
      for (var i = length - 1; i >= 0; i--) {
        final matches = test(_list[i]);
        if (_list.length != length) throw ConcurrentModificationError(this);
        if (matches == removeMatching) removed.add(i);
      }
      if (removed.isEmpty) return;
      final changes =
          _hasListeners
              ? [
                for (final index in removed.reversed)
                  ElementChange(
                    index: index,
                    oldValue: _list[index],
                    type: OperationType.remove,
                  ),
              ]
              : null;
      var write = 0;
      var removal = removed.length - 1;
      for (var read = 0; read < length; read++) {
        if (removal >= 0 && removed[removal] == read) {
          removal--;
        } else {
          if (write != read) _list[write] = _list[read];
          write++;
        }
      }
      _list.length = write;
      if (changes != null) {
        _notifyElementsUpdate(changes);
      } else {
        _atom.reportChanged();
      }
    }, _atom);
  }

  @override
  void setAll(int index, Iterable<T> iterable) {
    _context.conditionallyRunInAction(() {
      RangeError.checkValueInInterval(index, 0, _list.length, 'index');
      final newValues = iterable.toList(growable: false);

      if (newValues.isNotEmpty) {
        final oldValues = _list.sublist(index, index + newValues.length);
        _list.setAll(index, newValues);
        _notifyRangeUpdate(index, newValues, oldValues);
      }
    }, _atom);
  }

  @override
  void setRange(int start, int end, Iterable<T> iterable, [int skipCount = 0]) {
    _context.conditionallyRunInAction(() {
      RangeError.checkValidRange(start, end, _list.length);
      if (end > start) {
        final oldValues = _list.sublist(start, end);

        final newValues = iterable
            .skip(skipCount)
            .take(end - start)
            .toList(growable: false);

        _list.setRange(start, end, newValues);

        _notifyRangeUpdate(start, newValues, oldValues);
      }
    }, _atom);
  }

  @override
  void shuffle([Random? random]) {
    _context.conditionallyRunInAction(() {
      if (_list.isNotEmpty) {
        final oldList = _list.toList(growable: false);
        _list.shuffle(random);
        if (!_hasListeners && !_context.isSpyEnabled) {
          for (var i = 0; i < _list.length; ++i) {
            if (!_areEqual(_list[i], oldList[i])) {
              _atom.reportChanged();
              return;
            }
          }
          return;
        }
        final changes = <ElementChange<T>>[];
        for (var i = 0; i < _list.length; ++i) {
          final oldValue = oldList[i];
          final newValue = _list[i];
          if (!_areEqual(newValue, oldValue)) {
            changes.add(
              ElementChange(index: i, oldValue: oldValue, newValue: newValue),
            );
          }
        }
        if (changes.isNotEmpty) {
          _notifyElementsUpdate(changes);
        }
      }
    }, _atom);
  }

  @override
  void sort([int Function(T a, T b)? compare]) {
    _context.conditionallyRunInAction(() {
      if (_list.isNotEmpty) {
        final oldList = _list.toList(growable: false);
        _list.sort(compare);
        if (!_hasListeners && !_context.isSpyEnabled) {
          for (var i = 0; i < _list.length; ++i) {
            if (!_areEqual(_list[i], oldList[i])) {
              _atom.reportChanged();
              return;
            }
          }
          return;
        }
        final changes = <ElementChange<T>>[];
        for (var i = 0; i < _list.length; ++i) {
          final oldValue = oldList[i];
          final newValue = _list[i];
          if (!_areEqual(newValue, oldValue)) {
            changes.add(
              ElementChange(index: i, oldValue: oldValue, newValue: newValue),
            );
          }
        }
        if (changes.isNotEmpty) {
          _notifyElementsUpdate(changes);
        }
      }
    }, _atom);
  }

  /// Attach a [listener] to the changes happening in the list.
  ///
  /// You can choose to receive the change notification immediately (with [fireImmediately])
  /// or on the first change
  @override
  Dispose observe(
    Listener<ListChange<T>> listener, {
    bool fireImmediately = false,
  }) {
    if (fireImmediately == true) {
      final change = ListChange<T>(
        list: this,
        rangeChanges: <RangeChange<T>>[
          RangeChange(index: 0, newValues: toList(growable: false)),
        ],
      );
      listener(change);
    }

    return _listeners.add((change) {
      listener(
        change is ListChange<T> && identical(change.list, this)
            ? change
            : _ListChangeView<T>(this, change),
      );
    });
  }

  void _notifyElementUpdate(
    int index,
    T? newValue,
    T? oldValue, {
    OperationType type = OperationType.update,
  }) {
    if (_context.isSpyEnabled) {
      _context.spyReport(
        ObservableListSpyEvent(
          this,
          name: name,
          operation: type,
          index: index,
          newValue: newValue,
          oldValue: oldValue,
        ),
      );
    }

    _atom.reportChanged();

    if (!_hasListeners) return;

    final change = ListChange<T>(
      list: this,
      elementChanges: <ElementChange<T>>[
        ElementChange(
          index: index,
          newValue: newValue,
          oldValue: oldValue,
          type: type,
        ),
      ],
    );

    _listeners.notifyListeners(change);
  }

  void _notifyElementsUpdate(final List<ElementChange<T>> elementChanges) {
    if (_context.isSpyEnabled) {
      _context.spyReport(
        ObservableListSpyEvent(
          this,
          name: name,
          operation:
              elementChanges.length == 1
                  ? elementChanges.first.type
                  : OperationType.update,
        ),
      );
    }

    _atom.reportChanged();

    if (!_hasListeners) return;

    final change = ListChange<T>(list: this, elementChanges: elementChanges);

    _listeners.notifyListeners(change);
  }

  void _notifyRangeUpdate(int index, List<T>? newValues, List<T>? oldValues) {
    if (_context.isSpyEnabled) {
      final op =
          newValues != null && oldValues == null
              ? OperationType.add
              : newValues == null && oldValues != null
              ? OperationType.remove
              : OperationType.update;
      _context.spyReport(
        ObservableListSpyEvent(
          this,
          name: name,
          operation: op,
          index: index,
          added: newValues,
          removed: oldValues,
        ),
      );
    }

    _atom.reportChanged();

    if (!_hasListeners) return;

    final change = ListChange<T>(
      list: this,
      rangeChanges: <RangeChange<T>>[
        RangeChange(index: index, newValues: newValues, oldValues: oldValues),
      ],
    );

    _listeners.notifyListeners(change);
  }
}

typedef ListChangeListener<TNotification> =
    void Function(ListChange<TNotification>);

/// Stores the change in the value of an element with specific [index].
///
/// The value [OperationType.update] of [type] means changing the value of the element
/// from [oldValue] to [newValue].
///
/// The value [OperationType.add] of [type] means inserting the element with value
/// [newValue] in the list.
///
/// The value [OperationType.remove] of [type] means the element with value [oldValue]
/// was removed from the list.
class ElementChange<T> {
  ElementChange({
    required this.index,
    this.type = OperationType.update,
    this.newValue,
    this.oldValue,
  });

  final int index;
  final OperationType type;
  final T? newValue;
  final T? oldValue;
}

/// Stores the change of values in a range of [ObservableList] started with specific [index].
///
/// The values of elements in the range were changed if [oldValues] and [newValues] are not null
/// and have the same length.
///
/// The elements were added to the list if [newValues] is set and not empty, and [oldValues] is
/// null.
///
/// The elements were removed from the list if [oldValues] is set and not empty, and [newValues]
/// is null.
class RangeChange<T> {
  RangeChange({required this.index, this.newValues, this.oldValues});

  final int index;
  final List<T>? newValues;
  final List<T>? oldValues;
}

/// Stores the change related information when items was modified, added or removed from [list].
///
/// The [elementChanges] object stores change mappings for the indexes of changed elements.
/// The [rangeChanges] object stores mappings of the changed ranges to the indexes of the first
/// elements of this ranges.
/// These two objects cannot overlap (cannot contain the same indexes of changed elements), in
/// most cases only one of them will be defined.
class ListChange<T> {
  ListChange({required this.list, this.elementChanges, this.rangeChanges});

  final ObservableList<T> list;
  final List<ElementChange<T>>? elementChanges;
  final List<RangeChange<T>>? rangeChanges;
}

/// Used during testing for wrapping a regular `List<T>` as an `ObservableList<T>`
@visibleForTesting
ObservableList<T> wrapInObservableList<T>(Atom atom, List<T> list) =>
    ObservableList._wrap(mainContext, atom, list);

// Preserve cast-view semantics: incompatible values throw when read, not while
// delivering a notification about a mutation made through a wider view.
class _ListChangeView<T> implements ListChange<T> {
  _ListChangeView(this.list, this._change);
  @override
  final ObservableList<T> list;
  final ListChange<dynamic> _change;
  @override
  late final List<ElementChange<T>>? elementChanges = _change.elementChanges
      ?.map((change) => _ElementChangeView<T>(change))
      .toList(growable: false);
  @override
  late final List<RangeChange<T>>? rangeChanges = _change.rangeChanges
      ?.map(
        (change) => RangeChange<T>(
          index: change.index,
          newValues: change.newValues?.cast<T>(),
          oldValues: change.oldValues?.cast<T>(),
        ),
      )
      .toList(growable: false);
}

class _ElementChangeView<T> implements ElementChange<T> {
  _ElementChangeView(this._change);
  final ElementChange<dynamic> _change;
  @override
  int get index => _change.index;
  @override
  OperationType get type => _change.type;
  @override
  T? get newValue => _change.newValue as T?;
  @override
  T? get oldValue => _change.oldValue as T?;
}
