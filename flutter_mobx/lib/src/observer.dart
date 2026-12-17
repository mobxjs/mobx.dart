// ignore_for_file:implementation_imports
import 'package:flutter/widgets.dart';
import 'package:flutter_mobx/src/stateless_observer_widget.dart';

/// `true` if a stack frame indicating where an [Observer] was created should be
/// included in its name. This is useful during debugging to identify the source
/// of warnings or errors.
///
/// Note that stack frames are only included in debug builds.
bool debugAddStackTraceInObserverName = true;

/// A [StatelessObserverWidget] that delegate its [build] method to [builder].
///
/// See also:
///
/// - [Builder], which is the same thing but for [StatelessWidget] instead.
class Observer extends StatelessObserverWidget {
  // ignore: prefer_const_constructors_in_immutables
  Observer({
    super.key,
    required this.builder,
    super.name,
    super.warnWhenNoObservables,
  }) : _debugConstructingStackTrace = _captureDebugStackTrace();

  /// Observer which excludes the child branch from being rebuilt
  ///
  /// - [builder] is a builder function with a child widget as a parameter;
  ///
  /// - [child] is the widget to pass to the [builder] function.
  // ignore: prefer_const_constructors_in_immutables
  Observer.withBuiltChild({
    super.key,
    required Widget Function(BuildContext, Widget) builder,
    required Widget child,
    super.name,
    super.warnWhenNoObservables,
  })  : _debugConstructingStackTrace = _captureDebugStackTrace(),
        builder = ((context) => builder(context, child));

  final WidgetBuilder builder;

  final StackTrace? _debugConstructingStackTrace;

  /// The stack frame pointing to the source that constructed this instance.
  ///
  /// Parsed lazily on first access so widget rebuilds do not pay the cost of
  /// stringifying and scanning full stack traces when [getName] is not called.
  late final String? debugConstructingStackFrame =
      _debugConstructingStackTrace == null
          ? null
          : debugFindConstructingStackFrame(_debugConstructingStackTrace);

  static StackTrace? _captureDebugStackTrace() {
    StackTrace? trace;
    assert(() {
      if (debugAddStackTraceInObserverName) {
        trace = StackTrace.current;
      }
      return true;
    }());
    return trace;
  }

  @override
  String getName() {
    final frame = debugConstructingStackFrame;
    return frame != null ? '${super.getName()}\n$frame' : super.getName();
  }

  @override
  Widget build(BuildContext context) => builder.call(context);

  /// Matches constructor stack frames, in both VM and web environments.
  static final _constructorStackFramePattern = RegExp(r'\bnew\b');

  static final _stackFrameCleanUpPattern =
      RegExp(r'^(?:#\d+\s+|\s*at (?:M\.)?)(.*)$');

  /// Finds the first non-constructor frame in the stack trace.
  ///
  /// [stackTrace] defaults to [StackTrace.current].
  @visibleForTesting
  static String? debugFindConstructingStackFrame([StackTrace? stackTrace]) {
    String? stackFrame;

    assert(() {
      if (debugAddStackTraceInObserverName) {
        final stackTraceString = (stackTrace ?? StackTrace.current).toString();
        final length = stackTraceString.length;
        var lineStart = 0;
        var lineIndex = 0;
        String? prevLine;
        var rawStackFrame = '';

        // Scan line-by-line and stop immediately at the first caller frame
        // instead of splitting the entire stack trace into a List.
        while (lineStart < length) {
          var lineEnd = stackTraceString.indexOf('\n', lineStart);
          if (lineEnd == -1) lineEnd = length;
          final trimmedEnd =
              lineEnd > lineStart && stackTraceString.codeUnitAt(lineEnd - 1) == 13
                  ? lineEnd - 1
                  : lineEnd;
          final line = stackTraceString.substring(lineStart, trimmedEnd);

          // Skip frames representing:
          // 0. The anonymous function in the assert
          // 1. The _captureDebugStackTrace / debugFindConstructingStackFrame method
          // 2. The constructor invoking it
          if (lineIndex >= 3) {
            final isConstructor = _constructorStackFramePattern.hasMatch(line);
            final isWasmConstructorAfterInitializer = !isConstructor &&
                prevLine != null &&
                line.contains(':wasm-function[') &&
                prevLine.contains('(initializer)');
            if (!isConstructor && !isWasmConstructorAfterInitializer) {
              rawStackFrame = line;
              break;
            }
          }

          prevLine = line;
          lineIndex++;
          lineStart = lineEnd + 1;
        }

        final stackFrameCore =
            _stackFrameCleanUpPattern.firstMatch(rawStackFrame)?.group(1);
        stackFrame = stackFrameCore == null
            ? null
            : 'Observer constructed from: $stackFrameCore';
      }

      return true;
    }());

    return stackFrame;
  }
}
