# flutter_mobx

<a href="https://docs.flutter.dev/packages-and-plugins/favorites">
<img height="128" src="https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/flutter-favorite.png" alt="Flutter Favorite">
</a>
<br><br>

[![pub package](https://img.shields.io/pub/v/flutter_mobx.svg?label=flutter_mobx&color=1974c7&style=for-the-badge)](https://pub.dev/packages/flutter_mobx)
[![Build Status](https://img.shields.io/github/actions/workflow/status/mobxjs/mobx.dart/build.yml?branch=main&label=build&style=for-the-badge&logo=github)](https://github.com/mobxjs/mobx.dart/actions/workflows/build.yml)
[![Coverage Status](https://img.shields.io/codecov/c/github/mobxjs/mobx.dart/main.svg?style=for-the-badge&logo=codecov)](https://codecov.io/gh/mobxjs/mobx.dart)
[![Docs](https://img.shields.io/badge/docs-mobx.vyuh.tech-1974c7?style=for-the-badge)](https://mobx.vyuh.tech)
[![Join the chat on Discord](https://img.shields.io/badge/chat-discord-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/dNHY52k)

**Flutter bindings for [MobX.dart](https://pub.dev/packages/mobx)** — granular reactive widget rebuilds, zero-rebuild reactive `CustomPainter`, and declarative side-effect reactions.

> Full documentation & interactive Flutter examples: **[mobx.vyuh.tech](https://mobx.vyuh.tech)**

---

## Choosing the Right Primitive

![flutter_mobx Reactive Primitives](https://raw.githubusercontent.com/mobxjs/mobx.dart/main/docs/public/images/flutter-mobx-widgets.svg)

| Primitive | Use When You Want To… | Rebuilds Widget Tree? |
|---|---|---|
| **`Observer`** | Rebuild a small subtree automatically whenever tracked observables change. | Only the `Observer` |
| **`Observer.withBuiltChild`** | Rebuild a wrapper around a heavy static `child` widget without rebuilding `child`. | Only the `Observer` builder |
| **`ObserverCustomPainter`** | Repaint a `CustomPaint` canvas directly when observables change (charts, gauges, games). | **No** (canvas repaint only!) |
| **`ReactionBuilder` / `MultiReactionBuilder`** | Run side effects (snackbars, dialogs, navigation) in response to observable changes with automatic disposal. | **No** |
| **`StatelessObserverWidget` / `StatefulObserverWidget`** | Create reusable reactive widget classes without nesting an extra `Observer`. | Only that widget |

---

## Quick Start with `Observer`

`Observer` tracks every observable read inside its `builder` and rebuilds automatically whenever any of them change:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';

class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  final _count = Observable(0);

  void _increment() => runInAction(() => _count.value++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MobX Counter')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('You have pushed the button this many times:'),
            Observer(
              builder: (_) => Text(
                '${_count.value}',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}
```

### Preserving Static Subtrees with `Observer.withBuiltChild`

When part of the subtree inside an `Observer` does not depend on observables, pass it as `child` so Flutter reuses the exact same widget instance across rebuilds:

```dart
Observer.withBuiltChild(
  builder: (context, child) => Opacity(
    opacity: store.opacity,
    child: child,
  ),
  child: const ExpensiveStaticSubtree(),
)
```

---

## Canvas-Only Reactivity with `ObserverCustomPainter`

`ObserverCustomPainter` hooks directly into Flutter's `CustomPainter(repaint: ...)` pipeline. Observables read inside `paintObserved` trigger `markNeedsPaint()` directly on `RenderCustomPaint` — **zero widget rebuilds and zero layout passes** — and the internal MobX reaction automatically disposes when `CustomPaint` detaches or swaps painters.

### Inline Builder

```dart
CustomPaint(
  size: const Size(200, 200),
  painter: ObserverCustomPainter.builder((canvas, size) {
    final radius = store.radius; // Tracked automatically
    canvas.drawCircle(
      size.center(Offset.zero),
      radius,
      Paint()..color = const Color(0xFF1974C7),
    );
  }),
)
```

### Subclassing (with optional external `repaint` `Listenable`)

```dart
class ProgressRingPainter extends ObserverCustomPainter {
  ProgressRingPainter(this.store, {super.repaint});

  final ProgressStore store;

  @override
  void paintObserved(Canvas canvas, Size size) {
    final sweep = 2 * 3.14159 * store.progress;
    // Draw arc using `sweep`...
  }
}
```

---

## Declarative Side Effects with `ReactionBuilder`

Use `ReactionBuilder` (or `MultiReactionBuilder`) to trigger one-off UI side effects like showing a `SnackBar`, opening a dialog, or navigating — without writing `initState`/`dispose` boilerplate:

```dart
ReactionBuilder(
  builder: (context) => reaction(
    (_) => store.errorMessage,
    (String? message) {
      if (message != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    },
  ),
  child: const MyScreenBody(),
)
```

Combine multiple reactions cleanly with `MultiReactionBuilder`:

```dart
MultiReactionBuilder(
  builders: [
    (context) => reaction((_) => store.toast, (msg) => showToast(context, msg)),
    (context) => when((_) => store.isLoggedOut, () => navigateToLogin(context)),
  ],
  child: const HomeContent(),
)
```

---

## Reusable Reactive Widgets

For custom widgets that should always be reactive without wrapping their body in `Observer`, subclass `StatelessObserverWidget` or `StatefulObserverWidget` (or mix in `ObserverWidgetMixin` / `ObserverElementMixin`):

```dart
class UserBadge extends StatelessObserverWidget {
  const UserBadge({super.key, required this.store});

  final UserStore store;

  @override
  Widget build(BuildContext context) => Text(store.displayName);
}
```

---

## Frame Lifecycle & Animation Safety

`Observer` and `ObserverCustomPainter` respect Flutter's `SchedulerPhase` lifecycle:

- **`idle`**, **`transientCallbacks`** (`Ticker` / `AnimationController` ticks), **`midFrameMicrotasks`**, and **`postFrameCallbacks`**: mark dirty **immediately** so animation and ticker-driven observable updates render in the **same frame** with zero frame lag.
- **`persistentCallbacks`** (active build / layout / paint): safely defer `markNeedsBuild()` / repaint until `SchedulerBinding.instance.endOfFrame`, preventing `setState() or markNeedsBuild() called during build` errors.

---

## Debugging & Configuration

- **No-observables warning**: In debug mode, `Observer` and `ObserverCustomPainter` log a hint if no observables were tracked during build/paint. Disable per widget via `warnWhenNoObservables: false`, or globally via:
  ```dart
  enableWarnWhenNoObservables = false;
  ```
- **Caller stack frames in debug names**: `Observer` lazily captures the constructing stack frame in debug mode (only parsed when `getName()` is actually read, avoiding rebuild overhead). Disable globally with:
  ```dart
  debugAddStackTraceInObserverName = false;
  ```

More examples: **[mobx.vyuh.tech/gallery](https://mobx.vyuh.tech/gallery)** · **[`mobx_examples`](https://github.com/mobxjs/mobx.dart/tree/main/mobx_examples)**
