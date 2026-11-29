// 게임 화면을 실제로 끝까지 진행해 결과 신호가 나오는지 확인한다.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/core/tokens.dart';
import 'package:makchagak/features/check/check_home_screen.dart';
import 'package:makchagak/features/check/check_rules.dart';
import 'package:makchagak/features/check/check_widgets.dart';
import 'package:makchagak/features/check/game_screen.dart';
import 'package:makchagak/features/check/result_screen.dart';

var routeOpened = 0;

void usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> openGame(WidgetTester tester, Game game) async {
  usePhone(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: GameScreen(
        game: game,
        random: Random(3),
        openRoute: (_) async => routeOpened++,
      ),
    ),
  );
  await tester.tap(find.text('게임 시작'));
  await tester.pump();
}

Future<void> wait(WidgetTester tester, int ms) async {
  await tester.pump(Duration(milliseconds: ms));
  await tester.pump();
}

void main() {
  testWidgets('반응 타일: 다섯 번 맞히면 초록불', (tester) async {
    await openGame(tester, Game.reaction);
    for (var round = 0; round < 5; round++) {
      await wait(tester, 1400);
      await tester.tap(find.byKey(const ValueKey('tile-lit')));
      await wait(tester, 600);
    }
    await tester.pumpAndSettle();
    expect(find.text('초록불 · 게임 반응'), findsOneWidget);
    await tester.tap(find.text('반응 타일 상세 기록'));
    await tester.pumpAndSettle();
    expect(find.text('5번 중 5번'), findsOneWidget);
    // 초록불에도 판정이 아니라는 안내가 늘 보인다.
    expect(find.textContaining('운전해도 되는지는 알 수 없어요'), findsOneWidget);
    expect(find.byTooltip('뒤로'), findsOneWidget);
  });

  testWidgets('색깔 게임: 틀리면 고른 보기는 빨강, 정답은 초록으로 표시한다', (tester) async {
    await openGame(tester, Game.word);
    final word = tester.widget<Text>(find.byKey(const ValueKey('color-word')));
    final answer = colorWords[wordInks.indexOf(word.style!.color!.toARGB32())];
    final wrong = colorWords.firstWhere((c) => c != answer);
    await tester.tap(find.byKey(ValueKey('choice-$wrong')));
    await tester.pump();
    Color? flash(String c) =>
        tester.widget<CheckButton>(find.byKey(ValueKey('choice-$c'))).flash;
    expect(flash(wrong), CheckColors.red);
    expect(flash(answer), CheckColors.green);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('신호등은 0.5초마다 깜빡이고, 애니메이션 줄이기에서는 멈춘다', (tester) async {
    usePhone(tester);
    Widget app({required bool reduce}) => MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: ResultScreen(
        record: GameRecord(Game.reaction, 5, reactionMs: 400),
        openRoute: (_) async {},
      ),
    );
    double alpha() =>
        (tester
                    .widget<AnimatedContainer>(
                      find.byKey(const ValueKey('lamp-green')),
                    )
                    .decoration!
                as BoxDecoration)
            .color!
            .a;

    await tester.pumpWidget(app(reduce: false));
    expect(alpha(), 1);
    await wait(tester, 500);
    expect(alpha(), lessThan(.5));
    await wait(tester, 500);
    expect(alpha(), 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(reduce: true));
    await wait(tester, 500);
    expect(alpha(), 1);
  });

  testWidgets('선을 그리는 동안 진동하고, 벗어나면 더 세게 울린다', (tester) async {
    final buzzes = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') buzzes.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openGame(tester, Game.trace);
    await tester.tap(find.text('지그재그'));
    await tester.pump();
    final board = find.byKey(const ValueKey('trace-board'));
    final origin = tester.getTopLeft(board);
    final scale = tester.getSize(board).width / 320;
    Offset at(double x, double y) => origin + Offset(x * scale, y * scale);
    buzzes.clear();

    final gesture = await tester.startGesture(at(35, 205));
    // 첫 구간(35,205 → 75,155)을 따라간다.
    for (var s = 1; s <= 10; s++) {
      await gesture.moveTo(at(35 + 4.0 * s, 205 - 5.0 * s));
    }
    expect(
      buzzes.where((b) => b == 'HapticFeedbackType.selectionClick').length,
      greaterThan(3),
    );
    expect(buzzes, isNot(contains('HapticFeedbackType.heavyImpact')));
    // 선에서 멀리 벗어난다.
    await gesture.moveTo(at(75, 60));
    expect(buzzes, contains('HapticFeedbackType.heavyImpact'));
    await gesture.cancel();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('결과 화면의 알약 버튼은 처음 화면으로 돌아간다', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: CheckHomeScreen(openRoute: (_) async {}),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(
          record: GameRecord(Game.reaction, 5, reactionMs: 400),
          openRoute: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('처음으로 돌아가기'));
    await tester.pumpAndSettle();
    expect(find.text('체크 시작'), findsOneWidget);
    expect(find.text('처음으로 돌아가기'), findsNothing);
  });

  testWidgets('반응 타일: 하나도 못 누르면 빨간불', (tester) async {
    await openGame(tester, Game.reaction);
    for (var round = 0; round < 5; round++) {
      await wait(tester, 1400);
      await wait(tester, 2900);
      await wait(tester, 600);
    }
    await tester.pumpAndSettle();
    expect(find.text('빨간불 · 게임 반응'), findsOneWidget);
  });

  testWidgets('숫자 거꾸로: 두 번 모두 거꾸로 고르면 초록불', (tester) async {
    await openGame(tester, Game.memory);
    for (var round = 0; round < 2; round++) {
      final number = find.byKey(const ValueKey('number'));
      final shown = tester.widget<Text>(number).data!;
      await wait(tester, 3300);
      await tester.tap(find.text(shown.split('').reversed.join()));
      await wait(tester, 700);
    }
    await tester.pumpAndSettle();
    expect(find.text('초록불 · 게임 반응'), findsOneWidget);
  });

  testWidgets('누르기와 멈추기: 신호대로 반응하면 초록불', (tester) async {
    await openGame(tester, Game.inhibition);
    for (var round = 0; round < 6; round++) {
      await wait(tester, 1150);
      if (find.text('누르기').evaluate().isNotEmpty) {
        await tester.tap(find.text('누르기'));
        await tester.pump();
      } else {
        expect(find.text('멈추기'), findsOneWidget);
        await wait(tester, 1700);
      }
      await wait(tester, 500);
    }
    await tester.pumpAndSettle();
    expect(find.text('초록불 · 게임 반응'), findsOneWidget);
  });

  testWidgets('색깔에 집중: 칠해진 색을 고르면 초록불', (tester) async {
    await openGame(tester, Game.word);
    for (var round = 0; round < 5; round++) {
      final word = tester.widget<Text>(
        find.byKey(const ValueKey('color-word')),
      );
      final answer =
          colorWords[wordInks.indexOf(word.style!.color!.toARGB32())];
      await tester.tap(find.byKey(ValueKey('choice-$answer')));
      await wait(tester, 1100);
    }
    await tester.pumpAndSettle();
    expect(find.text('초록불 · 게임 반응'), findsOneWidget);
  });

  testWidgets('선 따라 그리기: 중심선을 따라가면 초록불', (tester) async {
    await openGame(tester, Game.trace);
    await tester.tap(find.text('지그재그'));
    await tester.pump();
    final board = find.byKey(const ValueKey('trace-board'));
    final origin = tester.getTopLeft(board);
    final scale = tester.getSize(board).width / 320;
    Offset at(Point<double> p) => origin + Offset(p.x * scale, p.y * scale);
    final path = TraceShape.zigzag.points;
    final gesture = await tester.startGesture(at(path.first));
    for (var i = 1; i < path.length; i++) {
      for (var s = 1; s <= 10; s++) {
        final a = path[i - 1], b = path[i];
        await gesture.moveTo(
          at(Point(a.x + (b.x - a.x) * s / 10, a.y + (b.y - a.y) * s / 10)),
        );
      }
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('초록불 · 선을 안정적으로 따라왔어요'), findsOneWidget);
  });

  testWidgets('막차를 보러 가면 멈추고, 이어서 하면 끝낸 회차는 남는다', (tester) async {
    routeOpened = 0;
    await openGame(tester, Game.reaction);
    await wait(tester, 1400);
    await tester.tap(find.byKey(const ValueKey('tile-lit')));
    await wait(tester, 600);
    await tester.tap(find.text('막차 확인하기'));
    await tester.pump();
    expect(routeOpened, 1);
    await wait(tester, 10000);
    expect(find.text('이어서 하기'), findsOneWidget);
    await tester.tap(find.text('이어서 하기'));
    await tester.pump();
    expect(find.text('2 / 5'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('체크 홈에서 막차와 게임으로 갈 수 있다', (tester) async {
    routeOpened = 0;
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: CheckHomeScreen(openRoute: (_) async => routeOpened++),
      ),
    );
    await tester.ensureVisible(find.text('막차 확인하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('막차 확인하기'));
    expect(routeOpened, 1);
    await tester.ensureVisible(find.text('체크 시작'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('체크 시작'));
    await tester.pumpAndSettle();
    expect(find.text('게임 시작'), findsOneWidget);
  });
}
