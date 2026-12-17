import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_mobx/src/observer_widget_mixin.dart';
import 'package:mobx/mobx.dart' hide Listenable;
// ignore: implementation_imports
import 'package:mobx/src/core.dart' show ReactionImpl;

class _ObserverPainterNotifier extends ChangeNotifier {
  int _listenerCount = 0;
  VoidCallback? onDetached;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _listenerCount++;
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (_listenerCount > 0) {
      _listenerCount--;
      if (_listenerCount == 0) {
        onDetached?.call();
      }
    }
  }

  void notify() => notifyListeners();
}

/// A reactive [CustomPainter] that automatically tracks MobX observables read
/// inside [paintObserved] and repaints the canvas whenever they change—without
/// rebuilding the surrounding widget tree.
///
/// Use directly with Flutter's standard [CustomPaint] widget:
///
/// ```dart
/// class ProgressPainter extends ObserverCustomPainter {
///   ProgressPainter(this.progress);
///   final Observable<double> progress;
///
///   @override
///   void paintObserved(Canvas canvas, Size size) {
///     // Reading `progress.value` subscribes this painter to updates.
///     final width = size.width * progress.value;
///     canvas.drawRect(Rect.fromLTWH(0, 0, width, size.height), Paint());
///   }
/// }
/// ```
///
/// Or create an inline painter without subclassing via
/// [ObserverCustomPainter.builder]:
///
/// ```dart
/// CustomPaint(
///   painter: ObserverCustomPainter.builder((canvas, size) {
///     // Paint using observables directly
///   }),
/// )
/// ```
///
/// The internal MobX reaction is automatically disposed when [CustomPaint]
/// detaches or replaces this painter.
abstract class ObserverCustomPainter extends CustomPainter {
  ObserverCustomPainter({
    String? name,
    ReactiveContext? context,
    bool? warnWhenNoObservables,
    Listenable? repaint,
  }) : this._(
          _ObserverPainterNotifier(),
          name: name,
          context: context,
          warnWhenNoObservables: warnWhenNoObservables,
          externalRepaint: repaint,
        );

  ObserverCustomPainter._(
    this._notifier, {
    String? name,
    ReactiveContext? context,
    bool? warnWhenNoObservables,
    Listenable? externalRepaint,
  })  : _name = name,
        _context = context ?? mainContext,
        _warnWhenNoObservables = warnWhenNoObservables,
        super(
          repaint: externalRepaint == null
              ? _notifier
              : Listenable.merge([_notifier, externalRepaint]),
        ) {
    _notifier.onDetached = _disposeReaction;
  }

  /// Creates an [ObserverCustomPainter] backed by a callback [onPaint].
  factory ObserverCustomPainter.builder(
    void Function(Canvas canvas, Size size) onPaint, {
    String? name,
    ReactiveContext? context,
    bool? warnWhenNoObservables,
    Listenable? repaint,
    bool Function(ObserverCustomPainter oldDelegate)? shouldRepaint,
  }) =>
      _BuilderObserverCustomPainter(
        onPaint,
        name: name,
        context: context,
        warnWhenNoObservables: warnWhenNoObservables,
        repaint: repaint,
        shouldRepaintCallback: shouldRepaint,
      );

  final _ObserverPainterNotifier _notifier;
  final String? _name;
  final ReactiveContext _context;
  final bool? _warnWhenNoObservables;

  ReactionImpl? _reaction;
  bool _isDisposed = false;

  String getName() => _name ?? '$runtimeType';

  /// Convenience method to output debug logs.
  void log(String msg) => debugPrint(msg);

  /// Override to paint using MobX observables. Any observables read during this
  /// method are automatically tracked and will schedule a repaint on change.
  void paintObserved(Canvas canvas, Size size);

  ReactionImpl _ensureReaction() => _reaction ??= ReactionImpl(
        _context,
        _invalidate,
        name: getName(),
        onError: (e, _) {
          FlutterError.reportError(FlutterErrorDetails(
            library: 'flutter_mobx',
            exception: e,
            stack: e is Error ? e.stackTrace : null,
            context: ErrorDescription(
              'From reaction of ${getName()} of type $runtimeType.',
            ),
          ));
        },
      );

  void _invalidate() async {
    if (_isDisposed || _reaction == null) return;

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      await SchedulerBinding.instance.endOfFrame;
      if (_isDisposed || _reaction == null) return;
    }

    _notifier.notify();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_isDisposed) {
      paintObserved(canvas, size);
      return;
    }

    final reaction = _ensureReaction();
    reaction.track(() => paintObserved(canvas, size));

    if (enableWarnWhenNoObservables &&
        (_warnWhenNoObservables ?? true) &&
        !reaction.hasObservables) {
      log('No observables detected in paintObserved of ${reaction.name}');
    }
  }

  @override
  bool shouldRepaint(covariant ObserverCustomPainter oldDelegate) => false;

  void _disposeReaction() {
    _reaction?.dispose();
    _reaction = null;
  }

  /// Manually disposes the internal MobX reaction and notifier.
  ///
  /// Normally called automatically when detached from [CustomPaint], but can be
  /// called explicitly when painting outside a [CustomPaint] render object.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _disposeReaction();
    _notifier.dispose();
  }
}

class _BuilderObserverCustomPainter extends ObserverCustomPainter {
  _BuilderObserverCustomPainter(
    this._onPaint, {
    super.name,
    super.context,
    super.warnWhenNoObservables,
    super.repaint,
    bool Function(ObserverCustomPainter oldDelegate)? shouldRepaintCallback,
  }) : _shouldRepaintCallback = shouldRepaintCallback;

  final void Function(Canvas canvas, Size size) _onPaint;
  final bool Function(ObserverCustomPainter oldDelegate)?
      _shouldRepaintCallback;

  @override
  void paintObserved(Canvas canvas, Size size) => _onPaint(canvas, size);

  @override
  bool shouldRepaint(covariant ObserverCustomPainter oldDelegate) =>
      _shouldRepaintCallback?.call(oldDelegate) ?? false;
}
