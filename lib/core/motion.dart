import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Material Design 3 모션 물리 시스템의 스프링 하나(강성 + 감쇠비).
///
/// 스프링의 닫힌 해를 [Curve]로 감싸서 암시적 애니메이션과 화면 전환에 그대로 쓴다.
/// [duration]은 목표값의 0.1% 안으로 가라앉는 데 걸리는 시간이다.
class SpringToken {
  SpringToken({required this.stiffness, required this.dampingRatio})
    : assert(dampingRatio > 0 && dampingRatio <= 1),
      _omega = math.sqrt(stiffness) {
    final seconds = dampingRatio < 1
        ? math.log(1 / _settle) / (dampingRatio * _omega)
        // 임계 감쇠: e^(-ωt)(1 + ωt) = 0.001 → ωt ≈ 9.233
        : 9.233 / _omega;
    duration = Duration(milliseconds: (seconds * 1000).round());
    curve = _SpringCurve(this);
  }

  static const _settle = 0.001;

  final double stiffness;
  final double dampingRatio;
  final double _omega;

  late final Duration duration;
  late final Curve curve;

  /// 시작 0, 목표 1인 스프링의 [seconds]초 뒤 위치(질량 1).
  double positionAt(double seconds) {
    if (dampingRatio < 1) {
      final damped = _omega * math.sqrt(1 - dampingRatio * dampingRatio);
      final decay = math.exp(-dampingRatio * _omega * seconds);
      return 1 -
          decay *
              (math.cos(damped * seconds) +
                  dampingRatio * _omega / damped * math.sin(damped * seconds));
    }
    return 1 - math.exp(-_omega * seconds) * (1 + _omega * seconds);
  }
}

class _SpringCurve extends Curve {
  const _SpringCurve(this.token);

  final SpringToken token;

  @override
  double transformInternal(double t) =>
      token.positionAt(t * token.duration.inMicroseconds / 1e6);
}

/// 모션 토큰. 화면 코드는 시간·커브 값을 직접 쓰지 않고 여기서만 가져온다.
///
/// M3 **표준(standard)** 스킴을 쓴다. 공간 스프링의 감쇠비가 0.9라 넘침이 0.2% 미만이고
/// (눈에 보이는 튕김 없음), 효과 스프링은 임계 감쇠라 1을 넘지 않는다.
/// 어두운 술자리에서 급하게 쓰는 앱이라 튕기는 expressive 스킴은 쓰지 않는다.
abstract final class AppMotion {
  // 공간(위치·크기·모양). 넘침이 있을 수 있어 투명도·색에는 쓰지 않는다.
  static final fastSpatial = SpringToken(stiffness: 1400, dampingRatio: 0.9);
  static final defaultSpatial = SpringToken(stiffness: 700, dampingRatio: 0.9);
  static final slowSpatial = SpringToken(stiffness: 300, dampingRatio: 0.9);

  // 효과(투명도·색).
  static final fastEffects = SpringToken(stiffness: 3800, dampingRatio: 1);
  static final defaultEffects = SpringToken(stiffness: 1600, dampingRatio: 1);
  static final slowEffects = SpringToken(stiffness: 800, dampingRatio: 1);

  /// 카드가 차례로 들어올 때의 간격.
  static const stagger = Duration(milliseconds: 80);

  /// 카드 진입: 아래 24dp에서 0.985배로 시작한다.
  static const cardRise = 24.0;
  static const cardStartScale = 0.985;

  /// 텍스트·값 교체: 아래 10dp에서 올라온다.
  static const textRise = 10.0;

  /// 화면 전환 시 좌우 이동 거리.
  static const pageShift = 30.0;

  /// 눌렀을 때의 축소 비율.
  static const pressScale = 0.97;

  /// OS의 "동작 줄이기"가 켜져 있으면 모든 모션을 건너뛴다.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration durationOf(BuildContext context, SpringToken token) =>
      reduced(context) ? Duration.zero : token.duration;
}

/// 선택·토글에 주는 가벼운 햅틱. 지원하지 않는 플랫폼에서는 아무 일도 없다.
void tapFeedback() => HapticFeedback.selectionClick();

/// 누르는 동안 살짝 줄어드는 터치 피드백(빠른 공간 스프링).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? AppMotion.pressScale : 1,
        duration: AppMotion.durationOf(context, AppMotion.fastSpatial),
        curve: AppMotion.fastSpatial.curve,
        child: widget.child,
      ),
    );
  }
}

/// 카드 진입 모션. [animation] 하나로 여러 카드를 [index] 순서대로 띄운다.
class RiseIn extends StatelessWidget {
  const RiseIn({
    super.key,
    required this.animation,
    required this.index,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final Widget child;

  /// [count]개의 카드가 모두 들어오는 데 걸리는 시간.
  static Duration totalDuration(int count) =>
      AppMotion.stagger * (count - 1) + AppMotion.slowSpatial.duration;

  /// 진입 구간을 만들 때 기준으로 삼는 카드 수.
  static const slots = 3;

  @override
  Widget build(BuildContext context) {
    final total = totalDuration(slots).inMicroseconds;
    final start = AppMotion.stagger.inMicroseconds * index / total;
    final rise = Interval(
      start,
      math.min(
        1.0,
        start + AppMotion.slowSpatial.duration.inMicroseconds / total,
      ),
      curve: AppMotion.slowSpatial.curve,
    );
    final fade = Interval(
      start,
      math.min(
        1.0,
        start + AppMotion.defaultEffects.duration.inMicroseconds / total,
      ),
      curve: AppMotion.defaultEffects.curve,
    );
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        if (t >= 1) return child!;
        final moved = rise.transform(t);
        return Opacity(
          opacity: fade.transform(t).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, AppMotion.cardRise * (1 - moved)),
            child: Transform.scale(
              scale:
                  AppMotion.cardStartScale +
                  (1 - AppMotion.cardStartScale) * moved,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// 값이 바뀔 때 새 값이 아래에서 올라오며 바뀌는 교체 모션.
class SwapUp extends StatelessWidget {
  const SwapUp({
    super.key,
    required this.child,
    this.alignment = Alignment.centerLeft,
  });

  /// 값이 바뀔 때마다 다른 key를 가진 위젯을 준다.
  final Widget child;
  final Alignment alignment;

  static Widget _transition(Widget child, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        return Opacity(
          opacity: AppMotion.defaultEffects.curve.transform(t).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(
              0,
              AppMotion.textRise *
                  (1 - AppMotion.defaultSpatial.curve.transform(t)),
            ),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.durationOf(context, AppMotion.defaultSpatial),
      // 나가는 값은 바로 사라져서 두 값이 겹쳐 보이지 않는다.
      reverseDuration: Duration.zero,
      transitionBuilder: _transition,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      child: child,
    );
  }
}

/// 좌우로 살짝 밀리며 바뀌는 화면 전환(M3 shared axis X).
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder, bool reduceMotion = false})
    : super(
        pageBuilder: (context, _, _) => builder(context),
        transitionDuration: reduceMotion
            ? Duration.zero
            : AppMotion.defaultSpatial.duration,
        reverseTransitionDuration: reduceMotion
            ? Duration.zero
            : AppMotion.defaultSpatial.duration,
        transitionsBuilder: _transition,
      );

  /// 뒤로 갈 때도 빠르게 출발해 부드럽게 멈추도록 커브를 뒤집는다.
  static double _eased(Animation<double> animation, Curve curve) =>
      animation.status == AnimationStatus.reverse
      ? 1 - curve.transform(1 - animation.value)
      : curve.transform(animation.value);

  static Widget _transition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final spatial = AppMotion.defaultSpatial.curve;
    final effects = AppMotion.defaultEffects.curve;
    final enter = _eased(animation, spatial);
    final leave = _eased(secondaryAnimation, spatial);
    final opacity =
        _eased(animation, effects).clamp(0.0, 1.0) *
        (1 - _eased(secondaryAnimation, effects).clamp(0.0, 1.0));
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(
          AppMotion.pageShift * (1 - enter) - AppMotion.pageShift * leave,
          0,
        ),
        child: child,
      ),
    );
  }
}

/// 공통 화면 이동. 동작 줄이기 설정을 따른다.
Future<T?> pushScreen<T>(BuildContext context, WidgetBuilder builder) {
  return Navigator.of(context).push(
    AppPageRoute<T>(builder: builder, reduceMotion: AppMotion.reduced(context)),
  );
}

/// 바텀시트가 올라올 때 쓰는 모션.
AnimationStyle sheetMotion(BuildContext context) => AnimationStyle(
  duration: AppMotion.durationOf(context, AppMotion.slowSpatial),
  curve: AppMotion.slowSpatial.curve,
  reverseDuration: AppMotion.durationOf(context, AppMotion.defaultSpatial),
);
