import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/tokens.dart';
import 'check_rules.dart';
import 'check_widgets.dart';

/// 선 따라 그리기 판. 좌표는 판정 규칙과 같은 320×240으로 바꿔 모은다.
class TraceBoard extends StatefulWidget {
  const TraceBoard({
    super.key,
    required this.shape,
    required this.onShape,
    required this.onRetry,
    required this.onDone,
  });

  final TraceShape shape;
  final ValueChanged<TraceShape> onShape;
  final VoidCallback onRetry;
  final ValueChanged<TraceResult> onDone;

  @override
  State<TraceBoard> createState() => _TraceBoardState();
}

class _TraceBoardState extends State<TraceBoard> {
  final _points = <Point<double>>[];
  int? _pointer;

  /// 마지막 진동 뒤로 손가락이 움직인 거리(판 좌표).
  double _travel = 0;

  /// 분필로 긋듯 일정 거리마다 톡톡 울린다. 선을 벗어나면 더 세게 울린다.
  void _buzz(Point<double> next) {
    _travel += _points.last.distanceTo(next);
    if (_travel < 12) return;
    _travel = 0;
    if (distanceToPath(next, widget.shape.points) <= 12) {
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.heavyImpact();
    }
  }

  String _note = '시작점에 손가락을 대세요.';

  void _down(PointerDownEvent event, double scale) {
    if (_pointer != null) return;
    final p = _at(event.localPosition, scale);
    if (p.distanceTo(widget.shape.points.first) > 18) {
      setState(() => _note = '라임색 시작점부터 그려 주세요.');
      return;
    }
    HapticFeedback.selectionClick();
    _travel = 0;
    setState(() {
      _pointer = event.pointer;
      _points
        ..clear()
        ..add(p);
      _note = '하늘색 도착점까지 중심선을 따라가세요.';
    });
  }

  Point<double> _at(Offset offset, double scale) =>
      Point(offset.dx / scale, offset.dy / scale);

  @override
  Widget build(BuildContext context) {
    final drawing = _pointer != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final shape in TraceShape.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(shape.title),
                  selected: shape == widget.shape,
                  showCheckmark: false,
                  selectedColor: CheckColors.play,
                  labelStyle: AppText.bodyStrong.copyWith(
                    fontSize: 14,
                    color: shape == widget.shape
                        ? CheckColors.onPlay
                        : AppColors.cream,
                  ),
                  onSelected: drawing ? null : (_) => widget.onShape(shape),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = constraints.maxWidth / 320;
            return Semantics(
              label: '선 따라 그리기 판',
              child: GestureDetector(
                // 바깥 스크롤·뒤로 가기 제스처보다 먼저 손가락을 잡는다.
                onPanStart: (_) {},
                child: Listener(
                  onPointerDown: (e) => _down(e, scale),
                  onPointerMove: (e) {
                    if (e.pointer != _pointer) return;
                    final next = _at(e.localPosition, scale);
                    _buzz(next);
                    setState(() => _points.add(next));
                  },
                  onPointerUp: (e) {
                    if (e.pointer != _pointer) return;
                    _points.add(_at(e.localPosition, scale));
                    widget.onDone(evaluateTrace(_points, widget.shape));
                  },
                  onPointerCancel: (e) {
                    if (e.pointer != _pointer) return;
                    setState(() {
                      _pointer = null;
                      _points.clear();
                      _note = '터치가 끊겼어요. 시작점에서 다시 그려 주세요.';
                    });
                  },
                  child: Container(
                    key: const ValueKey('trace-board'),
                    height: 240 * scale,
                    decoration: BoxDecoration(
                      color: AppColors.slate,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: CustomPaint(
                      painter: _TracePainter(widget.shape, List.of(_points)),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Semantics(liveRegion: true, child: Text(_note, style: AppText.caption)),
        const SizedBox(height: 12),
        CheckButton(
          label: '선 다시 그리기',
          kind: CheckButtonKind.outline,
          onPressed: widget.onRetry,
        ),
      ],
    );
  }
}

class _TracePainter extends CustomPainter {
  _TracePainter(this.shape, this.trail);

  final TraceShape shape;
  final List<Point<double>> trail;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320);
    Path pathOf(List<Point<double>> points) {
      final path = Path()..moveTo(points.first.x, points.first.y);
      for (final p in points.skip(1)) {
        path.lineTo(p.x, p.y);
      }
      return path;
    }

    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final guide = shape.points;
    canvas.drawPath(pathOf(guide), stroke(CheckColors.traceGuide, 24));
    canvas.drawPath(pathOf(guide), stroke(CheckColors.play, 2));
    if (trail.length > 1) {
      canvas.drawPath(pathOf(trail), stroke(CheckColors.route, 5));
    }
    void dot(Point<double> p, Color color, String label, double offset) {
      canvas.drawCircle(Offset(p.x, p.y), 12, Paint()..color = color);
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: 'NotoSansKR',
            fontSize: 11,
            color: AppColors.cream,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(p.x - text.width / 2, p.y + offset));
      text.dispose();
    }

    dot(guide.first, CheckColors.play, '시작', 14);
    dot(guide.last, CheckColors.route, '도착', -30);
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.shape != shape || old.trail.length != trail.length;
}
