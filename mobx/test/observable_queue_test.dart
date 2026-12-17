import 'dart:collection';

import 'package:mobx/mobx.dart';
import 'package:mobx/src/api/observable_collections.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import 'shared_mocks.dart';
import 'util.dart';

void main() {
  testSetup();

  group('ObservableQueue', () {
    test('generates default name and honors custom name', () {
      final q1 = ObservableQueue<int>();
      expect(q1.name, matches(RegExp(r'ObservableQueue\<.*\>@')));

      final q2 = ObservableQueue<int>(name: 'jobs');
      expect(q2.name, equals('jobs'));
    });

    test('basic queue operations are reactive', () {
      final queue = ObservableQueue<int>.of([1, 2]);
      final lengths = <int>[];

      final dispose = autorun((_) => lengths.add(queue.length));
      expect(lengths, equals([2]));

      queue.add(3);
      expect(queue.toList(), equals([1, 2, 3]));
      expect(lengths, equals([2, 3]));

      queue.addFirst(0);
      expect(queue.first, equals(0));
      expect(queue.last, equals(3));

      expect(queue.removeFirst(), equals(0));
      expect(queue.removeLast(), equals(3));
      expect(queue.toList(), equals([1, 2]));

      queue.addAll([4, 5]);
      expect(queue.toList(), equals([1, 2, 4, 5]));

      queue.removeWhere((e) => e.isEven);
      expect(queue.toList(), equals([1, 5]));

      queue.retainWhere((e) => e > 2);
      expect(queue.toList(), equals([5]));
      expect(queue.single, equals(5));
      expect(queue.elementAt(0), equals(5));

      queue.clear();
      expect(queue.isEmpty, isTrue);
      expect(queue.isNotEmpty, isFalse);

      dispose();
    });

    test('supports custom equals on remove()', () {
      final queue = ObservableQueue<String>.of(
        ['Alpha', 'Beta'],
        equals: (a, b) => a?.toLowerCase() == b?.toLowerCase(),
      );

      expect(queue.remove('alpha'), isTrue);
      expect(queue.toList(), equals(['Beta']));
      expect(queue.remove('missing'), isFalse);
      // ignore: collection_methods_unrelated_type
      expect(queue.remove(123), isFalse);
    });

    test('observe() notifies listeners and supports fireImmediately', () {
      final queue = ObservableQueue<int>.of([10]);
      final events = <QueueChange<int>>[];

      final dispose = queue.observe(events.add, fireImmediately: true);
      expect(events.length, equals(1));
      expect(events[0].type, equals(OperationType.add));
      expect(events[0].value, equals(10));

      queue.addLast(20);
      expect(events.length, equals(2));
      expect(events[1].type, equals(OperationType.add));
      expect(events[1].value, equals(20));

      queue.removeFirst();
      expect(events.length, equals(3));
      expect(events[2].type, equals(OperationType.remove));
      expect(events[2].value, equals(10));

      queue.clear();
      expect(events.length, equals(4));
      expect(events[3].type, equals(OperationType.remove));
      expect(events[3].value, equals(20));

      dispose();
    });

    test('Queue.asObservable extension works', () {
      final q = Queue<int>.of([1, 2, 3]).asObservable();
      expect(q, isA<ObservableQueue<int>>());
      expect(q.toList(), equals([1, 2, 3]));
    });

    test('nonObservableInner bypasses observation', () {
      final queue = ObservableQueue<int>();
      var runs = 0;
      final d = autorun((_) {
        runs++;
        queue.nonObservableInner.length;
      });
      expect(runs, equals(1));
      queue.add(1);
      expect(runs, equals(1));
      d();
    });

    test('cast<R>() preserves reactivity', () {
      final queue = ObservableQueue<num>.of([1, 2]);
      final casted = queue.cast<int>();
      var last = 0;
      final d = autorun((_) => last = casted.last);
      expect(last, equals(2));
      casted.add(3);
      expect(last, equals(3));
      d();
    });

    test('wrapInObservableQueue reports observed and changed on mock atom', () {
      final atom = MockAtom();
      final q = wrapInObservableQueue(atom, Queue<int>.of([1, 2]));
      expect(q.first, equals(1));
      verify(() => atom.reportObserved()).called(1);
      q.add(3);
      verify(() => atom.reportChanged()).called(1);
    });
  });
}
