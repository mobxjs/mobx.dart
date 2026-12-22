# Collections that report change

Use an observable collection when adding, removing, replacing, or iterating entries should affect a consumer. Making a `List` field observable only tracks replacement of the list reference; it does not make a plain list's mutations observable.

```dart
final names = ObservableList<String>.of(['Ada']);
final scores = ObservableMap<String, int>.of({'Ada': 10});
final selected = ObservableSet<String>();
final stop = autorun((_) => print('${names.length}: ${scores['Ada']}'));
runInAction(() {
  names.add('Lin');
  scores['Ada'] = 12;
  selected.add('Lin');
});
stop();
```

## Pick the structure that represents your facts

`ObservableList` preserves order and duplicates. `ObservableMap` represents keyed values. `ObservableSet` represents unique membership. `ObservableQueue` wraps a `ListQueue` for reactive FIFO/LIFO queues (`addFirst`, `addLast`, `removeFirst`, `removeLast`). Their constructors and usual Dart collection operations appear in the [complete reference](/api/mobx-public). Reads and writes use the collection's reactive context.

## Fine-grained tracking in `ObservableMap` and `ObservableSet`

<img
  src="/images/mobx-fine-grained-collections.svg"
  alt="Fine-grained per-key ObservableMap and per-element ObservableSet tracking"
/>

`ObservableMap` maintains per-key atoms and `ObservableSet` maintains per-element atoms:

- **Point reads (`map[key]`, `map.containsKey(key)`, `set.contains(element)`)** subscribe only to that key or element. Mutating a different key or element does **not** invalidate unrelated observers.
- **Structural reads (`length`, `keys`, `values`, `entries`, iteration)** subscribe to structural changes (additions, removals, `clear()`), not in-place value updates on existing keys.
- **Safe store keys & elements**: Per-key and per-element atoms format primitives and enums by value and name all other objects by `runtimeType#identityHash`—never calling arbitrary `toString()` during tracking. That keeps `@store` instances (whose generated `toString()` reads observable fields) safe to use as map keys or set elements without introducing hidden dependencies.
- **Custom equality (`equals`) & comparators (`compare`)**: Pass `equals:` to `ObservableList`, `ObservableMap`, `ObservableSet`, or `ObservableQueue` to suppress redundant notifications when values compare equal. `ObservableMap.splayTreeMapFrom` and `ObservableSet.splayTreeSetFrom` with a custom `compare` (as well as `ObservableSet` with custom `equals`) automatically fall back to collection-level tracking so updates via compare-equivalent keys or elements always notify observers.
- Collection wrappers do not recursively convert nested objects into observables; put observable fields on nested item models when item-level fields also change.

```dart
final prices = ObservableMap<String, double>.of({'AAPL': 190.0, 'GOOG': 175.0});
final queue = ObservableQueue<String>.of(['job-1', 'job-2']);

// Only reacts when 'AAPL' changes — updating 'GOOG' does not re-run this reaction.
final stopPrice = autorun((_) => print('AAPL: ${prices['AAPL']}'));

runInAction(() {
  prices['GOOG'] = 178.0; // does NOT trigger stopPrice
  prices['AAPL'] = 192.5; // triggers stopPrice
  queue.addLast('job-3');
  queue.removeFirst();    // removes 'job-1'
});

stopPrice();
```

## Derive filtered views

```dart
final tasks = ObservableList<String>.of(['Write', 'Review']);
final completed = ObservableSet<String>();
final remaining = Computed(() =>
    tasks.where((task) => !completed.contains(task)).toList());
```

Return a derived snapshot when consumers need a stable result. Do not mutate a collection during its own iteration. Keep predicates in `removeWhere` and `retainWhere` pure; their invocation order is not a synchronization mechanism.

## Change listeners and spy events

`observe` returns a disposer and reports `ListChange`, `MapChange`, `SetChange`, or `QueueChange`. Their listener typedefs describe the callback shape. When `isSpyEnabled` is enabled on the `ReactiveContext`, collection mutations also emit typed `ObservableListSpyEvent`, `ObservableMapSpyEvent`, `ObservableSetSpyEvent`, and `ObservableQueueSpyEvent` records. These records are useful for bridges, DevTools, and audit adapters. Prefer computeds and reactions for application relationships: low-level listeners describe mutations, whereas reactions consume the resulting state.

```dart
final items = ObservableList<int>();
final stop = items.observe((change) => print(change));
runInAction(() => items.addAll([1, 2, 3]));
stop();
```

An action delays reactive effects until its outer batch ends. It is not a database transaction and does not roll back a partially completed collection operation after an exception. [Run the inventory example](/gallery/collections) to see one action coordinate a list, map, and set.
