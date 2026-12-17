import 'package:fake_async/fake_async.dart';
import 'package:mobx/mobx.dart';
import 'package:test/test.dart';

import 'util.dart';

void main() {
  testSetup();

  group('reaction with debounce', () {
    test('resets timer on rapid changes and fires once after pause', () {
      fakeAsync((async) {
        final query = Observable('');
        final delivered = <String>[];

        final dispose = reaction<String>(
          (_) => query.value,
          delivered.add,
          debounce: 300,
        );

        query.value = 'm';
        async.elapse(const Duration(milliseconds: 200));
        expect(delivered, isEmpty);

        query.value = 'mo';
        async.elapse(const Duration(milliseconds: 200));
        expect(delivered, isEmpty);

        query.value = 'mobx';
        async.elapse(const Duration(milliseconds: 299));
        expect(delivered, isEmpty);

        async.elapse(const Duration(milliseconds: 1));
        expect(delivered, equals(['mobx']));

        // Another burst after pause triggers a second debounced delivery.
        query.value = 'mobx.d';
        async.elapse(const Duration(milliseconds: 150));
        query.value = 'mobx.dart';
        async.elapse(const Duration(milliseconds: 300));
        expect(delivered, equals(['mobx', 'mobx.dart']));

        dispose();
      });
    });

    test('does not fire effect if value returns to original within window', () {
      fakeAsync((async) {
        final count = Observable(0);
        final delivered = <int>[];

        final dispose = reaction<int>(
          (_) => count.value,
          delivered.add,
          debounce: 200,
        );

        count.value = 1;
        async.elapse(const Duration(milliseconds: 100));
        count.value = 0;
        async.elapse(const Duration(milliseconds: 200));

        expect(delivered, isEmpty);
        dispose();
      });
    });

    test('cancelPending() interrupts pending debounce without disposing reaction', () {
      fakeAsync((async) {
        final search = Observable('');
        final delivered = <String>[];

        final disposer = reaction<String>(
          (_) => search.value,
          delivered.add,
          debounce: 500,
        );

        search.value = 'parks';
        async.elapse(const Duration(milliseconds: 250));

        // User switches category before debounce fires: cancel pending run.
        disposer.cancelPending();

        async.elapse(const Duration(milliseconds: 500));
        expect(delivered, isEmpty);

        // Reaction is still active for subsequent updates.
        search.value = 'cinemas';
        async.elapse(const Duration(milliseconds: 500));
        expect(delivered, equals(['cinemas']));

        disposer();
      });
    });

    test('cancelPending() also cancels pending delayed (throttled) reaction', () {
      fakeAsync((async) {
        final count = Observable(0);
        final delivered = <int>[];

        final disposer = reaction<int>(
          (_) => count.value,
          delivered.add,
          delay: 300,
        );

        count.value = 1;
        async.elapse(const Duration(milliseconds: 100));
        disposer.cancelPending();
        async.elapse(const Duration(milliseconds: 500));
        expect(delivered, isEmpty);

        count.value = 2;
        async.elapse(const Duration(milliseconds: 300));
        expect(delivered, equals([2]));

        disposer();
      });
    });

    test('dispose() during debounce cancels timer', () {
      fakeAsync((async) {
        final count = Observable(0);
        var calls = 0;

        final disposer = reaction<int>(
          (_) => count.value,
          (_) => calls++,
          debounce: 200,
        );

        count.value = 1;
        async.elapse(const Duration(milliseconds: 100));
        disposer();
        async.elapse(const Duration(milliseconds: 300));

        expect(calls, equals(0));
      });
    });

    test('asserts when combining debounce with delay or scheduler', () {
      final count = Observable(0);
      expect(
        () => reaction((_) => count.value, (_) {}, delay: 100, debounce: 100),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => autorun((_) => count.value, delay: 100, debounce: 100),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('autorun with debounce', () {
    test('runs immediately once, then debounces subsequent changes', () {
      fakeAsync((async) {
        final x = Observable(0);
        final seen = <int>[];

        final disposer = autorun((_) => seen.add(x.value), debounce: 250);
        expect(seen, equals([0]));

        x.value = 1;
        async.elapse(const Duration(milliseconds: 150));
        x.value = 2;
        async.elapse(const Duration(milliseconds: 150));
        expect(seen, equals([0]));

        async.elapse(const Duration(milliseconds: 100));
        expect(seen, equals([0, 2]));

        // cancelPending works for autorun too.
        x.value = 3;
        async.elapse(const Duration(milliseconds: 100));
        disposer.cancelPending();
        async.elapse(const Duration(milliseconds: 300));
        expect(seen, equals([0, 2]));

        x.value = 4;
        async.elapse(const Duration(milliseconds: 250));
        expect(seen, equals([0, 2, 4]));

        disposer();
      });
    });
  });
}
