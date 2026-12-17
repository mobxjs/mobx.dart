import 'package:mobx/mobx.dart';
import 'package:test/test.dart';

import 'util.dart';

void main() {
  testSetup();

  group('Computed.requiresReaction', () {
    test('throws when read outside reactive context if requiresReaction is true', () {
      final x = Observable(1);
      final doubled = Computed(() => x.value * 2, requiresReaction: true);

      expect(() => doubled.value, throwsA(isA<MobXException>()));
    });

    test('succeeds inside autorun, reaction, and parent Computed', () {
      final x = Observable(3);
      final doubled = Computed(() => x.value * 2, requiresReaction: true);
      final quadrupled = Computed(() => doubled.value * 2);

      int? seen;
      final dispose = autorun((_) {
        seen = quadrupled.value;
      });
      expect(seen, equals(12));

      // Also readable directly while actively observed.
      expect(doubled.value, equals(6));

      runInAction(() => x.value = 5);
      expect(seen, equals(20));

      dispose();
      // Once unobserved again, reading outside a reaction throws.
      expect(() => doubled.value, throwsA(isA<MobXException>()));
    });

    test('allowed when keepAlive is true', () {
      final x = Observable(4);
      final doubled = Computed(
        () => x.value * 2,
        requiresReaction: true,
        keepAlive: true,
      );

      expect(doubled.value, equals(8));
      doubled.dispose();
    });

    test('respects global ReactiveConfig.requiresReaction and per-computed override', () {
      final context = ReactiveContext(
        config: ReactiveConfig(requiresReaction: true),
      );
      final x = Observable(2, context: context);
      final strict = Computed(() => x.value + 1, context: context);
      final optOut = Computed(
        () => x.value + 2,
        context: context,
        requiresReaction: false,
      );

      expect(() => strict.value, throwsA(isA<MobXException>()));
      expect(optOut.value, equals(4));

      int? observed;
      final d = autorun((_) => observed = strict.value, context: context);
      expect(observed, equals(3));
      d();
    });
  });

  group('Computed.onDispose and dispose()', () {
    test('disposes previous value on recompute and final value on suspend', () {
      final source = Observable(1);
      final disposed = <String>[];
      final computed = Computed<String>(
        () => 'res-${source.value}',
        onDispose: disposed.add,
      );

      String? latest;
      final d = autorun((_) => latest = computed.value);
      expect(latest, equals('res-1'));
      expect(disposed, isEmpty);

      runInAction(() => source.value = 2);
      expect(latest, equals('res-2'));
      expect(disposed, equals(['res-1']));

      // Disposing the last observer suspends the computed and disposes res-2.
      d();
      expect(disposed, equals(['res-1', 'res-2']));
    });

    test('does not invoke onDispose when equality suppresses change', () {
      final source = Observable(1);
      final disposed = <int>[];
      final parity = Computed<int>(
        () => source.value % 2,
        onDispose: disposed.add,
      );

      final d = autorun((_) => parity.value);
      runInAction(() => source.value = 3); // same parity (1)
      expect(disposed, isEmpty);

      runInAction(() => source.value = 4); // parity changes 1 -> 0
      expect(disposed, equals([1]));

      d();
      expect(disposed, equals([1, 0]));
    });

    test('explicit dispose() cleans up keepAlive computed and invokes onDispose', () {
      final source = Observable(10);
      final disposed = <int>[];
      var computeCount = 0;

      final kept = Computed<int>(
        () {
          computeCount++;
          return source.value * 10;
        },
        keepAlive: true,
        onDispose: disposed.add,
      );

      expect(kept.value, equals(100));
      expect(computeCount, equals(1));
      expect(disposed, isEmpty);

      runInAction(() => source.value = 20);
      expect(kept.value, equals(200));
      expect(disposed, equals([100]));

      kept.dispose();
      expect(disposed, equals([100, 200]));
      expect(source.hasObservers, isFalse);

      // Calling dispose() again is a no-op.
      kept.dispose();
      expect(disposed, equals([100, 200]));
    });

    test('handles nullable computed values and runs onDispose untracked', () {
      final source = Observable<int?>(null);
      final unrelated = Observable(99);
      final disposed = <int?>[];

      final computed = Computed<int?>(
        () => source.value,
        onDispose: (v) {
          // Reading an observable inside onDispose must not add dependencies.
          unrelated.value;
          disposed.add(v);
        },
      );

      final d = autorun((_) => computed.value);
      runInAction(() => source.value = 1);
      expect(disposed, equals([null]));
      expect(unrelated.hasObservers, isFalse);

      d();
      expect(disposed, equals([null, 1]));
    });
  });
}
