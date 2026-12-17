import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:mobx/mobx.dart';
import 'package:test/test.dart';

import 'util.dart';

void main() {
  testSetup();

  group('ComputedAsync', () {
    test('evaluates lazily when observed and reacts to observable changes', () async {
      final userId = Observable(1);
      var fetchCount = 0;

      final profile = computedAsync<String>(
        () async {
          final id = userId.value;
          fetchCount++;
          await Future<void>.delayed(Duration.zero);
          return 'User#$id';
        },
        initialValue: 'loading',
      );

      // Lazy: has not started before observation.
      expect(fetchCount, equals(0));

      final seen = <String?>[];
      final dispose = autorun((_) => seen.add(profile.value));

      expect(fetchCount, equals(1));
      expect(profile.isPending, isTrue);
      expect(seen, equals(['loading']));

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(profile.isFulfilled, isTrue);
      expect(profile.value, equals('User#1'));
      expect(seen, equals(['loading', 'User#1']));

      runInAction(() => userId.value = 2);
      expect(fetchCount, equals(2));
      // keepPreviousValue is true by default.
      expect(profile.isPending, isTrue);
      expect(profile.value, equals('User#1'));

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(profile.isFulfilled, isTrue);
      expect(profile.value, equals('User#2'));

      dispose();
      // Auto-suspended when unobserved: changes do not trigger fetches.
      runInAction(() => userId.value = 3);
      expect(fetchCount, equals(2));
    });

    test('discards stale out-of-order completions', () async {
      final query = Observable('first');
      final completers = <String, Completer<String>>{};

      final search = ComputedAsync<String>(() {
        final q = query.value;
        final c = Completer<String>();
        completers[q] = c;
        return c.future;
      });

      final dispose = autorun((_) => search.value);
      expect(completers.keys, contains('first'));

      runInAction(() => query.value = 'second');
      expect(completers.keys, contains('second'));

      // Second completes FIRST.
      completers['second']!.complete('result-second');
      await Future<void>.delayed(Duration.zero);
      expect(search.value, equals('result-second'));
      expect(search.isFulfilled, isTrue);

      // Stale first request completes LATER and must be ignored.
      completers['first']!.complete('result-first');
      await Future<void>.delayed(Duration.zero);
      expect(search.value, equals('result-second'));
      expect(search.isFulfilled, isTrue);

      dispose();
    });

    test('keepPreviousValue: false resets value to initialValue while pending', () async {
      final page = Observable(1);
      final completers = <Completer<int>>[];

      final data = ComputedAsync<int>(
        () {
          page.value;
          final c = Completer<int>();
          completers.add(c);
          return c.future;
        },
        initialValue: -1,
        keepPreviousValue: false,
      );

      final dispose = autorun((_) => data.value);
      expect(data.value, equals(-1));

      completers[0].complete(100);
      await Future<void>.delayed(Duration.zero);
      expect(data.value, equals(100));

      runInAction(() => page.value = 2);
      expect(data.isPending, isTrue);
      expect(data.value, equals(-1));

      completers[1].complete(200);
      await Future<void>.delayed(Duration.zero);
      expect(data.value, equals(200));

      dispose();
    });

    test('supports debounce for reactive search', () {
      fakeAsync((async) {
        final query = Observable('a');
        final fetched = <String>[];

        final results = ComputedAsync<String>(
          () async {
            final q = query.value;
            fetched.add(q);
            return 'res:$q';
          },
          debounce: 300,
        );

        final dispose = autorun((_) => results.value);
        async.flushMicrotasks();
        expect(fetched, equals(['a']));
        expect(results.value, equals('res:a'));

        query.value = 'ab';
        async.elapse(const Duration(milliseconds: 150));
        query.value = 'abc';
        async.elapse(const Duration(milliseconds: 299));
        expect(fetched, equals(['a']));

        async.elapse(const Duration(milliseconds: 1));
        async.flushMicrotasks();
        expect(fetched, equals(['a', 'abc']));
        expect(results.value, equals('res:abc'));

        dispose();
      });
    });

    test('captures errors and invokes onError callback', () async {
      final trigger = Observable(0);
      Object? reportedError;

      final asyncVal = ComputedAsync<int>(
        () async {
          trigger.value;
          throw StateError('boom');
        },
        onError: (err, _) => reportedError = err,
      );

      final dispose = autorun((_) => asyncVal.status);
      await Future<void>.delayed(Duration.zero);

      expect(asyncVal.isRejected, isTrue);
      expect(asyncVal.error, isA<StateError>());
      expect(asyncVal.stackTrace, isNotNull);
      expect(reportedError, isA<StateError>());

      dispose();
    });

    test('refresh() forces immediate re-evaluation and dispose() prevents further updates', () async {
      var version = 0;
      final data = ComputedAsync<int>(
        () async => ++version,
        keepAlive: true,
      );

      await Future<void>.delayed(Duration.zero);
      expect(data.value, equals(1));

      await data.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(data.value, equals(2));

      data.dispose();
      expect(data.isDisposed, isTrue);
      expect(() => data.refresh(), throwsA(isA<MobXException>()));
    });
  });
}
