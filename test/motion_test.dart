import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/core/motion.dart';

void main() {
  final spatial = [
    AppMotion.fastSpatial,
    AppMotion.defaultSpatial,
    AppMotion.slowSpatial,
  ];
  final effects = [
    AppMotion.fastEffects,
    AppMotion.defaultEffects,
    AppMotion.slowEffects,
  ];

  test('M3 표준 스킴의 강성·감쇠비를 그대로 쓴다', () {
    expect(spatial.map((s) => s.stiffness), [1400, 700, 300]);
    expect(spatial.map((s) => s.dampingRatio), everyElement(0.9));
    expect(effects.map((s) => s.stiffness), [3800, 1600, 800]);
    expect(effects.map((s) => s.dampingRatio), everyElement(1));
  });

  test('스프링은 0에서 출발해 목표에 가라앉는다', () {
    for (final spring in [...spatial, ...effects]) {
      expect(spring.curve.transform(0), 0);
      expect(spring.curve.transform(1), 1);
      // 마지막 프레임 직전에 이미 목표의 0.2% 안이라 끝에서 튀지 않는다.
      expect(spring.curve.transform(0.999), closeTo(1, 0.002));
    }
  });

  test('효과 스프링은 1을 넘지 않아 투명도·색에 써도 안전하다', () {
    for (final spring in effects) {
      for (var i = 0; i <= 200; i++) {
        expect(spring.curve.transform(i / 200), lessThanOrEqualTo(1));
      }
    }
  });

  test('공간 스프링은 눈에 보이게 튕기지 않는다(넘침 0.2% 미만)', () {
    for (final spring in spatial) {
      var peak = 0.0;
      for (var i = 0; i <= 400; i++) {
        final value = spring.curve.transform(i / 400);
        if (value > peak) peak = value;
      }
      expect(peak, lessThan(1.002));
    }
  });

  test('모든 전환은 150~450ms 안에서 끝난다', () {
    expect(AppMotion.fastEffects.duration.inMilliseconds, 150);
    expect(AppMotion.fastSpatial.duration.inMilliseconds, 205);
    expect(AppMotion.defaultEffects.duration.inMilliseconds, 231);
    expect(AppMotion.defaultSpatial.duration.inMilliseconds, 290);
    expect(AppMotion.slowEffects.duration.inMilliseconds, 326);
    expect(AppMotion.slowSpatial.duration.inMilliseconds, 443);
    expect(RiseIn.totalDuration(RiseIn.slots).inMilliseconds, 603);
  });

  testWidgets('동작 줄이기가 켜져 있으면 모션 시간이 0이 된다', (tester) async {
    late Duration normal;
    late Duration reduced;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Builder(
          builder: (context) {
            normal = AppMotion.durationOf(context, AppMotion.defaultSpatial);
            return MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Builder(
                builder: (context) {
                  reduced = AppMotion.durationOf(
                    context,
                    AppMotion.defaultSpatial,
                  );
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      ),
    );
    expect(normal, AppMotion.defaultSpatial.duration);
    expect(reduced, Duration.zero);
  });

  testWidgets('카드 진입: 아래에서 올라오며 나타나고, 끝나면 변형을 남기지 않는다', (tester) async {
    final controller = AnimationController(
      vsync: tester,
      duration: RiseIn.totalDuration(RiseIn.slots),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RiseIn(
          animation: controller,
          index: 0,
          child: const SizedBox(width: 10, height: 10),
        ),
      ),
    );
    double opacity() => tester.widget<Opacity>(find.byType(Opacity)).opacity;
    double rise() => tester
        .widget<Transform>(find.byType(Transform).first)
        .transform
        .getTranslation()
        .y;

    expect(opacity(), 0);
    expect(rise(), AppMotion.cardRise);

    controller.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(), inExclusiveRange(0, 1));
    expect(rise(), inExclusiveRange(0, AppMotion.cardRise));

    await tester.pumpAndSettle();
    expect(find.byType(Opacity), findsNothing);
    expect(find.byType(Transform), findsNothing);
  });

  testWidgets('화면 전환: 새 화면이 오른쪽에서 밀려오며 나타난다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                pushScreen<void>(context, (_) => const Text('다음 화면')),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    final next = find.text('다음 화면');
    double opacity() => tester
        .widget<Opacity>(
          find.ancestor(of: next, matching: find.byType(Opacity)).first,
        )
        .opacity;
    double shift() => tester
        .widget<Transform>(
          find.ancestor(of: next, matching: find.byType(Transform)).first,
        )
        .transform
        .getTranslation()
        .x;

    await tester.tap(find.text('열기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(opacity(), inExclusiveRange(0, 1));
    expect(shift(), inExclusiveRange(0, AppMotion.pageShift));

    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(shift(), 0);
  });

  testWidgets('누르는 동안 줄어들고 떼면 원래 크기로 돌아온다', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Pressable(
            child: ColoredBox(
              color: Colors.white,
              child: SizedBox(width: 100, height: 50),
            ),
          ),
        ),
      ),
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    expect(scale(), 1);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Pressable)),
    );
    await tester.pumpAndSettle();
    expect(scale(), AppMotion.pressScale);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
  });
}
