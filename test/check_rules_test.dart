// 웹 체커의 check.test.mjs와 같은 사례. 두 구현의 판정이 어긋나지 않게 한다.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/features/check/check_rules.dart';

void main() {
  test('반응 시간은 성공한 응답의 중앙값을 사용한다', () {
    expect(medianReaction([182.5, 900.3, 261.1]), 261);
    expect(medianReaction([400, 250, 900, 300]), 350);
    expect(medianReaction([]), null);
  });

  test('반응 타일은 직전 칸을 제외한 9칸에서 나온다', () {
    final random = Random(1);
    for (var previous = 0; previous < 9; previous++) {
      final seen = {for (var i = 0; i < 300; i++) nextTile(previous, random)};
      expect(seen.length, 8);
      expect(seen.contains(previous), false);
      expect(seen.every((i) => i >= 0 && i <= 8), true);
    }
  });

  test('기억 문제의 역순 정답은 한 번, 멈추기 신호는 두 번 나온다', () {
    for (var seed = 0; seed < 30; seed++) {
      final task = memoryTask(Random(seed));
      expect(task.correct, task.shown.split('').reversed.join());
      expect(task.choices.where((c) => c == task.correct).length, 1);
      expect(task.choices.toSet().length, 3);
      final signals = inhibitionTasks(Random(seed));
      expect(signals.first, true);
      expect(signals.length, 6);
      expect(signals.where((s) => !s).length, 2);
    }
  });

  test('글자 과제는 뜻과 다른 색으로 칠하고 정답은 칠한 색이다', () {
    for (var seed = 0; seed < 30; seed++) {
      final task = wordTask(Random(seed));
      expect(task.answer, isNot(task.word));
      expect(task.ink, wordInks[colorWords.indexOf(task.answer)]);
    }
  });

  test('모든 개수형 게임은 점수마다 하나의 신호를 낸다', () {
    for (final game in Game.values.where((g) => g != Game.trace)) {
      for (var correct = 0; correct <= game.rounds; correct++) {
        final expected = correct == game.rounds
            ? Signal.green
            : correct / game.rounds <= .4
            ? Signal.red
            : Signal.yellow;
        expect(signalFor(GameRecord(game, correct)), expected);
      }
      expect(() => GameRecord(game, game.rounds + 1), throwsArgumentError);
    }
  });

  test('판정 기준 설명은 게임의 횟수를 따른다', () {
    expect(signalRuleText(5), '5번 모두 맞히면 초록불, 2번 이하로 맞히면 빨간불, 그 사이는 노란불이에요.');
    expect(signalRuleText(2), contains('하나도 못 맞히면'));
  });

  test('선 그리기는 경로 순서와 거리로 채점한다', () {
    final path = TraceShape.zigzag.points;
    TraceResult run(List<Point<double>> points) =>
        evaluateTrace(points, TraceShape.zigzag);

    expect(run(path).correct, 5);
    expect(run(path).accuracy, 100);
    expect(run([]).correct, 0);
    expect(run([const Point(double.nan, 2)]).correct, 0);
    expect(run(path.reversed.toList()).correct, 0);
    expect(run([path.first, path.last]).correct, lessThan(5));
    expect(
      run([path.first, const Point(310, 230), ...path.skip(1)]).accuracy,
      lessThan(80),
    );
  });

  test('모든 도형은 중심선을 그대로 따라가면 만점, 옆으로 비키면 만점이 아니다', () {
    for (final shape in TraceShape.values) {
      expect(evaluateTrace(shape.points, shape).correct, 5, reason: shape.name);
      expect(
        evaluateTrace(shape.points, shape).coverage,
        100,
        reason: shape.name,
      );
      final shifted = [
        shape.points.first,
        for (final p in shape.points.skip(1)) Point(p.x + 14, p.y),
      ];
      expect(
        evaluateTrace(shifted, shape).correct,
        lessThan(5),
        reason: shape.name,
      );
    }
  });
}
