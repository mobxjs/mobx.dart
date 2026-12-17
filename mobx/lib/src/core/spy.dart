part of '../core.dart';

typedef SpyListener = void Function(SpyEvent event);

abstract class SpyEvent {
  SpyEvent._(
    this.object, {
    required this.type,
    required this.name,
    this.duration,
    this.isStart = false,
    this.isEnd = false,
  });

  final dynamic object;
  final String name;
  final String type;

  final Duration? duration;
  final bool isStart;
  final bool isEnd;

  String get sentinel {
    final hasStart = isStart == true && isEnd == false;
    final hasEnd = isEnd == true && isStart == false;

    if (hasStart) {
      return '(START)';
    }

    if (hasEnd) {
      return '(END${duration == null ? '' : ' after ${duration!.inMilliseconds}ms'})';
    }

    return '';
  }

  @override
  String toString() => '$type$sentinel $name';
}

/// Used for reporting value changes on an Observable
class ObservableValueSpyEvent extends SpyEvent {
  ObservableValueSpyEvent(
    super.object, {
    this.newValue,
    this.oldValue,
    required super.name,
    super.isEnd,
  }) : super._(type: 'observable', isStart: true);

  final dynamic newValue;
  final dynamic oldValue;

  @override
  String toString() => '${super.toString()}=$newValue, previously=$oldValue';
}

class ComputedValueSpyEvent extends SpyEvent {
  ComputedValueSpyEvent(super.object, {required super.name})
    : super._(type: 'computed', isStart: true, isEnd: true);
}

class ReactionSpyEvent extends SpyEvent {
  ReactionSpyEvent({required super.name})
    : super._(null, type: 'reaction', isStart: true);
}

class ReactionErrorSpyEvent extends SpyEvent {
  ReactionErrorSpyEvent(this.error, {required super.name})
    : super._(
        null,
        type: 'reaction-error',
        isStart: true,
        isEnd: true,
      );

  final Object error;

  @override
  String toString() => '${super.toString()} $error';
}

class ReactionDisposedSpyEvent extends SpyEvent {
  ReactionDisposedSpyEvent({required super.name})
    : super._(
        null,
        type: 'reaction-dispose',
        isStart: true,
        isEnd: true,
      );
}

class ActionSpyEvent extends SpyEvent {
  ActionSpyEvent({required super.name})
    : super._(null, type: 'action', isStart: true);
}

class EndedSpyEvent extends SpyEvent {
  EndedSpyEvent({
    required super.type,
    required super.name,
    super.duration,
  }) : super._(null, isEnd: true);
}

/// Spy event emitted when an [ObservableList] is mutated.
class ObservableListSpyEvent extends SpyEvent {
  ObservableListSpyEvent(
    super.object, {
    required super.name,
    required this.operation,
    this.index,
    this.newValue,
    this.oldValue,
    this.added,
    this.removed,
  }) : super._(type: 'observable-list', isStart: true, isEnd: true);

  final OperationType operation;
  final int? index;
  final dynamic newValue;
  final dynamic oldValue;
  final List<dynamic>? added;
  final List<dynamic>? removed;

  @override
  String toString() => '${super.toString()} (${operation.name})';
}

/// Spy event emitted when an [ObservableMap] is mutated.
class ObservableMapSpyEvent extends SpyEvent {
  ObservableMapSpyEvent(
    super.object, {
    required super.name,
    required this.operation,
    this.key,
    this.newValue,
    this.oldValue,
  }) : super._(type: 'observable-map', isStart: true, isEnd: true);

  final OperationType operation;
  final dynamic key;
  final dynamic newValue;
  final dynamic oldValue;

  @override
  String toString() =>
      '${super.toString()} (${operation.name} key=$key, newValue=$newValue, oldValue=$oldValue)';
}

/// Spy event emitted when an [ObservableSet] is mutated.
class ObservableSetSpyEvent extends SpyEvent {
  ObservableSetSpyEvent(
    super.object, {
    required super.name,
    required this.operation,
    this.value,
  }) : super._(type: 'observable-set', isStart: true, isEnd: true);

  final OperationType operation;
  final dynamic value;

  @override
  String toString() => '${super.toString()} (${operation.name} value=$value)';
}

/// Spy event emitted when an [ObservableQueue] is mutated.
class ObservableQueueSpyEvent extends SpyEvent {
  ObservableQueueSpyEvent(
    super.object, {
    required super.name,
    required this.operation,
    this.value,
  }) : super._(type: 'observable-queue', isStart: true, isEnd: true);

  final OperationType operation;
  final dynamic value;

  @override
  String toString() => '${super.toString()} (${operation.name} value=$value)';
}

/// Utility function that only invokes the given [fn] once.
void Function() _once(Function fn) {
  var invoked = false;

  return () {
    if (invoked) {
      return;
    }

    invoked = true;
    fn();
  };
}
