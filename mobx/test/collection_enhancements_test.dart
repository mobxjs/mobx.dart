import 'package:mobx/mobx.dart';
import 'package:test/test.dart';

import 'util.dart';

void main() {
  testSetup();

  group('Fine-grained ObservableMap tracking', () {
    test('updating one key only notifies observers of that key', () {
      final map = ObservableMap<String, int>.of({'a': 1, 'b': 2, 'c': 3});
      var aRuns = 0;
      var bRuns = 0;
      var lenRuns = 0;

      final dA = autorun((_) {
        map['a'];
        aRuns++;
      });
      final dB = autorun((_) {
        map['b'];
        bRuns++;
      });
      final dLen = autorun((_) {
        map.length;
        lenRuns++;
      });

      expect([aRuns, bRuns, lenRuns], equals([1, 1, 1]));

      // Updating existing key 'a' must ONLY re-run dA (not dB, not dLen).
      runInAction(() => map['a'] = 10);
      expect([aRuns, bRuns, lenRuns], equals([2, 1, 1]));

      // Adding a new key 'd' notifies dLen, but NOT dA or dB.
      runInAction(() => map['d'] = 4);
      expect([aRuns, bRuns, lenRuns], equals([2, 1, 2]));

      // Removing 'b' notifies dB and dLen, but NOT dA.
      runInAction(() => map.remove('b'));
      expect([aRuns, bRuns, lenRuns], equals([2, 2, 3]));

      // Removing a missing key notifies nobody.
      runInAction(() => map.remove('nonexistent'));
      expect([aRuns, bRuns, lenRuns], equals([2, 2, 3]));

      // Clearing notifies all active observers.
      runInAction(() => map.clear());
      expect([aRuns, bRuns, lenRuns], equals([3, 3, 4]));

      dA();
      dB();
      dLen();
    });

    test('containsKey tracks per-key without unrelated notifications', () {
      final map = ObservableMap<String, int>();
      var hasTargetRuns = 0;
      var hasTarget = false;

      final d = autorun((_) {
        hasTarget = map.containsKey('target');
        hasTargetRuns++;
      });
      expect(hasTarget, isFalse);
      expect(hasTargetRuns, equals(1));

      runInAction(() => map['other'] = 1);
      expect(hasTargetRuns, equals(1));

      runInAction(() => map['target'] = 42);
      expect(hasTarget, isTrue);
      expect(hasTargetRuns, equals(2));

      d();
    });

    test(
      'scales to 1,000 keyed observers with only 1 notification per write',
      () {
        final map = ObservableMap<int, int>.of({
          for (var i = 0; i < 1000; i++) i: i,
        });
        var totalRuns = 0;
        final disposers = <ReactionDisposer>[];

        for (var i = 0; i < 1000; i++) {
          disposers.add(
            autorun((_) {
              map[i];
              totalRuns++;
            }),
          );
        }
        expect(totalRuns, equals(1000));

        totalRuns = 0;
        runInAction(() => map[42] = 9999);
        expect(totalRuns, equals(1));

        for (final d in disposers) {
          d();
        }
      },
    );

    test(
      'forEach and values still react to value updates on existing keys',
      () {
        final map = ObservableMap<String, int>.of({'a': 1, 'b': 2});
        var sum = 0;

        final d = autorun((_) {
          var total = 0;
          map.forEach((_, v) => total += v);
          sum = total;
        });
        expect(sum, equals(3));

        runInAction(() => map['a'] = 10);
        expect(sum, equals(12));

        d();
      },
    );

    test(
      'reading a key neither calls its toString nor tracks what it reads',
      () {
        final label = Observable('a');
        final key = _Member(label);
        final map = ObservableMap<_Member, int>.of({key: 1});
        var runs = 0;
        final d = autorun((_) {
          map.containsKey(key);
          map[key];
          runs++;
        });

        runInAction(() => label.value = 'b');

        expect(key.toStringCalls, equals(0));
        expect(runs, equals(1));
        d();
      },
    );

    test(
      'splayTreeMapFrom with custom compare notifies on equivalent key updates',
      () {
        final map = ObservableMap<String, int>.splayTreeMapFrom({
          'foo': 1,
        }, compare: (a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        int? observed;
        var runs = 0;
        final d = autorun((_) {
          observed = map['foo'];
          runs++;
        });

        expect(observed, equals(1));
        expect(runs, equals(1));

        runInAction(() => map['FOO'] = 2);

        expect(observed, equals(2));
        expect(runs, equals(2));
        d();
      },
    );
  });

  group('Fine-grained ObservableSet tracking', () {
    test('contains() only re-runs for changes to that specific element', () {
      final selected = ObservableSet<int>();
      var runs1 = 0;
      var runs2 = 0;
      var has1 = false;

      final d1 = autorun((_) {
        has1 = selected.contains(1);
        runs1++;
      });
      final d2 = autorun((_) {
        selected.contains(2);
        runs2++;
      });

      expect([runs1, runs2], equals([1, 1]));

      runInAction(() => selected.add(2));
      expect([runs1, runs2], equals([1, 2]));
      expect(has1, isFalse);

      runInAction(() => selected.add(1));
      expect([runs1, runs2], equals([2, 2]));
      expect(has1, isTrue);

      runInAction(() => selected.remove(2));
      expect([runs1, runs2], equals([2, 3]));

      runInAction(() => selected.clear());
      expect([runs1, runs2], equals([3, 4]));

      d1();
      d2();
    });

    test(
      'scales to 1,000 membership observers with only 1 notification per toggle',
      () {
        final set = ObservableSet<int>();
        var totalRuns = 0;
        final disposers = <ReactionDisposer>[];

        for (var i = 0; i < 1000; i++) {
          disposers.add(
            autorun((_) {
              set.contains(i);
              totalRuns++;
            }),
          );
        }
        expect(totalRuns, equals(1000));

        totalRuns = 0;
        runInAction(() => set.add(500));
        expect(totalRuns, equals(1));

        for (final d in disposers) {
          d();
        }
      },
    );

    test(
      'reading an element neither calls its toString nor tracks what it reads',
      () {
        final label = Observable('a');
        final element = _Member(label);
        final set = ObservableSet<_Member>.of([element]);
        var runs = 0;
        final d = autorun((_) {
          set.contains(element);
          runs++;
        });

        runInAction(() => label.value = 'b');

        expect(element.toStringCalls, equals(0));
        expect(runs, equals(1));
        d();
      },
    );

    test(
      'splayTreeSetFrom with custom compare notifies on equivalent element updates',
      () {
        final set = ObservableSet<String>.splayTreeSetFrom(
          const <String>[],
          compare: (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
        );
        var hasFoo = false;
        var runs = 0;
        final d = autorun((_) {
          hasFoo = set.contains('foo');
          runs++;
        });

        expect(hasFoo, isFalse);
        expect(runs, equals(1));

        runInAction(() => set.add('FOO'));
        expect(hasFoo, isTrue);
        expect(runs, equals(2));

        runInAction(() => set.remove('FoO'));
        expect(hasFoo, isFalse);
        expect(runs, equals(3));
        d();
      },
    );
  });

  group('Custom equals on observable collections', () {
    test(
      'ObservableList suppresses notifications when custom equals returns true',
      () {
        final list = ObservableList<String>.of([
          'hello',
        ], equals: (a, b) => a?.toLowerCase() == b?.toLowerCase());
        var runs = 0;
        final d = autorun((_) {
          list.first;
          runs++;
        });
        expect(runs, equals(1));

        runInAction(() => list[0] = 'HELLO');
        expect(runs, equals(1));

        runInAction(() => list.first = 'hElLo');
        expect(runs, equals(1));

        runInAction(() => list[0] = 'world');
        expect(runs, equals(2));

        d();
      },
    );

    test(
      'ObservableMap suppresses notifications when custom equals returns true',
      () {
        final map = ObservableMap<String, String>.of({
          'k': 'abc',
        }, equals: (a, b) => a?.toLowerCase() == b?.toLowerCase());
        var runs = 0;
        final d = autorun((_) {
          map['k'];
          runs++;
        });
        expect(runs, equals(1));

        runInAction(() => map['k'] = 'ABC');
        expect(runs, equals(1));

        runInAction(() => map['k'] = 'xyz');
        expect(runs, equals(2));

        d();
      },
    );

    test(
      'ObservableSet honors custom equals for add, contains, lookup, and remove',
      () {
        final set = ObservableSet<String>.of([
          'Apple',
          'apple',
        ], equals: (a, b) => a?.toLowerCase() == b?.toLowerCase());

        expect(set.length, equals(1));
        expect(set.contains('APPLE'), isTrue);
        expect(set.lookup('APPLE'), equals('Apple'));
        expect(set.add('aPpLe'), isFalse);
        expect(set.remove('APPLE'), isTrue);
        expect(set.isEmpty, isTrue);
      },
    );
  });

  group('Collection Spy Events', () {
    test(
      'emits spy events for ObservableList, ObservableMap, ObservableSet, and ObservableQueue',
      () {
        final context = ReactiveContext(
          config: ReactiveConfig(
            isSpyEnabled: true,
            writePolicy: ReactiveWritePolicy.never,
          ),
        );
        final events = <SpyEvent>[];
        final disposeSpy = context.spy(events.add);

        final list = ObservableList<int>(context: context, name: 'myList');
        list.add(1);
        list[0] = 2;
        list.clear();

        final map = ObservableMap<String, int>(context: context, name: 'myMap');
        map['a'] = 1;
        map['a'] = 2;
        map.remove('a');

        final set = ObservableSet<int>(context: context, name: 'mySet');
        set.add(10);
        set.remove(10);

        final queue = ObservableQueue<int>(context: context, name: 'myQueue');
        queue.add(5);
        queue.removeFirst();

        disposeSpy();

        final listEvents = events.whereType<ObservableListSpyEvent>().toList();
        expect(listEvents.length, equals(3));
        expect(listEvents[0].operation, equals(OperationType.add));
        expect(listEvents[1].operation, equals(OperationType.update));
        expect(listEvents[2].operation, equals(OperationType.remove));

        final mapEvents = events.whereType<ObservableMapSpyEvent>().toList();
        expect(mapEvents.length, equals(3));
        expect(mapEvents[0].operation, equals(OperationType.add));
        expect(mapEvents[0].key, equals('a'));
        expect(mapEvents[1].operation, equals(OperationType.update));
        expect(mapEvents[1].oldValue, equals(1));
        expect(mapEvents[1].newValue, equals(2));
        expect(mapEvents[2].operation, equals(OperationType.remove));

        final setEvents = events.whereType<ObservableSetSpyEvent>().toList();
        expect(setEvents.length, equals(2));
        expect(setEvents[0].operation, equals(OperationType.add));
        expect(setEvents[0].value, equals(10));
        expect(setEvents[1].operation, equals(OperationType.remove));

        final queueEvents =
            events.whereType<ObservableQueueSpyEvent>().toList();
        expect(queueEvents.length, equals(2));
        expect(queueEvents[0].operation, equals(OperationType.add));
        expect(queueEvents[0].value, equals(5));
        expect(queueEvents[1].operation, equals(OperationType.remove));
      },
    );
  });
}

/// A collection member whose string form reads an observable, like the
/// `toString` that mobx_codegen generates for stores.
class _Member {
  _Member(this.label);

  final Observable<String> label;
  var toStringCalls = 0;

  @override
  String toString() {
    toStringCalls++;
    return 'Member(${label.value})';
  }
}
