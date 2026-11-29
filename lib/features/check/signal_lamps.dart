import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import 'check_rules.dart';

/// 입체 신호등. 살짝 돌아선 몸체에 볼록한 렌즈 세 개와 차양을 둔다.
/// 켜진 불은 0.5초마다 깜빡이고, 애니메이션 줄이기에서는 켜진 채로 있다.
class SignalLamps extends StatefulWidget {
  const SignalLamps({super.key, required this.lit});

  final Signal lit;

  @override
  State<SignalLamps> createState() => _SignalLampsState();
}

class _SignalLampsState extends State<SignalLamps> {
  Timer? _timer;
  bool _on = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _on = true;
    if (AppMotion.reduced(context)) return;
    _timer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => setState(() => _on = !_on),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static Color _colorOf(Signal signal) => switch (signal) {
    Signal.red => CheckColors.red,
    Signal.yellow => CheckColors.yellow,
    Signal.green => CheckColors.green,
  };

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.center,
      // 원근을 주고 오른쪽으로 살짝 돌려 옆면이 보이게 한다.
      transform: Matrix4.identity()
        ..setEntry(3, 2, .004)
        ..rotateY(-.32),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4A4E58), Color(0xFF1F2127), Color(0xFF0B0C0F)],
          ),
          boxShadow: const [
            // 두께(옆면)와 바닥 그림자. 번짐 없는 그림자가 옆면처럼 보인다.
            BoxShadow(color: Color(0xFF07080A), offset: Offset(6, 4)),
            BoxShadow(
              color: Color(0x8A000000),
              blurRadius: 16,
              offset: Offset(10, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final signal in Signal.values)
              _Lamp(
                signal: signal,
                color: _colorOf(signal),
                glow: signal != widget.lit
                    ? 0
                    : _on
                    ? 1
                    : .25,
              ),
          ],
        ),
      ),
    );
  }
}

class _Lamp extends StatelessWidget {
  const _Lamp({required this.signal, required this.color, required this.glow});

  final Signal signal;
  final Color color;

  /// 0=꺼짐, 1=가장 밝음.
  final double glow;

  static const _size = 30.0;

  BoxDecoration _lens(List<Color> colors, {List<BoxShadow>? shadow}) =>
      BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.35, -.4),
          radius: .9,
          colors: colors,
        ),
        boxShadow: shadow,
      );

  @override
  Widget build(BuildContext context) {
    final off = Color.lerp(color, Colors.black, .78)!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: SizedBox(
        width: _size + 6,
        height: _size + 6,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 움푹한 테두리
            Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF050506), Color(0xFF565B66)],
                ),
              ),
            ),
            Container(
              width: _size,
              height: _size,
              decoration: _lens([off, Color.lerp(off, Colors.black, .6)!]),
            ),
            AnimatedOpacity(
              key: ValueKey('lamp-${signal.name}'),
              opacity: glow,
              duration: AppMotion.durationOf(context, AppMotion.fastEffects),
              child: Container(
                width: _size,
                height: _size,
                decoration: _lens(
                  [
                    Color.lerp(color, Colors.white, .75)!,
                    color,
                    Color.lerp(color, Colors.black, .35)!,
                  ],
                  shadow: [
                    BoxShadow(
                      color: color.withValues(alpha: .65),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
            // 유리 반사
            Positioned(
              top: 8,
              left: 10,
              child: Container(
                width: 9,
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .22 + .4 * glow),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            // 차양
            const Positioned.fill(child: CustomPaint(painter: _Visor())),
          ],
        ),
      ),
    );
  }
}

class _Visor extends CustomPainter {
  const _Visor();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(1, size.height * .34)
      ..quadraticBezierTo(
        size.width / 2,
        -size.height * .2,
        size.width,
        size.height * .34,
      )
      ..quadraticBezierTo(
        size.width / 2,
        size.height * .08,
        0,
        size.height * .34,
      )
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(path, Paint()..color = const Color(0xFF17191E));
  }

  @override
  bool shouldRepaint(_Visor old) => false;
}
