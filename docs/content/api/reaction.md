---
title: Reactions
---

# Reactions


<img
  src="/images/mobx-reactive-flow.svg"
  alt="MobX Reactive Flow: Actions mutate Observables, which update Computed and ComputedAsync derivations and trigger Reactions"
/>

The **MobX triad** is completed when we add **Reactions** into the mix. Having
reactions is what triggers the reactivity in the system. A reaction implicitly
tracks all the observables which are being used and then re-executes its logic
whenever the depending-observables change.

:::info Computed, a reaction?

Technically, a computed is also a reaction, aka **Derivation**, as it depends on
other observables or computeds. The only difference between a regular `Reaction`
and `Computed` is that the former does not produce any value. Computeds are
mostly read-only observables that derive their value from other observables.

:::

Reactions, or Derivations come in few flavors: `autorun`, `reaction`, `when` and
of course the Flutter Widget: `Observer`. All of these variations take a
function that is tracked for any observables. When the tracked observables
change, the function is re-executed. This simple behavior is the defining
characteristic of a reaction. Note that there is no explicit subscription or
wiring needed. Reactions also return a _disposer-function_ (`ReactionDisposer`)
that can be invoked to pre-maturely dispose a reaction.

## autorun

#### `ReactionDisposer autorun(Function(Reaction) fn, {String? name, int? delay, int? debounce, ReactiveContext? context, Timer Function(void Function())? scheduler, void Function(Object, Reaction)? onError})`

Runs the reaction immediately and also on any change in the observables used
inside `fn`.

**Optional parameters:**
- **`name`**: Debug name for this reaction
- **`delay`**: Number of milliseconds to throttle the effect function (fixed window). Cannot be combined with `debounce` or `scheduler`.
- **`debounce`**: Number of milliseconds to debounce re-runs (trailing edge: resets on every change and runs only after mutations settle). Cannot be combined with `delay` or `scheduler`.
- **`context`**: The `ReactiveContext` to use. By default the `mainContext` is used.
- **`scheduler`**: Set a custom scheduler to determine how re-running the autorun function should be scheduled. It takes a function that should be invoked at some point in the future.
- **`onError`**: Handles exceptions thrown inside the reaction. Without it, exceptions are not rethrown: they are reported to the spy and to handlers registered with `ReactiveContext.onReactionError()`. Set `disableErrorBoundaries` in `ReactiveConfig` to rethrow them instead.

```dart
import 'package:mobx/mobx.dart';

final greeting = Observable('Hello World');

final dispose = autorun((_){
  print(greeting.value);
});

greeting.value = 'Hello MobX';

// Done with the autorun()
dispose();


// Prints:
// Hello World
// Hello MobX
```

## reaction

#### `ReactionDisposer reaction<T>(T Function(Reaction) fn, void Function(T) effect, {String? name, int? delay, int? debounce, bool? fireImmediately, EqualityComparer<T>? equals, ReactiveContext? context, Timer Function(void Function())? scheduler, void Function(Object, Reaction)? onError})`

Monitors the observables used inside the `fn()` tracking function and runs the
`effect()` when the tracking function returns a different value. Only the
observables inside `fn()` are tracked.

**Optional parameters:**
- **`name`**: Debug name for this reaction
- **`delay`**: Number of milliseconds to throttle the effect function (fixed window). Cannot be combined with `debounce` or `scheduler`.
- **`debounce`**: Number of milliseconds to debounce the effect (trailing edge: resets on every change and runs after mutations settle). Cannot be combined with `delay` or `scheduler`.
- **`fireImmediately`**: If true, invokes the effect immediately without waiting for the `fn` to change its value.
- **`equals`**: Custom equality function to override the default comparison for the value returned by `fn`.
- **`context`**: The `ReactiveContext` to use. By default the `mainContext` is used.
- **`scheduler`**: Set a custom scheduler to determine how re-running the reaction should be scheduled. It takes a function that should be invoked at some point in the future.
- **`onError`**: Handles exceptions thrown inside the reaction. Without it, exceptions are not rethrown: they are reported to the spy and to handlers registered with `ReactiveContext.onReactionError()`. Set `disableErrorBoundaries` in `ReactiveConfig` to rethrow them instead.

```dart
import 'package:mobx/mobx.dart';

final greeting = Observable('Hello World');

final dispose = reaction((_) => greeting.value, (msg) => print(msg));

greeting.value = 'Hello MobX'; // Cause a change

// Done with the reaction()
dispose();


// Prints:
// Hello MobX
```

## when

#### `ReactionDisposer when(bool Function(Reaction) predicate, void Function() effect, {String? name, ReactiveContext? context, int? timeout, int? debounce, void Function(Object, Reaction)? onError})`

Monitors the observables used inside `predicate()` and runs the `effect()`
_when_ it returns `true`. After the `effect()` is run, `when` automatically
disposes itself. So you can think of _when_ as a _one-time_ `reaction`. You can
also dispose `when()` pre-maturely.

**Optional parameters:**
- **`name`**: Debug name for this reaction
- **`context`**: The `ReactiveContext` to use. By default the `mainContext` is used.
- **`timeout`**: Number of milliseconds to wait for the predicate to become true. If the timeout elapses first, `when` disposes itself and raises a `MobXException`, which is passed to `onError` if set, or otherwise thrown asynchronously (not catchable around the `when(...)` call).
- **`debounce`**: Number of milliseconds the predicate check is debounced before evaluating and firing `effect`.
- **`onError`**: Handles exceptions thrown inside the reaction. Without it, exceptions are not rethrown: they are reported to the spy and to handlers registered with `ReactiveContext.onReactionError()`. Set `disableErrorBoundaries` in `ReactiveConfig` to rethrow them instead.

```dart
import 'package:mobx/mobx.dart';

final greeting = Observable('Hello World');

final dispose = when((_) => greeting.value == 'Hello MobX', () => print('Someone greeted MobX'));

greeting.value = 'Hello MobX'; // Causes a change, runs effect and disposes


// Prints:
// Someone greeted MobX
```

## asyncWhen

#### `Future<void> asyncWhen(bool Function(Reaction) predicate, {String? name, int? timeout, ReactiveContext? context})`

Similar to `when` but returns a `Future`, which is fulfilled when the
`predicate()` returns _true_. This is a convenient way of waiting for the
`predicate()` to turn `true`.

**Optional parameters:**
- **`name`**: Debug name for this reaction
- **`timeout`**: Number of milliseconds to wait for the predicate to become true. If the timeout elapses first, the returned `Future` completes with a `MobXException`.
- **`context`**: The `ReactiveContext` to use. By default the `mainContext` is used.

```dart
final completed = Observable(false);

void waitForCompletion() async {
  await asyncWhen((_) => completed.value);

  print('Completed');
}
```

## Debouncing and `cancelPending()`

Use `debounce` when you want a reaction to wait until rapid edits settle (for example, search-as-you-type or auto-save). Call `disposer.cancelPending()` to drop a queued delayed or debounced timer without disposing the reaction itself:

```dart
final query = Observable('');

final stop = reaction<String>(
  (_) => query.value,
  (q) => search(q),
  debounce: 300,
);

runInAction(() => query.value = 'm');
runInAction(() => query.value = 'mo');
runInAction(() => query.value = 'mobx');
// Fires once, 300ms after the last change, with 'mobx'.

// Cancel any queued timer if the user clears the input, while keeping the reaction alive:
stop.cancelPending();
```

## Custom Scheduler Example

You can use a custom scheduler with `autorun()` and `reaction()` to control when the reaction should be re-executed. This is useful when you want to defer or batch reaction executions.

```dart
import 'dart:async';
import 'package:mobx/mobx.dart';

final counter = Observable(0);

// Custom scheduler that batches updates
Timer customScheduler(void Function() fn) {
  return Timer(Duration(milliseconds: 100), fn);
}

final dispose = autorun(
  (_) {
    print('Counter: ${counter.value}');
  },
  scheduler: customScheduler,
);

// These rapid changes will be batched
counter.value = 1;
counter.value = 2;
counter.value = 3;

// Only the final value will be printed after the scheduler delay
// Prints:
// Counter: 0 (immediate)
// Counter: 3 (after 100ms delay)
```
