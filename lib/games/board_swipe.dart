import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Use total finger displacement rather than release velocity. A slow swipe
/// and a quick flick in the same direction have the same meaning.
int? swipeDirection(
  Offset delta, {
  bool horizontalOnly = false,
  double threshold = 12,
}) {
  final x = delta.dx.abs(), y = delta.dy.abs();
  if (x < threshold && y < threshold) return null;
  if (x >= y) return delta.dx > 0 ? 1 : 3;
  if (horizontalOnly) return null;
  return delta.dy > 0 ? 2 : 0;
}

typedef BoardDrag = void Function(Offset start, Offset end, bool first);
typedef BoardSwipe = void Function(Offset start, Offset end, int direction);

/// Claims a board drag before the surrounding vertical ScrollView, but lets
/// taps/long presses and scrolling outside the board continue to work.
class BoardSwipeSurface extends StatelessWidget {
  const BoardSwipeSurface({
    super.key,
    required this.child,
    required this.onSwipe,
    this.onDrag,
    this.onCancel,
    this.horizontalOnly = false,
  });
  final Widget child;
  final BoardSwipe onSwipe;
  final BoardDrag? onDrag;
  final VoidCallback? onCancel;
  final bool horizontalOnly;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    gestures: <Type, GestureRecognizerFactory>{
      _BoardRecognizer: GestureRecognizerFactoryWithHandlers<_BoardRecognizer>(
        () => _BoardRecognizer(),
        (r) => r
          ..horizontalOnly = horizontalOnly
          ..onSwipe = onSwipe
          ..onDrag = onDrag
          ..onCancel = onCancel,
      ),
    },
    child: child,
  );
}

class _BoardRecognizer extends OneSequenceGestureRecognizer {
  bool horizontalOnly = false;
  BoardDrag? onDrag;
  BoardSwipe? onSwipe;
  VoidCallback? onCancel;
  int? _pointer;
  Offset _start = Offset.zero, _end = Offset.zero;
  bool _accepted = false, _started = false;

  @override
  String get debugDescription => 'puzzle board swipe';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (_pointer != null) {
      resolvePointer(event.pointer, GestureDisposition.rejected);
      stopTrackingPointer(event.pointer);
      return;
    }
    _pointer = event.pointer;
    _start = _end = event.localPosition;
    _accepted = _started = false;
  }

  int? get _direction =>
      swipeDirection(_end - _start, horizontalOnly: horizontalOnly);

  void _dispatchDrag() {
    if (!_accepted || _direction == null && !_started) return;
    final first = !_started;
    _started = true;
    onDrag?.call(_start, _end, first);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      _end = event.localPosition;
      if (!_accepted && _direction != null) {
        resolvePointer(event.pointer, GestureDisposition.accepted);
      } else if (!_accepted &&
          horizontalOnly &&
          (_end.dy - _start.dy).abs() >= 12 &&
          (_end.dy - _start.dy).abs() > (_end.dx - _start.dx).abs()) {
        resolvePointer(event.pointer, GestureDisposition.rejected);
        return;
      }
      _dispatchDrag();
    } else if (event is PointerUpEvent) {
      _end = event.localPosition;
      final direction = _direction;
      if (_accepted && _started && direction != null) {
        onSwipe?.call(_start, _end, direction);
      } else {
        if (_started) onCancel?.call();
        if (!_accepted) {
          resolvePointer(event.pointer, GestureDisposition.rejected);
        }
      }
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent) {
      if (_started) onCancel?.call();
      if (!_accepted) {
        resolvePointer(event.pointer, GestureDisposition.rejected);
      }
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) {
    if (pointer != _pointer) return;
    _accepted = true;
    // A gesture may win by default while still a tap. Do not act until slop.
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer != _pointer) return;
    if (_started) onCancel?.call();
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    _accepted = _started = false;
  }
}
