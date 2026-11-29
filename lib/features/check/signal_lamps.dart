import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import 'check_rules.dart';

/// 펠트 신호등(3D 렌더 이미지). 꺼진 그림 위에 켜진 그림을 겹쳐 0.5초마다 깜빡인다.
/// 켜진 불 둘레로 같은 색 빛이 은은하게 번진다. 애니메이션 줄이기에서는 켜진 채로 있다.
class SignalLamps extends StatefulWidget {
  const SignalLamps({super.key, required this.lit});

  final Signal lit;

  static const height = 150.0;

  /// 이미지 비율(208×480).
  static const width = height * 208 / 480;

  @override
  State<SignalLamps> createState() => _SignalLampsState();
}

class _SignalLampsState extends State<SignalLamps> {
  Timer? _timer;
  bool _on = true;

  /// 어두워져도 어느 불이 켜졌는지는 알아볼 수 있게 남긴다.
  static const _dim = .4;
  static const _haloSize = 130.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 깜빡일 때 그림이 늦게 뜨지 않게 미리 읽는다.
    precacheImage(_asset('off'), context);
    precacheImage(_asset(widget.lit.name), context);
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

  static AssetImage _asset(String name) =>
      AssetImage('assets/check/signal-$name.webp');

  @override
  Widget build(BuildContext context) {
    final (color, center) = switch (widget.lit) {
      // 그림에서 각 렌즈 중심의 높이 비율.
      Signal.red => (CheckColors.red, .255),
      Signal.yellow => (CheckColors.yellow, .525),
      Signal.green => (CheckColors.green, .8),
    };
    final glow = _on ? 1.0 : _dim;
    final duration = AppMotion.durationOf(context, AppMotion.defaultEffects);
    return SizedBox(
      width: SignalLamps.width,
      height: SignalLamps.height,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Positioned(
            left: (SignalLamps.width - _haloSize) / 2,
            top: SignalLamps.height * center - _haloSize / 2,
            width: _haloSize,
            height: _haloSize,
            child: AnimatedOpacity(
              opacity: glow,
              duration: duration,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      color.withValues(alpha: .42),
                      color.withValues(alpha: .12),
                      color.withValues(alpha: 0),
                    ],
                    stops: const [0, .55, 1],
                  ),
                ),
              ),
            ),
          ),
          Image(image: _asset('off'), gaplessPlayback: true),
          AnimatedOpacity(
            key: ValueKey('lamp-${widget.lit.name}'),
            opacity: glow,
            duration: duration,
            child: Image(image: _asset(widget.lit.name), gaplessPlayback: true),
          ),
        ],
      ),
    );
  }
}
