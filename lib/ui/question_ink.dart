import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

enum InkTool { pen, eraser }

typedef InkStroke = ({String region, List<Offset> points});

class QuestionInk extends ChangeNotifier {
  QuestionInk({this.expanded = false});

  final ChangeNotifier _paintNotifier = ChangeNotifier();
  List<InkStroke> _strokes = [];
  final _undo = <List<InkStroke>>[];
  final _redo = <List<InkStroke>>[];
  List<InkStroke>? _before;
  List<Offset>? _points;
  int? _pointer;
  bool expanded;
  bool visible = true;
  InkTool tool = InkTool.pen;

  bool get isDrawing => _pointer != null;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get acceptsPen => expanded && visible;
  Listenable get repaint => _paintNotifier;

  void toggleTools() {
    expanded = !expanded;
    if (expanded) visible = true;
    notifyListeners();
  }

  void toggleVisible() {
    visible = !visible;
    _paintNotifier.notifyListeners();
    notifyListeners();
  }

  void select(InkTool value) {
    tool = value;
    visible = true;
    notifyListeners();
  }

  Iterable<InkStroke> strokesFor(String region) =>
      _strokes.where((stroke) => stroke.region == region);

  Offset _normalized(Offset point, Size size) => Offset(
    (point.dx / size.width).clamp(0, 1).toDouble(),
    (point.dy / size.height).clamp(0, 1).toDouble(),
  );

  void start(PointerDownEvent event, String region, Size size) {
    if (!acceptsPen || !isInkPen(event.kind) || isDrawing || size.isEmpty) {
      return;
    }
    _pointer = event.pointer;
    _before = _strokes;
    _points = null;
    _strokes = [..._strokes];
    if (tool == InkTool.pen && event.kind != PointerDeviceKind.invertedStylus) {
      _points = [_normalized(event.localPosition, size)];
      _strokes.add((region: region, points: _points!));
    } else {
      _erase(region, event.localPosition, size);
    }
    _paintNotifier.notifyListeners();
    notifyListeners();
  }

  void move(PointerMoveEvent event, String region, Size size) {
    if (event.pointer != _pointer || size.isEmpty) return;
    if (_points case final points?) {
      final next = _normalized(event.localPosition, size);
      final previous = points.last;
      final dx = (next.dx - previous.dx) * size.width;
      final dy = (next.dy - previous.dy) * size.height;
      // Ignore subpixel samples. They add path work without visibly improving
      // a 2 px stroke, especially on tablets that emit dense stylus events.
      if (dx * dx + dy * dy < 1) return;
      points.add(next);
      _paintNotifier.notifyListeners();
    } else {
      _erase(region, event.localPosition, size);
    }
  }

  void _erase(String region, Offset position, Size size) {
    final length = _strokes.length;
    _strokes.removeWhere((stroke) {
      if (stroke.region != region) return false;
      Offset? previous;
      for (final point in stroke.points) {
        final next = Offset(point.dx * size.width, point.dy * size.height);
        final start = previous ?? next;
        final segment = next - start;
        final delta = position - start;
        final projection = segment.distanceSquared == 0
            ? 0.0
            : ((delta.dx * segment.dx + delta.dy * segment.dy) /
                      segment.distanceSquared)
                  .clamp(0, 1)
                  .toDouble();
        if ((position - (start + segment * projection)).distance <= 12) {
          return true;
        }
        previous = next;
      }
      return false;
    });
    if (length != _strokes.length) _paintNotifier.notifyListeners();
  }

  void end(int pointer, {bool cancelled = false}) {
    if (pointer != _pointer) return;
    final before = _before!;
    _pointer = null;
    _before = null;
    _points = null;
    if (cancelled) {
      _strokes = before;
    } else if (_strokes.length != before.length) {
      _undo.add(before);
      _redo.clear();
    }
    _paintNotifier.notifyListeners();
    notifyListeners();
  }

  void cancelActiveStroke() {
    if (_pointer case final pointer?) end(pointer, cancelled: true);
  }

  void undo() {
    if (!canUndo || isDrawing) return;
    _redo.add(_strokes);
    _strokes = _undo.removeLast();
    _paintNotifier.notifyListeners();
    notifyListeners();
  }

  void redo() {
    if (!canRedo || isDrawing) return;
    _undo.add(_strokes);
    _strokes = _redo.removeLast();
    _paintNotifier.notifyListeners();
    notifyListeners();
  }

  @override
  void dispose() {
    _paintNotifier.dispose();
    super.dispose();
  }
}

bool isInkPen(PointerDeviceKind kind) =>
    kind == PointerDeviceKind.stylus ||
    kind == PointerDeviceKind.invertedStylus;

// Claims pen gestures on down before a tap or scroll can complete.
class _InkGesture extends EagerGestureRecognizer {
  late QuestionInk ink;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      (ink.acceptsPen && isInkPen(event.kind) ||
          ink.isDrawing && event.kind == PointerDeviceKind.touch) &&
      super.isPointerAllowed(event);
}

class InkRegion extends StatelessWidget {
  const InkRegion({
    super.key,
    required this.ink,
    required this.region,
    required this.child,
    this.inkBehindChild = false,
  });

  final QuestionInk ink;
  final String region;
  final Widget child;
  final bool inkBehindChild;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    gestures: {
      _InkGesture: GestureRecognizerFactoryWithHandlers<_InkGesture>(
        _InkGesture.new,
        (recognizer) => recognizer.ink = ink,
      ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => ink.start(event, region, context.size!),
      onPointerMove: (event) => ink.move(event, region, context.size!),
      onPointerUp: (event) => ink.end(event.pointer),
      onPointerCancel: (event) => ink.end(event.pointer, cancelled: true),
      child: Stack(
        children: [
          if (!inkBehindChild) child,
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _InkPainter(ink, region)),
              ),
            ),
          ),
          if (inkBehindChild) child,
        ],
      ),
    ),
  );
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink, this.region) : super(repaint: ink.repaint);
  final QuestionInk ink;
  final String region;

  @override
  void paint(Canvas canvas, Size size) {
    if (!ink.visible) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = const Color(0xFF64E8FF)
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in ink.strokesFor(region)) {
      if (stroke.points.isEmpty) continue;
      final points = stroke.points
          .map((p) => Offset(p.dx * size.width, p.dy * size.height))
          .toList();
      if (points.length == 1) {
        canvas.drawCircle(points.first, 0.7, paint);
        continue;
      }
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length - 1; i++) {
        final point = points[i];
        final midpoint = (point + points[i + 1]) / 2;
        path.quadraticBezierTo(point.dx, point.dy, midpoint.dx, midpoint.dy);
      }
      path.lineTo(points.last.dx, points.last.dy);
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InkPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.region != region;
}

class InkToolbar extends StatelessWidget {
  const InkToolbar({super.key, required this.ink});

  final QuestionInk ink;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ink,
    builder: (context, _) => Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: Wrap(
        alignment: WrapAlignment.end,
        children: [
          IconButton(
            tooltip: 'Lápiz fino',
            isSelected: ink.visible && ink.tool == InkTool.pen,
            onPressed: () => ink.select(InkTool.pen),
            icon: const Icon(Icons.edit_outlined),
            selectedIcon: const Icon(Icons.edit_rounded),
          ),
          IconButton(
            tooltip: 'Borrar trazos',
            isSelected: ink.visible && ink.tool == InkTool.eraser,
            onPressed: () => ink.select(InkTool.eraser),
            icon: const Icon(Icons.auto_fix_normal_outlined),
            selectedIcon: const Icon(Icons.auto_fix_normal_rounded),
          ),
          IconButton(
            tooltip: 'Deshacer trazo',
            onPressed: ink.canUndo && !ink.isDrawing ? ink.undo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Rehacer trazo',
            onPressed: ink.canRedo && !ink.isDrawing ? ink.redo : null,
            icon: const Icon(Icons.redo_rounded),
          ),
          IconButton(
            tooltip: ink.visible
                ? 'Ocultar anotaciones'
                : 'Mostrar anotaciones',
            onPressed: ink.toggleVisible,
            icon: Icon(
              ink.visible
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ],
      ),
    ),
  );
}
