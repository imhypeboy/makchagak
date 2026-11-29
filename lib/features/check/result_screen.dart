import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import 'check_rules.dart';
import 'check_widgets.dart';
import 'game_screen.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.record,
    required this.openRoute,
  });

  final GameRecord record;
  final Future<void> Function(BuildContext context) openRoute;

  void _play(BuildContext context, Game game) =>
      Navigator.of(context).pushReplacement(
        AppPageRoute<void>(
          builder: (_) => GameScreen(
            game: game,
            openRoute: openRoute,
            // 선 그리기를 다시 하면 방금 모양을 유지한다.
            shape: record.trace?.shape ?? TraceShape.heart,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 스크롤해서 위의 ← 가 사라져도 엄지로 바로 돌아갈 수 있다.
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: const _HomePill(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            8,
            AppSpace.screen,
            // 마지막 카드가 떠 있는 알약에 가리지 않게.
            96,
          ),
          children: [
            // 목록의 좌우 여백만큼 당겨 다른 화면의 ← 와 같은 자리에 둔다.
            Transform.translate(
              offset: const Offset(8 - AppSpace.screen, 0),
              child: const BackHeader(left: 0),
            ),
            const SizedBox(height: 8),
            _SignalCard(gameGuidance(record)),
            const SizedBox(height: 12),
            const _NotAVerdict(),
            const SizedBox(height: 12),
            CheckButton(
              label: '막차 확인하기',
              kind: CheckButtonKind.route,
              onPressed: () => openRoute(context),
            ),
            const SizedBox(height: 12),
            _Record(record),
            const SizedBox(height: 12),
            CheckButton(
              label: '다시 체크',
              kind: CheckButtonKind.outline,
              onPressed: () => _play(context, record.game),
            ),
            const SizedBox(height: 20),
            const Text('다른 게임 해보기', style: AppText.sectionTitle),
            const SizedBox(height: 12),
            GameCardStrip(
              games: Game.values.where((g) => g != record.game),
              onPick: (game) => _play(context, game),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomePill extends StatelessWidget {
  const _HomePill();

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: Material(
        color: AppColors.pill,
        elevation: 6,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            tapFeedback();
            Navigator.of(context).maybePop();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 20, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: CheckColors.route,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_back,
                    size: 20,
                    color: AppColors.obsidian,
                  ),
                ),
                const SizedBox(width: 12),
                const Text('처음으로 돌아가기', style: AppText.bodyStrong),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 초록불이 "운전해도 된다"로 읽히지 않게, 모든 결과에 늘 보여 준다.
class _NotAVerdict extends StatelessWidget {
  const _NotAVerdict();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: AppColors.textSecondary),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            '게임 반응만 본 기록이에요.\n'
            '운전해도 되는지는 알 수 없어요.\n'
            '술을 마셨다면 운전하지 마세요.',
            style: AppText.label,
          ),
        ),
      ],
    );
  }
}

class _SignalCard extends StatelessWidget {
  const _SignalCard(this.guidance);

  final Guidance guidance;

  @override
  Widget build(BuildContext context) {
    final (color, surface) = switch (guidance.signal) {
      Signal.red => (CheckColors.red, CheckColors.redSurface),
      Signal.yellow => (CheckColors.yellow, CheckColors.yellowSurface),
      Signal.green => (CheckColors.green, CheckColors.greenSurface),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpace.card),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          // 위치와 색 이름(라벨)이 같은 뜻을 전한다.
          ExcludeSemantics(child: _Lamps(guidance.signal, color)),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  guidance.label,
                  style: AppText.bodyStrong.copyWith(color: color),
                ),
                const SizedBox(height: 8),
                Text(guidance.title, style: AppText.headline),
                const SizedBox(height: 8),
                Text(guidance.detail, style: AppText.label),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 세 칸 신호등. 켜진 불이 0.5초마다 깜빡인다.
/// 휴대폰에서 애니메이션을 줄이도록 설정했으면 켜진 채로 둔다.
class _Lamps extends StatefulWidget {
  const _Lamps(this.lit, this.color);

  final Signal lit;
  final Color color;

  @override
  State<_Lamps> createState() => _LampsState();
}

class _LampsState extends State<_Lamps> {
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final signal in Signal.values)
          AnimatedContainer(
            key: ValueKey('lamp-${signal.name}'),
            duration: AppMotion.durationOf(context, AppMotion.fastEffects),
            width: 26,
            height: 26,
            margin: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: signal != widget.lit
                  ? Colors.black38
                  : widget.color.withValues(alpha: _on ? 1 : .25),
            ),
          ),
      ],
    );
  }
}

class _Record extends StatelessWidget {
  const _Record(this.record);

  final GameRecord record;

  static String _number(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  @override
  Widget build(BuildContext context) {
    final trace = record.trace;
    final count = '${record.attempts}번 중 ${record.correct}번';
    // 신호등을 정한 정답 수를 먼저 보여 주고, 반응 시간은 참고 값으로 아래에 둔다.
    final rows = <(String, String)>[
      if (trace != null) ...[
        ('그린 모양', trace.shape.title),
        ('끝까지 그린 정도', '${trace.coverage}%'),
        ('선 위로 그린 정도', '${trace.accuracy}%'),
        ('선에서 벗어난 거리', '평균 ${_number(trace.meanError)}px'),
        ('되돌아가며 그린 구간', '${(trace.backtrackRatio * 100).round()}%'),
      ] else
        (
          switch (record.game) {
            Game.reaction => '맞힌 타일',
            Game.inhibition => '맞게 반응한 횟수',
            Game.word => '맞힌 색',
            _ => '맞힌 문제',
          },
          count,
        ),
      if (record.game == Game.reaction)
        (
          '평균 반응 시간',
          record.reactionMs == null
              ? '맞힌 타일이 없어요'
              : '${(record.reactionMs! / 1000).toStringAsFixed(2)}초',
        ),
    ];
    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text('${record.game.title} 상세 기록', style: AppText.bodyStrong),
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: AppColors.textSecondary,
        collapsedIconColor: AppColors.textSecondary,
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpace.card,
          0,
          AppSpace.card,
          AppSpace.card,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: AppText.body)),
                  Text(value, style: AppText.figure(size: 16)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (record.game == Game.reaction) ...[
            const Text(
              '버튼 하나만 누르는 반응 검사의 평균은 0.28초예요(Human Benchmark). 이 게임은 밝아진 타일을 찾아서 누르니 보통 더 오래 걸려요. 반응 시간은 신호등 색에 쓰지 않아요.',
              style: AppText.caption,
            ),
            const SizedBox(height: 8),
          ],
          Text(
            trace != null
                ? '끝까지, 선 위로 그릴수록 초록불에 가까워요. 벗어난 거리와 되돌아간 구간은 작을수록 좋아요.'
                : signalRuleText(record.attempts),
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}
