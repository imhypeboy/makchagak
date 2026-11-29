/// 게임 판정 규칙. 웹 체커(`sultwihaesseo`의 check.mjs)와 같은 결과를 내야 한다.
/// 결과는 수행 기록일 뿐이며 음주 상태나 운전 가능 여부를 판정하지 않는다.
library;

import 'dart:math';

enum Game {
  reaction('반응 타일', 5, 'REACTION'),
  memory('숫자 거꾸로', 2, 'MEMORY'),
  inhibition('누르기와 멈추기', 6, 'GO / STOP'),
  word('색깔에 집중', 5, 'COLOR'),
  trace('선 따라 그리기', 5, 'TRACE');

  const Game(this.title, this.rounds, this.tag);

  final String title;

  /// 선 따라 그리기는 한 번 그리지만 점수는 5점 만점이다.
  final int rounds;
  final String tag;

  String get roundsLabel => this == trace ? '1회' : '$rounds번';
}

const tileCount = 9;
const tileTimeLimit = Duration(milliseconds: 2800);

class GameRecord {
  GameRecord(this.game, this.correct, {this.reactionMs, this.trace}) {
    if (correct < 0 || correct > game.rounds) {
      throw ArgumentError.value(correct, 'correct');
    }
    if (game == Game.trace && (trace == null || trace!.correct != correct)) {
      throw ArgumentError('선 그리기 기록이 점수와 맞지 않습니다.');
    }
  }

  final Game game;
  final int correct;

  /// 맞힌 타일의 반응 시간 중앙값. 하나도 못 맞히면 null.
  final int? reactionMs;
  final TraceResult? trace;

  int get attempts => game.rounds;
}

enum Signal { red, yellow, green }

class Guidance {
  const Guidance(this.signal, this.label, this.title, this.detail);

  final Signal signal;
  final String label;
  final String title;
  final String detail;
}

Signal signalFor(GameRecord record) {
  if (record.correct / record.attempts <= .4) return Signal.red;
  return record.correct < record.attempts ? Signal.yellow : Signal.green;
}

Guidance gameGuidance(GameRecord record) {
  final signal = signalFor(record);
  final trace = record.trace;
  if (trace != null) {
    final label = switch (signal) {
      Signal.green => '초록불 · 선을 안정적으로 따라왔어요',
      Signal.yellow => '노란불 · 선에서 벗어난 부분이 있어요',
      Signal.red => '빨간불 · 경로를 따라가기 어려웠어요',
    };
    final detail = record.correct == 5
        ? '이제 집에 가는 막차도 확인해요.'
        : trace.coverage < 80
        ? '끝까지 이어지지 않았어요. 잠깐 쉬고 귀가를 준비해요.'
        : '이탈하거나 되짚은 부분이 있어요. 쉬면서 막차를 확인해요.';
    return Guidance(signal, label, _title(signal), detail);
  }
  return switch (signal) {
    Signal.red => Guidance(
      signal,
      '빨간불 · 게임 반응',
      _title(signal),
      '놓친 신호가 많아요.\n같이 온 사람과 귀가를 준비해요.',
    ),
    Signal.yellow => Guidance(
      signal,
      '노란불 · 게임 반응',
      _title(signal),
      '놓친 신호가 있어요. 쉬면서 막차를 확인해요.',
    ),
    Signal.green => Guidance(
      signal,
      '초록불 · 게임 반응',
      _title(signal),
      '이제 집에 가는 막차도 확인해요.',
    ),
  };
}

String _title(Signal signal) => switch (signal) {
  Signal.red => '잠깐 쉬고 도움을 받아요',
  Signal.yellow => '잠깐 쉬고 귀가를 준비해요',
  Signal.green => '신호를 모두 따라왔어요',
};

/// 판정 기준(정답률 40% 이하 빨강, 전부 맞히면 초록)을 이 게임의 횟수로 풀어 쓴다.
String signalRuleText(int attempts) {
  final redMax = (attempts * .4).floor();
  final red = redMax == 0 ? '하나도 못 맞히면' : '$redMax번 이하로 맞히면';
  return '$attempts번 모두 맞히면 초록불, $red 빨간불, 그 사이는 노란불이에요.';
}

int? medianReaction(List<double> samples) {
  if (samples.isEmpty) return null;
  final sorted = [...samples]..sort();
  return ((sorted[(sorted.length - 1) ~/ 2] + sorted[sorted.length ~/ 2]) / 2)
      .round();
}

/// 직전 칸을 뺀 나머지에서 고른다.
int nextTile(int? previous, Random random) {
  final slot = random.nextInt(previous == null ? tileCount : tileCount - 1);
  return previous != null && slot >= previous ? slot + 1 : slot;
}

class MemoryTask {
  const MemoryTask(this.shown, this.correct, this.choices);

  final String shown;
  final String correct;
  final List<String> choices;
}

MemoryTask memoryTask(Random random) {
  final digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9'];
  final shown = [
    for (var i = 0; i < 3; i++) digits.removeAt(random.nextInt(digits.length)),
  ];
  final correct = shown.reversed.join();
  final choices = [correct, shown.join(), shown[1] + shown[2] + shown[0]]
    ..shuffle(random);
  return MemoryTask(shown.join(), correct, choices);
}

/// 첫 신호는 항상 '누르기'. 여섯 번 중 두 번이 '멈추기'다.
List<bool> inhibitionTasks(Random random) => [
  true,
  ...[true, true, true, false, false]..shuffle(random),
];

const colorWords = ['빨강', '파랑', '초록'];
const wordInks = [0xFFFFADA6, 0xFF75D3FF, 0xFFC8F56B];

class WordTask {
  const WordTask(this.word, this.answer, this.ink);

  /// 화면에 쓰는 글자.
  final String word;

  /// 정답: 칠해진 색의 이름. 글자 뜻과 항상 다르다.
  final String answer;
  final int ink;
}

WordTask wordTask(Random random) {
  final index = random.nextInt(colorWords.length);
  final ink = (index + 1 + random.nextInt(2)) % colorWords.length;
  return WordTask(colorWords[index], colorWords[ink], wordInks[ink]);
}

// ── 선 따라 그리기 (320×240 좌표) ──────────────────────────────

enum TraceShape {
  heart('하트'),
  circle('원'),
  zigzag('지그재그');

  const TraceShape(this.title);
  final String title;

  List<Point<double>> get points => switch (this) {
    heart => _curve(80, (f) {
      final t = 1.35 + f * (2 * pi - .4);
      final s = sin(t);
      return Point(
        160 + 6.3 * 16 * s * s * s,
        116 -
            5.8 * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)),
      );
    }),
    circle => _curve(72, (f) {
      final t = .25 + f * (2 * pi - .5);
      return Point(160 + 85 * cos(t), 120 + 85 * sin(t));
    }),
    zigzag => const [
      Point(35, 205),
      Point(75, 155),
      Point(125, 180),
      Point(170, 90),
      Point(230, 120),
      Point(285, 35),
    ],
  };
}

List<Point<double>> _curve(int count, Point<double> Function(double) at) => [
  for (var i = 0; i <= count; i++) at(i / count),
];

class TraceResult {
  const TraceResult({
    required this.shape,
    this.accuracy = 0,
    this.coverage = 0,
    this.meanError = 0,
    this.p90Error = 0,
    this.lengthRatio = 0,
    this.backtrackRatio = 0,
  });

  final TraceShape shape;
  final int accuracy;
  final int coverage;
  final double meanError;
  final double p90Error;
  final double lengthRatio;
  final double backtrackRatio;

  int get correct {
    if (coverage == 0) return 0;
    if (coverage >= 98 &&
        accuracy >= 97 &&
        meanError <= 4 &&
        p90Error <= 8 &&
        lengthRatio <= 1.18 &&
        backtrackRatio <= .05) {
      return 5;
    }
    if (coverage >= 80 &&
        accuracy >= 70 &&
        meanError <= 18 &&
        lengthRatio <= 1.7 &&
        backtrackRatio <= .25) {
      return 3;
    }
    return 1;
  }
}

/// 점에서 중심선까지의 가장 짧은 거리. 그리는 동안의 진동 세기를 고른다.
double distanceToPath(Point<double> p, List<Point<double>> path) {
  var best = double.infinity;
  for (var i = 1; i < path.length; i++) {
    final a = path[i - 1], b = path[i];
    final dx = b.x - a.x, dy = b.y - a.y;
    final size = dx * dx + dy * dy;
    final t = size == 0
        ? 0.0
        : (((p.x - a.x) * dx + (p.y - a.y) * dy) / size).clamp(0.0, 1.0);
    best = min(best, p.distanceTo(Point(a.x + t * dx, a.y + t * dy)));
  }
  return best;
}

TraceResult evaluateTrace(List<Point<double>> points, TraceShape shape) {
  final empty = TraceResult(shape: shape);
  if (points.isEmpty ||
      points.any(
        (p) =>
            !p.x.isFinite ||
            !p.y.isFinite ||
            p.x.abs() > 1e4 ||
            p.y.abs() > 1e4,
      )) {
    return empty;
  }
  final path = shape.points;
  if (points.first.distanceTo(path.first) > 18) return empty;

  final segments =
      <({Point<double> a, Point<double> b, double size, double start})>[];
  var length = 0.0;
  for (var i = 1; i < path.length; i++) {
    final size = path[i - 1].distanceTo(path[i]);
    segments.add((a: path[i - 1], b: path[i], size: size, start: length));
    length += size;
  }

  var frontier = 0.0, lastArc = 0.0, reverse = 0.0, travelled = 0.0;
  var sum = 0.0, inside = 0.0, total = 0.0;
  final errors = <({double error, double weight})>[];
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    final distance = a.distanceTo(b);
    final steps = (distance / 2).ceil();
    if (steps == 0) continue;
    final weight = distance / steps;
    travelled += distance;
    for (var j = 1; j <= steps; j++) {
      final px = a.x + (b.x - a.x) * j / steps;
      final py = a.y + (b.y - a.y) * j / steps;
      var best = double.infinity;
      var arc = lastArc;
      // 진행 위치 근처만 본다. 도착점이나 가까운 가지를 건드려 건너뛸 수 없게.
      for (final s in segments) {
        final lo = max(0.0, (frontier - 48 - s.start) / s.size);
        final hi = min(1.0, (frontier + 24 - s.start) / s.size);
        if (lo > hi) continue;
        final dx = s.b.x - s.a.x, dy = s.b.y - s.a.y;
        final t = max(
          lo,
          min(hi, ((px - s.a.x) * dx + (py - s.a.y) * dy) / (s.size * s.size)),
        );
        final ex = px - s.a.x - t * dx, ey = py - s.a.y - t * dy;
        final error = sqrt(ex * ex + ey * ey);
        if (error < best) {
          best = error;
          arc = s.start + t * s.size;
        }
      }
      total += weight;
      sum += best * weight;
      errors.add((error: best, weight: weight));
      if (best <= 12) inside += weight;
      if (best <= 18) {
        reverse += max(0.0, lastArc - arc);
        lastArc = arc;
        frontier = max(frontier, arc);
      }
    }
  }
  if (total == 0) return empty;

  errors.sort((x, y) => x.error.compareTo(y.error));
  var accumulated = 0.0, p90 = 0.0;
  for (final e in errors) {
    accumulated += e.weight;
    p90 = e.error;
    if (accumulated >= total * .9) break;
  }
  double round2(double v) => (v * 100).round() / 100;
  return TraceResult(
    shape: shape,
    accuracy: (inside / total * 100).round(),
    // 끝까지 그린 경우의 부동소수점 오차(99.9999…)가 내림에서 1%를 깎지 않게 한다.
    coverage: (frontier / length * 100 + 1e-9).floor(),
    meanError: round2(sum / total),
    p90Error: round2(p90),
    lengthRatio: round2(travelled / length),
    backtrackRatio: round2(reverse / length),
  );
}
