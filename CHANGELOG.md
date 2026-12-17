# Change Log

All notable changes to this project will be documented in this file.
See [Conventional Commits](https://conventionalcommits.org) for commit guidelines.

## 2026-12-17 (v2.8.0 / v2.5.0)

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`mobx` - `v2.8.0`](#mobx---v280)
 - [`flutter_mobx` - `v2.5.0`](#flutter_mobx---v250)

---

#### `mobx` - `v2.8.0`

 - **PERF**(mobx): fine-grained per-key `ObservableMap` & per-element `ObservableSet` tracking, single-observer fast path, flat indexed observer storage, zero-`Set` dependency binding, and zero-allocation `runInAction` / reaction effects.
 - **FEAT**(mobx): `Computed.requiresReaction` (#974), `Computed.onDispose` / `dispose()` (#860), reaction/autorun `debounce` + `cancelPending()` (#774, #874, #101), custom `equals` on collections, collection spy events (#885, #915), `ObservableQueue` (#887), and `ComputedAsync` (#711, #856).

#### `flutter_mobx` - `v2.5.0`

 - **FEAT**(flutter_mobx): `ObserverCustomPainter` for reactive canvas-only repaints (#908).
 - **PERF**(flutter_mobx): lazy & early-exit `Observer.debugConstructingStackFrame` parsing (#705).



## 2026-12-17

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`flutter_mobx` - `v2.4.1`](#flutter_mobx---v241)
 - [`mobx` - `v2.7.1`](#mobx---v271)
 - [`mobx_codegen` - `v2.8.1`](#mobx_codegen---v281)
 - [`mobx_lint` - `v1.2.1`](#mobx_lint---v121)

---

#### `flutter_mobx` - `v2.4.1`

 - **FIX**(flutter_mobx): mark `Observer` dirty immediately during `SchedulerPhase.transientCallbacks` and `SchedulerPhase.midFrameMicrotasks` (#1096).
 - **CHORE**: update package `homepage` URL to `https://mobx.vyuh.tech`.

#### `mobx` - `v2.7.1`

 - **CHORE**: update package `homepage` URL to `https://mobx.vyuh.tech`.
 - **DOCS**: fix Quick Start Guide links and reaction API documentation.

#### `mobx_codegen` - `v2.8.1`

 - **FIX**(mobx_codegen): allow analyzer 14 and restore wider dependency ranges (#1086).
 - **FIX**(mobx_codegen): apply first `null` write to nullable `late` observables (#1069).
 - **CHORE**: update package `homepage` URL to `https://mobx.vyuh.tech`.

#### `mobx_lint` - `v1.2.1`

 - **CHORE**: update package `homepage` URL to `https://mobx.vyuh.tech`.



## 2026-09-11

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`flutter_mobx` - `v2.4.0`](#flutter_mobx---v240)
 - [`mobx` - `v2.7.0`](#mobx---v270)
 - [`mobx_codegen` - `v2.8.0`](#mobx_codegen---v280)

---

#### `flutter_mobx` - `v2.4.0`

 - **REFACTOR**: simplify constructors and update analysis exclusions.
 - **FIX**: upgrade SDK to 3.7.0 and use multiple underscore wildcards for unused parametersFeature/annotations update (#1062).
 - **FEAT**: improve reactivity performance and correctness with a new documentation gallery.

#### `mobx` - `v2.7.0`

 - **FIX**(mobx): fix analyzer infos on beta channel (super parameters + collection contains) (#1081).
 - **FIX**: upgrade SDK to 3.7.0 and use multiple underscore wildcards for unused parametersFeature/annotations update (#1062).
 - **FEAT**: improve reactivity performance and correctness with a new documentation gallery.

#### `mobx_codegen` - `v2.8.0`

 - **FIX**: upgrade SDK to 3.7.0 and use multiple underscore wildcards for unused parametersFeature/annotations update (#1062).
 - **FIX**: fixing lints in tests.
 - **FEAT**: improve reactivity performance and correctness with a new documentation gallery.
 - **FEAT**: add support for analyzer 9.0.0 (#1065).



## 2026-01-08

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`mobx_codegen` - `v2.7.6`](#mobx_codegen---v276)

---

#### `mobx_codegen` - `v2.7.6`

 - **FEAT**: Add support for analyzer 9.0.0 by migrating to the Element API (from deprecated Element2 API) (#1065)
 - **FEAT**: require `analyzer: ^9.0.0` (#1065)

## 2025-12-28

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`mobx_codegen` - `v2.7.5`](#mobx_codegen---v275)

---

#### `mobx_codegen` - `v2.7.5`

 - Upgrading sdk and Analyzer fixes

 - **FIX**: fixing lints in tests.
 - **FIX**: package upgrades, analysis issue fixes.
 - **FIX**: error with code generation when file has unnamed extension (#1020).
 - **FIX**: make readonly work with computed (#710).
 - **FIX**: ObservableStream.listen() should also keep observable values updated (#708).
 - **FEAT**: add keepAlive to Computed (#976).
 - **FEAT**: support late observables (#973).
 - **FEAT**: Adds `useEquatable` for creating observables (#971).
 - **FEAT**: require `analyzer: ^5.12.0` (#934).
 - **FEAT**: Adds custom `equals` for creating observables. (#907).
 - **FEAT**: Adds support for annotations (#904).
 - **FEAT**: Allow use custom context (#770).


## 2025-12-28

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`mobx` - `v2.6.0`](#mobx---v260)

---

#### `mobx` - `v2.6.0`

 - Upgrading sdk and Analyzer fixes

 - **FIX**: update observableAlwaysNotEqual function signature to accept nullable Object parameters.
 - **FIX**: package upgrades, analysis issue fixes.
 - **FIX**: Observable.value setter (covariant) (#993).
 - **FIX**: stacktrace in computed (#988).
 - **FIX**: observableset and observablemap notify all listeners when one is added with fireimmediately true (#962).
 - **FIX**: revert #784 (#842).
 - **FIX**: ObservableStream.listen() should also keep observable values updated (#708).
 - **FIX**: Widgets failed to call super.dispose() (#334).
 - **FIX**: issue 62 (#64).
 - **FEAT**: add scheduler option to autorun and reaction (#979).
 - **FEAT**: add keepAlive to Computed (#976).
 - **FEAT**: Adds `useEquatable` for creating observables (#971).
 - **FEAT**: Adds custom `equals` for creating observables. (#907).
 - **FEAT**: Adds support for annotations (#904).
 - **FEAT**: Allow a custom equals parameter for ObservableStream (#771).
 - **FEAT**: Allow use custom context (#770).


## 2024-12-16

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`flutter_mobx` - `v2.3.0`](#flutter_mobx---v230)
 - [`mobx` - `v2.5.0`](#mobx---v250)
 - [`mobx_codegen` - `v2.7.0`](#mobx_codegen---v270)
 - [`mobx_examples` - `v1.1.0`](#mobx_examples---v110)
 - [`mobx_lint` - `v1.1.0`](#mobx_lint---v110)

---

#### `flutter_mobx` - `v2.3.0`

 - **REFACTOR**: export `MultiReactionBuilder` from `flutter_mobx.dart` (#946).
 - **FIX**: package upgrades, analysis issue fixes.
 - **FIX**: stacktrace in computed (#988).
 - **FIX**: If builder of Observer errors, further error LateInitializationError: Local 'built' has not been initialized. will happen in addition to the actual error, reducing developer experience #780.
 - **FIX**: Disable button Remove Completed, when the completed task is occult on screen. (#73).
 - **FEAT**: add `MultiReactionBuilder` widget (#917).

#### `mobx` - `v2.5.0`

 - **FIX**: package upgrades, analysis issue fixes.
 - **FIX**: Observable.value setter (covariant) (#993).
 - **FIX**: stacktrace in computed (#988).
 - **FIX**: observableset and observablemap notify all listeners when one is added with fireimmediately true (#962).
 - **FIX**: revert #784 (#842).
 - **FIX**: ObservableStream.listen() should also keep observable values updated (#708).
 - **FIX**: Widgets failed to call super.dispose() (#334).
 - **FIX**: issue 62 (#64).
 - **FEAT**: add scheduler option to autorun and reaction (#979).
 - **FEAT**: add keepAlive to Computed (#976).
 - **FEAT**: Adds `useEquatable` for creating observables (#971).
 - **FEAT**: Adds custom `equals` for creating observables. (#907).
 - **FEAT**: Adds support for annotations (#904).
 - **FEAT**: Allow a custom equals parameter for ObservableStream (#771).
 - **FEAT**: Allow use custom context (#770).

#### `mobx_codegen` - `v2.7.0`

 - **FIX**: package upgrades, analysis issue fixes.
 - **FIX**: error with code generation when file has unnamed extension (#1020).
 - **FIX**: make readonly work with computed (#710).
 - **FIX**: ObservableStream.listen() should also keep observable values updated (#708).
 - **FEAT**: add keepAlive to Computed (#976).
 - **FEAT**: support late observables (#973).
 - **FEAT**: Adds `useEquatable` for creating observables (#971).
 - **FEAT**: require `analyzer: ^5.12.0` (#934).
 - **FEAT**: Adds custom `equals` for creating observables. (#907).
 - **FEAT**: Adds support for annotations (#904).
 - **FEAT**: Allow use custom context (#770).

#### `mobx_examples` - `v1.1.0`

 - **FEAT**: Adds support for annotations (#904).

#### `mobx_lint` - `v1.1.0`

 - **FIX**: package upgrades, analysis issue fixes.
 - **FEAT**: add wrap with observer assist (#949).

