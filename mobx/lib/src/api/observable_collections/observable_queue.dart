part of '../observable_collections.dart';

Atom _observableQueueAtom<T>(ReactiveContext? context, String? name) {
  final ctx = context ?? mainContext;
  return Atom(name: name ?? ctx.nameFor('ObservableQueue<$T>'), context: ctx);
}

/// An observable counterpart to Dart's [Queue].
///
/// Tracks read operations (such as [first], [last], [length], [iterator]) and
/// notifies observers and listeners on mutations ([add], [addFirst], [addLast],
/// [removeFirst], [removeLast], [remove], [removeWhere], [retainWhere], [clear]).
///
/// ```dart
/// final queue = ObservableQueue<int>.of([1, 2]);
///
/// autorun((_) {
///   print(queue.isEmpty ? 'empty' : queue.first);
/// }); // prints 1
///
/// queue.removeFirst(); // prints 2
/// ```
class ObservableQueue<T>
    with
        // ignore: prefer_mixin
        IterableMixin<T>
    implements Queue<T>, Listenable<QueueChange<T>> {
  ObservableQueue({
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._wrap(
         context ?? mainContext,
         _observableQueueAtom<T>(context, name),
         Queue<T>(),
         equals: equals,
       );

  ObservableQueue.of(
    Iterable<T> elements, {
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) : this._wrap(
         context ?? mainContext,
         _observableQueueAtom<T>(context, name),
         Queue<T>.of(elements),
         equals: equals,
       );

  ObservableQueue._wrap(
    this._context,
    this._atom,
    this._queue, {
    EqualityComparer<T>? equals,
  }) : _equals = equals;

  final ReactiveContext _context;
  final Atom _atom;
  final Queue<T> _queue;
  final EqualityComparer<T>? _equals;

  Queue<T> get nonObservableInner => _queue;

  String get name => _atom.name;

  Listeners<QueueChange<T>>? _listenersField;

  Listeners<QueueChange<T>> get _listeners =>
      _listenersField ??= Listeners(_context);

  bool get _hasListeners =>
      _listenersField != null && _listenersField!.hasHandlers;

  @override
  Iterator<T> get iterator => ObservableIterator(_atom, _queue.iterator);

  @override
  int get length {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.length;
  }

  @override
  bool get isEmpty {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.isEmpty;
  }

  @override
  bool get isNotEmpty {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.isNotEmpty;
  }

  @override
  T get first {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.first;
  }

  @override
  T get last {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.last;
  }

  @override
  T get single {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.single;
  }

  @override
  T elementAt(int index) {
    _context.enforceReadPolicy(_atom);
    _atom.reportObserved();
    return _queue.elementAt(index);
  }

  @override
  void add(T value) => addLast(value);

  @override
  void addFirst(T value) {
    _context.conditionallyRunInAction(() {
      _queue.addFirst(value);
      _notifyChange(OperationType.add, value);
    }, _atom);
  }

  @override
  void addLast(T value) {
    _context.conditionallyRunInAction(() {
      _queue.addLast(value);
      _notifyChange(OperationType.add, value);
    }, _atom);
  }

  @override
  void addAll(Iterable<T> iterable) {
    _context.conditionallyRunInAction(() {
      final items = iterable.toList(growable: false);
      if (items.isEmpty) return;
      _queue.addAll(items);
      if (_context.isSpyEnabled) {
        for (final item in items) {
          _context.spyReport(
            ObservableQueueSpyEvent(
              this,
              name: name,
              operation: OperationType.add,
              value: item,
            ),
          );
        }
      }
      _atom.reportChanged();
      if (_hasListeners) {
        for (final item in items) {
          _listeners.notifyListeners(
            QueueChange<T>(
              object: this,
              type: OperationType.add,
              value: item,
            ),
          );
        }
      }
    }, _atom);
  }

  @override
  T removeFirst() {
    late T removed;
    _context.conditionallyRunInAction(() {
      removed = _queue.removeFirst();
      _notifyChange(OperationType.remove, removed);
    }, _atom);
    return removed;
  }

  @override
  T removeLast() {
    late T removed;
    _context.conditionallyRunInAction(() {
      removed = _queue.removeLast();
      _notifyChange(OperationType.remove, removed);
    }, _atom);
    return removed;
  }

  @override
  bool remove(Object? value) {
    var removed = false;
    _context.conditionallyRunInAction(() {
      Object? actual = value;
      if (_equals != null) {
        if (value is! T) return;
        T? matched;
        var found = false;
        for (final item in _queue) {
          if (_equals(item, value)) {
            matched = item;
            found = true;
            break;
          }
        }
        if (!found) return;
        actual = matched;
        removed = _queue.remove(matched);
      } else {
        removed = _queue.remove(value);
      }
      if (removed) {
        _notifyChange(OperationType.remove, actual as T?);
      }
    }, _atom);
    return removed;
  }

  @override
  void removeWhere(bool Function(T element) test) {
    _filterWhere(test, removeOnMatch: true);
  }

  @override
  void retainWhere(bool Function(T element) test) {
    _filterWhere(test, removeOnMatch: false);
  }

  void _filterWhere(
    bool Function(T element) test, {
    required bool removeOnMatch,
  }) {
    _context.conditionallyRunInAction(() {
      if (_queue.isEmpty) return;
      final kept = <T>[];
      final removed = <T>[];
      for (final item in _queue) {
        final shouldRemove = removeOnMatch ? test(item) : !test(item);
        if (shouldRemove) {
          removed.add(item);
        } else {
          kept.add(item);
        }
      }
      if (removed.isEmpty) return;
      _queue
        ..clear()
        ..addAll(kept);
      if (_context.isSpyEnabled) {
        for (final item in removed) {
          _context.spyReport(
            ObservableQueueSpyEvent(
              this,
              name: name,
              operation: OperationType.remove,
              value: item,
            ),
          );
        }
      }
      _atom.reportChanged();
      if (_hasListeners) {
        for (final item in removed) {
          _listeners.notifyListeners(
            QueueChange<T>(
              object: this,
              type: OperationType.remove,
              value: item,
            ),
          );
        }
      }
    }, _atom);
  }

  @override
  void clear() {
    _context.conditionallyRunInAction(() {
      if (_queue.isEmpty) return;
      final items =
          (_hasListeners || _context.isSpyEnabled)
              ? _queue.toList(growable: false)
              : null;
      _queue.clear();
      if (_context.isSpyEnabled && items != null) {
        for (final item in items) {
          _context.spyReport(
            ObservableQueueSpyEvent(
              this,
              name: name,
              operation: OperationType.remove,
              value: item,
            ),
          );
        }
      }
      _atom.reportChanged();
      if (_hasListeners && items != null) {
        for (final item in items) {
          _listeners.notifyListeners(
            QueueChange<T>(
              object: this,
              type: OperationType.remove,
              value: item,
            ),
          );
        }
      }
    }, _atom);
  }

  @override
  Queue<R> cast<R>() => ObservableQueue<R>._wrap(
    _context,
    _atom,
    _queue.cast<R>(),
    equals:
        _equals == null ? null : (R? a, R? b) => _equals(a as T?, b as T?),
  );

  @override
  Dispose observe(
    QueueChangeListener<T> listener, {
    bool fireImmediately = false,
  }) {
    if (fireImmediately == true) {
      for (final item in _queue) {
        listener(
          QueueChange<T>(object: this, type: OperationType.add, value: item),
        );
      }
    }
    return _listeners.add(listener);
  }

  void _notifyChange(OperationType type, T? value) {
    if (_context.isSpyEnabled) {
      _context.spyReport(
        ObservableQueueSpyEvent(
          this,
          name: name,
          operation: type,
          value: value,
        ),
      );
    }
    _atom.reportChanged();
    if (_hasListeners) {
      _listeners.notifyListeners(
        QueueChange<T>(object: this, type: type, value: value),
      );
    }
  }
}

/// A convenience method used during testing to wrap a [Queue] with a custom [Atom].
@visibleForTesting
ObservableQueue<T> wrapInObservableQueue<T>(Atom atom, Queue<T> queue) =>
    ObservableQueue._wrap(mainContext, atom, queue);

typedef QueueChangeListener<T> = void Function(QueueChange<T>);

/// Change notification payload emitted by [ObservableQueue].
class QueueChange<T> {
  QueueChange({required this.object, required this.type, required this.value});

  final ObservableQueue<T> object;
  final OperationType type;
  final T? value;
}
