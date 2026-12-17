import 'package:flutter/widgets.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' hide version;

void main() {
  setUp(() => mainContext.config =
      ReactiveConfig(writePolicy: ReactiveWritePolicy.never));

  tearDown(() => mainContext.config = ReactiveConfig.main);

  group('ObserverCustomPainter', () {
    testWidgets(
        'repaints canvas when tracked observables change without rebuilding widget tree',
        (tester) async {
      final radius = Observable(10.0);
      var widgetBuilds = 0;
      final paintedRadii = <double>[];

      final painter = ObserverCustomPainter.builder(
        (canvas, size) {
          paintedRadii.add(radius.value);
          canvas.drawCircle(
            size.center(Offset.zero),
            radius.value,
            Paint(),
          );
        },
        name: 'CirclePainter',
      );

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            widgetBuilds++;
            return SizedBox(
              width: 100,
              height: 100,
              child: CustomPaint(painter: painter),
            );
          },
        ),
      );

      expect(widgetBuilds, equals(1));
      expect(paintedRadii, equals([10.0]));

      radius.value = 25.0;
      await tester.pump();

      // Widget tree did NOT rebuild; ONLY canvas repainted!
      expect(widgetBuilds, equals(1));
      expect(paintedRadii, equals([10.0, 25.0]));

      // Unmounting CustomPaint detaches the painter and disposes its reaction.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(radius.hasObservers, isFalse);

      radius.value = 50.0;
      await tester.pump();
      expect(paintedRadii, equals([10.0, 25.0]));
    });

    testWidgets('supports subclassing and external repaint Listenable',
        (tester) async {
      final count = Observable(1);
      final externalTrigger = ValueNotifier<int>(0);
      final painted = <String>[];

      final painter = _TestSubclassPainter(
        count,
        externalTrigger,
        onPaint: painted.add,
      );

      await tester.pumpWidget(
        SizedBox(
          width: 50,
          height: 50,
          child: CustomPaint(painter: painter),
        ),
      );

      expect(painted, equals(['1:0']));

      count.value = 2;
      await tester.pump();
      expect(painted, equals(['1:0', '2:0']));

      externalTrigger.value = 1;
      await tester.pump();
      expect(painted, equals(['1:0', '2:0', '2:1']));

      await tester.pumpWidget(const SizedBox.shrink());
      expect(count.hasObservers, isFalse);
      externalTrigger.dispose();
    });

    testWidgets('logs warning when no observables are read unless disabled',
        (tester) async {
      final logs = <String>[];
      final warningPainter = _LoggingPainter(logs.add);
      await tester.pumpWidget(
        SizedBox(
          width: 20,
          height: 20,
          child: CustomPaint(painter: warningPainter),
        ),
      );
      expect(logs, hasLength(1));

      logs.clear();
      final silentPainter = _LoggingPainter(
        logs.add,
        warnWhenNoObservables: false,
      );
      await tester.pumpWidget(
        SizedBox(
          width: 20,
          height: 20,
          child: CustomPaint(painter: silentPainter),
        ),
      );
      expect(logs, isEmpty);
    });
  });
}

class _TestSubclassPainter extends ObserverCustomPainter {
  _TestSubclassPainter(
    this.count,
    this.externalTrigger, {
    required this.onPaint,
  }) : super(repaint: externalTrigger);

  final Observable<int> count;
  final ValueNotifier<int> externalTrigger;
  final void Function(String) onPaint;

  @override
  void paintObserved(Canvas canvas, Size size) {
    onPaint('${count.value}:${externalTrigger.value}');
  }
}

class _LoggingPainter extends ObserverCustomPainter {
  _LoggingPainter(this._onLog, {super.warnWhenNoObservables});

  final void Function(String) _onLog;

  @override
  void log(String msg) => _onLog(msg);

  @override
  void paintObserved(Canvas canvas, Size size) {}
}
