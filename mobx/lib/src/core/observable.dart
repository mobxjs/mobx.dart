part of '../core.dart';

class Observable<T> extends Atom
    implements
        Interceptable<T>,
        Listenable<ChangeNotification<T>>,
        ObservableValue<T> {
  /// Create an observable value with an [initialValue] and an optional [name]
  ///
  /// Observable values are tracked inside MobX. When a reaction uses them
  /// they are implicitly added as a dependency of the reaction. When its value changes
  /// the linked reaction is re-triggered.
  ///
  /// An Observable's value is read with the `value` property.
  ///
  /// It is possible to override equality comparison of new values with [equals].
  ///
  /// ```
  /// var x = Observable(10);
  /// var message = Observable('hello');
  ///
  /// print('x = ${x.value}'); // read an Observable's value
  /// ```
  factory Observable(
    T initialValue, {
    String? name,
    ReactiveContext? context,
    EqualityComparer<T>? equals,
  }) => Observable._(
    context ?? mainContext,
    initialValue,
    name: name,
    equals: equals,
  );

  Observable._(super.context, this._value, {super.name, this.equals})
    : super._() {
    if (_context.isSpyEnabled) {
      _context.spyReport(
        ObservableValueSpyEvent(
          this,
          newValue: _value,
          name: name,
          isEnd: true,
        ),
      );
    }
  }

  @override
  String get _namePrefix => 'Observable';

  Interceptors<T>? _interceptorsField;
  Listeners<ChangeNotification<T>>? _listenersField;

  Interceptors<T> get _interceptors =>
      _interceptorsField ??= Interceptors(context);
  Listeners<ChangeNotification<T>> get _listeners =>
      _listenersField ??= Listeners(context);
  final EqualityComparer<T>? equals;

  T _value;

  @override
  T get value {
    _context.enforceReadPolicy(this);

    reportObserved();
    return _value;
  }

  T get nonObservableValue => _value;

  set value(T value) {
    _context.enforceWritePolicy(this);

    final oldValue = _value;
    var newValue = value;

    final interceptors = _interceptorsField;
    if (interceptors != null && interceptors.hasHandlers) {
      final change = interceptors.interceptChange(
        WillChangeNotification(
          newValue: newValue,
          type: OperationType.update,
          object: this,
        ),
      );

      if (change == null) {
        return;
      }

      newValue = change.newValue as T;
    }

    final customEquals = equals;
    final areEqual =
        customEquals == null
            ? (identical(newValue, oldValue) ||
                (newValue.runtimeType == oldValue.runtimeType &&
                    newValue == oldValue))
            : customEquals(newValue, oldValue);
    if (areEqual) {
      return;
    }

    final notifySpy = _context.isSpyEnabled;

    if (notifySpy) {
      _context.spyReport(
        ObservableValueSpyEvent(
          this,
          newValue: newValue,
          oldValue: oldValue,
          name: name,
        ),
      );
    }

    _value = newValue;

    reportChanged();

    final listeners = _listenersField;
    if (listeners != null && listeners.hasHandlers) {
      final change = ChangeNotification<T>(
        newValue: newValue,
        oldValue: oldValue,
        type: OperationType.update,
        object: this,
      );
      listeners.notifyListeners(change);
    }

    if (notifySpy) {
      _context.spyReport(EndedSpyEvent(type: 'observable', name: name));
    }
  }

  @override
  Dispose observe(
    Listener<ChangeNotification<T>> listener, {
    bool fireImmediately = false,
  }) {
    if (fireImmediately == true) {
      listener(
        ChangeNotification<T>(
          type: OperationType.update,
          newValue: _value,
          oldValue: null,
          object: this,
        ),
      );
    }

    return _listeners.add(listener);
  }

  @override
  Dispose intercept(Interceptor<T> interceptor) =>
      _interceptors.add(interceptor);

  @override
  String toString() =>
      'Observable<$T>(name: $name, identity: ${identityHashCode(this)})';
}
