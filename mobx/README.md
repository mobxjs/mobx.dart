# mobx

<a href="https://docs.flutter.dev/packages-and-plugins/favorites">
<img height="128" src="https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/flutter-favorite.png" alt="Flutter Favorite">
</a>
<br><br>

[![pub package](https://img.shields.io/pub/v/mobx.svg?label=mobx&color=1974c7&style=for-the-badge)](https://pub.dev/packages/mobx)
[![Build Status](https://img.shields.io/github/actions/workflow/status/mobxjs/mobx.dart/build.yml?branch=main&label=build&style=for-the-badge&logo=github)](https://github.com/mobxjs/mobx.dart/actions/workflows/build.yml)
[![Coverage Status](https://img.shields.io/codecov/c/github/mobxjs/mobx.dart/main.svg?style=for-the-badge&logo=codecov)](https://codecov.io/gh/mobxjs/mobx.dart)
[![Docs](https://img.shields.io/badge/docs-mobx.vyuh.tech-1974c7?style=for-the-badge)](https://mobx.vyuh.tech)
[![Join the chat on Discord](https://img.shields.io/badge/chat-discord-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/dNHY52k)

![MobX.dart](https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/mobx.png)

**MobX for Dart and Flutter** — Transparent Functional Reactive Programming (TFRP) with automatic dependency tracking, glitch-free 2-phase change propagation, fine-grained reactive collections, and full Dart Native + WebAssembly (Wasm) support.

> Documentation, interactive Flutter gallery, and guides: **[mobx.vyuh.tech](https://mobx.vyuh.tech)**

---

## Table of Contents

- [Mental Model & Core Vocabulary](#mental-model--core-vocabulary)
- [Observables & Stores](#observables--stores)
- [Computed Values](#computed-values)
- [Actions & Batching](#actions--batching)
- [Reactive Collections (Fine-Grained)](#reactive-collections-fine-grained)
- [Reactive Async (`ComputedAsync`, `ObservableFuture`, `ObservableStream`)](#reactive-async)
- [Reactions, Debounce & Scheduling](#reactions-debounce--scheduling)
- [Policies & Spying](#policies--spying)
- [Performance & Architecture](#performance--architecture)
- [Companion Packages](#companion-packages)

---

## Mental Model & Core Vocabulary

![MobX.dart Reactive Dataflow](https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/mobx-reactive-flow.svg)

MobX models your application as a **unidirectional reactive graph**: you mutate **Observables** inside **Actions**, **Computed** values derive and cache state automatically, and **Reactions** (including Flutter's `Observer` and `ObserverCustomPainter`) stay in sync without manual streams, `ChangeNotifier` wiring, or subscriptions.

| Concept | Role in the Reactive Graph | Key APIs |
|---|---|---|
| **Atom** | The lowest-level reactive unit that reports reads (`reportObserved`) and writes (`reportChanged`), with `onObserved` / `onUnobserved` lifecycle hooks. | `Atom` |
| **Observable** | Core mutable state. Automatically registers itself as a dependency whenever read inside a tracked context. | `Observable<T>`, `@observable`, `@readonly` |
| **Computed** | Pure derived state cached by MobX. Lazy, glitch-free, and automatically suspends when unobserved. | `Computed<T>`, `@computed`, `ComputedAsync<T>` |
| **Action** | Semantic state mutation boundary. Batches all writes atomically so reactions run once when the outermost action completes. | `runInAction`, `@action`, `Action`, `AsyncAction`, `transaction` |
| **Reaction** | Side-effect observer that tracks observables read during execution and re-runs automatically on change. | `autorun`, `reaction`, `when`, `asyncWhen`, `Observer` |
| **ReactiveContext** | Runtime engine owning dependency tracking, batching, policies (`ReactiveConfig`), and `spy` listeners. | `mainContext`, `ReactiveContext`, `ReactiveConfig` |

> **Core rule:** *Anything that can be derived from application state should be derived automatically.*

---

## Observables & Stores

### Standalone Observables (zero codegen)

```dart
import 'package:mobx/mobx.dart';

final counter = Observable(0);

final dispose = autorun((_) {
  print('Count: ${counter.value}');
}); // Prints: Count: 0

runInAction(() => counter.value++); // Prints: Count: 1

dispose();
```

### Annotated Stores (with [`mobx_codegen`](https://pub.dev/packages/mobx_codegen))

```dart
import 'package:mobx/mobx.dart';

part 'counter.g.dart';

class Counter = CounterBase with _$Counter;

abstract class CounterBase with Store {
  @observable
  int value = 0;

  @readonly
  String _status = 'idle';

  @computed
  bool get isEven => value.isEven;

  @action
  void increment() {
    value++;
    _status = 'incremented';
  }
}
```

Use `@readonly` on private fields to generate a public read-only getter while keeping mutations private to the store. See the [Observables guide](https://mobx.vyuh.tech/api/observable) for `@alwaysNotify`, `@MakeObservable(equals: ...)`, and deep equality options.

---

## Computed Values

A `Computed<T>` caches its result and only recomputes when an underlying dependency genuinely changes (verified via 2-phase `possiblyStale` → `stale` propagation):

```dart
final firstName = Observable('Ada');
final lastName = Observable('Lovelace');

final fullName = Computed(() => '${firstName.value} ${lastName.value}');
```

### Guarding Expensive Computeds & Disposing Derived Resources

- **`requiresReaction`**: Throws a `MobXException` if read outside a reactive context (where caching would be bypassed). Set per-computed or globally on `ReactiveConfig(requiresReaction: true)`.
- **`onDispose` & `dispose()`**: Automatically releases heavyweight derived objects (such as `ui.Image`, controllers, or handles) whenever the computed produces a new value, suspends after losing all observers, or is explicitly disposed.
- **`keepAlive`**: Keeps the cached value alive even with zero observers; call `dispose()` when finished to clean up dependencies and trigger `onDispose`.
- **`equals`**: Supply a custom `EqualityComparer<T>` to suppress downstream notifications when values are logically equivalent.

```dart
final renderedBitmap = Computed<Bitmap>(
  () => renderExpensiveBitmap(layers.value),
  requiresReaction: true,
  onDispose: (oldBitmap) => oldBitmap.dispose(),
);
```

---

## Actions & Batching

Actions group state mutations into an atomic batch. Nested actions flush reactions only when the outermost action finishes:

```dart
runInAction(() {
  firstName.value = 'Grace';
  lastName.value = 'Hopper';
  // Reactions observing `fullName` run ONCE with "Grace Hopper".
});
```

Asynchronous `@action` methods automatically wrap each continuation step in an action while preserving the caller's `Zone` (including guarded error zones like `runZonedGuarded`):

```dart
@action
Future<void> loadProfile(String id) async {
  isLoading = true;
  profile = await api.fetchProfile(id);
  isLoading = false;
}
```

---

## Reactive Collections (Fine-Grained)

MobX ships reactive drop-in replacements for Dart's core collections, all supporting custom `equals` comparators, `.asObservable()` extensions, `observe(...)` listeners, `nonObservableInner`, and `spy` events:

- **`ObservableList<T>`** — linear-time `removeWhere`/`retainWhere` compaction and live `cast<R>()` views.
- **`ObservableMap<K, V>`** — **per-key lazy `Atom` tracking**: reading `map[key]` or `map.containsKey(key)` subscribes only to that key (auto-cleaned on `onUnobserved`).
- **`ObservableSet<T>`** — **per-element lazy `Atom` tracking**: reading `set.contains(item)` or `set.lookup(item)` subscribes only to that element.
- **`ObservableQueue<T>`** — reactive FIFO/deque `Queue<T>` with `addFirst`, `addLast`, `removeFirst`, `removeLast`, and `Queue.asObservable()`.

![Fine-Grained Collection Tracking](https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/mobx-fine-grained-collections.svg)

```dart
final users = ObservableMap<String, User>.of(
  initialUsers,
  equals: (a, b) => a?.updatedAt == b?.updatedAt,
);

// Only re-runs when `users['42']` changes — updating `users['99']` does NOT trigger this.
final dispose = autorun((_) => print(users['42']?.name));

final jobQueue = ObservableQueue<String>.of(['sync', 'index']);
```

---

## Reactive Async

MobX provides three reactive async building blocks:

| Primitive | Best For |
|---|---|
| **`ComputedAsync<T>`** / `computedAsync()` | Deriving async data from observables (reactive search, dependent fetches, isolate work) with built-in stale-response cancellation, `keepPreviousValue`, and `debounce`. |
| **`ObservableFuture<T>`** | Tracking a single `Future`'s reactive `status` (`pending` / `fulfilled` / `rejected`), `value`, and `error`. |
| **`ObservableStream<T>`** | Turning a Dart `Stream<T>` into a reactive `status`, `value`, and `error` with optional `cancelOnError`. |

![ComputedAsync Lifecycle](https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/mobx-computed-async.svg)

```dart
final query = Observable('');

final searchResults = computedAsync<List<String>>(
  () {
    // Synchronous reads before the first `await` are tracked automatically:
    final q = query.value;
    return api.search(q);
  },
  initialValue: const [],
  keepPreviousValue: true, // Keep showing previous results while loading
  debounce: 300,           // Wait 300ms after typing pauses
);

// Observe `searchResults.value`, `searchResults.isPending`, `searchResults.error`
// Stale out-of-order responses are automatically discarded.
```

---

## Reactions, Debounce & Scheduling

| Reaction | Runs Immediately? | Auto-Disposes? | Typical Use Case |
|---|---|---|---|
| `autorun(fn)` | Yes | No | Logging, syncing derived state, continuous effects |
| `reaction(track, effect)` | Optional (`fireImmediately`) | No | Side effects when a tracked expression changes |
| `when(predicate, effect)` | Only if initially `true` | Yes (once `true`) | One-shot triggers (e.g. redirect once logged in) |
| `asyncWhen(predicate)` | Resolves immediately if `true` | Yes | `await`ing a reactive condition inside `async` code |

### Debounce vs Throttle (`delay`) & `cancelPending()`

- **`debounce`** *(ms)*: Resets the timer on every change — fires only after changes pause for the window (ideal for search inputs and auto-save).
- **`delay`** *(ms)*: Throttles — fires at most once per interval while changes continue.
- **`disposer.cancelPending()`**: Interrupts a pending debounced or delayed execution **without disposing the reaction**, so future changes still trigger normally.

```dart
final query = Observable('');

final disposer = reaction<String>(
  (_) => query.value,
  (q) => fetchSuggestions(q),
  debounce: 300,
);

// Cancel an in-flight debounce (e.g. user cleared/switched filter) while keeping the reaction active:
disposer.cancelPending();

// Permanently stop the reaction when done:
disposer();
```

---

## Policies & Spying

Configure strict invariants and inspect every mutation, action, reaction, and collection change via `ReactiveConfig` and `spy`:

```dart
mainContext.config = mainContext.config.clone(
  writePolicy: ReactiveWritePolicy.observed, // Enforce mutations inside actions
  requiresReaction: false,                   // Set true to forbid uncached Computed reads
  isSpyEnabled: true,
);

final disposeSpy = mainContext.spy((event) {
  if (event is ObservableMapSpyEvent) {
    print('Map ${event.name} ${event.operation.name} [${event.key}] -> ${event.newValue}');
  }
});
```

Collection spy events include `ObservableListSpyEvent`, `ObservableMapSpyEvent`, `ObservableSetSpyEvent`, and `ObservableQueueSpyEvent` alongside `ObservableValueSpyEvent`, `ComputedValueSpyEvent`, `ActionSpyEvent`, and `ReactionSpyEvent`.

---

## Performance & Architecture

MobX 2.8 is engineered for low-overhead reactive graphs on both **Dart Native** and **Dart WebAssembly (Wasm)**:

- **2-phase change propagation** (`possiblyStale` → `stale`) avoids redundant recomputations in diamond and deep dependency graphs.
- **Single-observer fast path & flat indexed observer storage** eliminate `Set` allocations and iterator overhead on hot propagation paths.
- **Zero-`Set` dependency reconciliation** reuses stable dependency arrays and reconciles dynamic graphs in linear time using monotonic stamps.
- **Fine-grained `ObservableMap` & `ObservableSet` tracking** turns `O(N)` collection fan-out into `O(1)` per-key/per-element notifications (100x+ faster on large observed collections).
- **Linear-time list filtering** (`removeWhere` / `retainWhere`) and zero-allocation `runInAction` when spy is disabled.

Benchmarks and methodology live in [`mobx/benchmark/`](https://github.com/mobxjs/mobx.dart/tree/main/mobx/benchmark).

---

## Companion Packages

| Package | Description |
|---|---|
| **[`flutter_mobx`](https://pub.dev/packages/flutter_mobx)** | `Observer`, `Observer.withBuiltChild`, `ObserverCustomPainter`, `ReactionBuilder`, `MultiReactionBuilder`, and observer widget base classes for Flutter. |
| **[`mobx_codegen`](https://pub.dev/packages/mobx_codegen)** | Code generator for `@observable`, `@readonly`, `@computed`, `@action`, and `@StoreConfig`. |
| **[`mobx_lint`](https://pub.dev/packages/mobx_lint)** | IDE assists and lints for MobX & Flutter (`Wrap with Observer`). |

### Go Deeper

- Official docs & live Flutter gallery: **[mobx.vyuh.tech](https://mobx.vyuh.tech)**
- Book: [MobX Quick Start Guide](https://www.packtpub.com/en-us/product/mobx-quick-start-guide-9781789344837) — concepts apply 100% to Dart and Flutter.
- Community: [GitHub Issues](https://github.com/mobxjs/mobx.dart/issues) · [Discord](https://discord.gg/dNHY52k)
