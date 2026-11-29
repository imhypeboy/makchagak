import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import 'check_rules.dart';
import 'check_widgets.dart';
import 'result_screen.dart';
import 'trace_board.dart';

/// 게임 한 종목. 화면이 가려지거나 막차를 확인하러 가면 타이머를 멈추고,
/// 돌아오면 판정이 끝난 회차는 남긴 채 진행 중이던 회차를 다시 시작한다.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.game,
    required this.openRoute,
    this.shape = TraceShape.heart,
    this.random,
  });

  final Game game;
  final Future<void> Function(BuildContext context) openRoute;
  final TraceShape shape;

  /// 테스트에서 문제를 고정한다.
  final Random? random;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final Random _random = widget.random ?? Random();
  late final List<bool> _signals = inhibitionTasks(_random);
  late TraceShape _shape = widget.shape;

  Timer? _timer;

  /// 일시정지에서 돌아올 때 다시 실행할 단계. null이면 아직 시작 전.
  VoidCallback? _resume;
  bool _started = false;
  bool _paused = false;

  /// 판정이 끝난 회차 수.
  int _done = 0;
  int _correct = 0;
  String _message = '';

  // 반응 타일
  final _hits = <double>[];
  final _stopwatch = Stopwatch();
  int? _lit;
  int? _previousTile;

  /// 판정이 끝난 뒤 맞음·틀림 색으로 잠깐 표시하는 칸.
  int? _marked;
  bool _markedRight = false;

  /// 방금 고른 보기.
  String? _picked;

  // 숫자·색깔
  MemoryTask? _memory;
  bool _showNumber = false;
  WordTask? _word;
  bool _answered = false;

  // 누르기와 멈추기: null=대기, true=누르기, false=멈추기
  bool? _signal;

  // 선 그리기: 다시 그리기를 누를 때마다 판을 새로 만든다.
  int _traceAttempt = 0;

  Game get _game => widget.game;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _pause() {
    if (!_started || _paused || !mounted) return;
    _timer?.cancel();
    _stopwatch.stop();
    setState(() => _paused = true);
  }

  void _continue() {
    setState(() => _paused = false);
    _resume?.call();
  }

  void _after(Duration delay, VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (mounted) action();
    });
  }

  void _start() {
    setState(() => _started = true);
    switch (_game) {
      case Game.reaction:
        _waitForTile();
      case Game.memory:
        _askMemory();
      case Game.inhibition:
        _askSignal();
      case Game.word:
        _askWord();
      case Game.trace:
        _resume = () => setState(() => _traceAttempt++);
    }
  }

  void _finish([TraceResult? trace]) {
    _timer?.cancel();
    final record = switch (_game) {
      Game.reaction => GameRecord(
        _game,
        _hits.length,
        reactionMs: medianReaction(_hits),
      ),
      Game.trace => GameRecord(_game, trace!.correct, trace: trace),
      _ => GameRecord(_game, _correct),
    };
    Navigator.of(context).pushReplacement(
      AppPageRoute<void>(
        builder: (_) =>
            ResultScreen(record: record, openRoute: widget.openRoute),
      ),
    );
  }

  /// 판정이 끝난 뒤 잠깐 보여 주고 다음 회차로 넘어간다.
  void _advanceAfter(Duration delay, VoidCallback next) {
    void advance() => _done < _game.rounds ? next() : _finish();
    _resume = advance;
    _after(delay, advance);
  }

  // ── 반응 타일 ────────────────────────────────────────────────

  void _waitForTile() {
    _resume = _waitForTile;
    setState(() {
      _lit = null;
      _marked = null;
      _message = '밝아지는 칸을 기다리세요.';
    });
    _after(Duration(milliseconds: 650 + _random.nextInt(700)), () {
      final target = nextTile(_previousTile, _random);
      setState(() {
        _lit = target;
        _message = '${target + 1}번 타일을 누르세요';
      });
      // 신호가 화면에 그려진 뒤부터 잰다.
      _stopwatch.reset();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _lit != target || _paused) return;
        _stopwatch.start();
        _after(tileTimeLimit, () => _finishTile(null, '이번 신호를 놓쳤어요.', target));
      });
    });
  }

  void _pickTile(int index) {
    if (_lit == null || !_stopwatch.isRunning) return;
    final elapsed = _stopwatch.elapsedMicroseconds / 1000;
    if (elapsed > tileTimeLimit.inMilliseconds) {
      _finishTile(null, '이번 신호를 놓쳤어요.', index);
    } else if (index != _lit) {
      _finishTile(null, '다른 칸을 눌렀어요.', index);
    } else {
      _finishTile(max(1, elapsed), '맞았어요.', index);
    }
  }

  void _finishTile(double? reaction, String message, int marked) {
    _stopwatch.stop();
    _previousTile = _lit;
    if (reaction != null) _hits.add(reaction);
    setState(() {
      _lit = null;
      _marked = marked;
      _markedRight = reaction != null;
      _done++;
      _message = message;
    });
    _advanceAfter(const Duration(milliseconds: 500), _waitForTile);
  }

  // ── 숫자 거꾸로 ──────────────────────────────────────────────

  void _askMemory() {
    _resume = _askMemory;
    setState(() {
      _memory = memoryTask(_random);
      _showNumber = true;
      _answered = false;
      _picked = null;
      _message = '';
    });
    _after(
      const Duration(milliseconds: 3200),
      () => setState(() => _showNumber = false),
    );
  }

  void _answerMemory(String choice) {
    if (_answered) return;
    _answered = true;
    final right = choice == _memory!.correct;
    if (right) _correct++;
    setState(() {
      _picked = choice;
      _done++;
      _message = right ? '맞았어요.' : '정답은 ${_memory!.correct}이에요.';
    });
    _advanceAfter(const Duration(milliseconds: 600), _askMemory);
  }

  // ── 누르기와 멈추기 ──────────────────────────────────────────

  void _askSignal() {
    _resume = _askSignal;
    setState(() {
      _signal = null;
      _answered = false;
      _message = '기다려 주세요';
    });
    _after(Duration(milliseconds: 650 + _random.nextInt(450)), () {
      final go = _signals[_done];
      setState(() {
        _signal = go;
        _message = go ? '누르기' : '멈추기';
      });
      _after(const Duration(milliseconds: 1600), () => _finishSignal(false));
    });
  }

  void _finishSignal(bool tapped) {
    if (_answered || _signal == null) return;
    _answered = true;
    final right = tapped == _signals[_done];
    if (right) _correct++;
    setState(() {
      _signal = null;
      _done++;
      _message = right ? '맞았어요' : '다음 신호를 볼게요';
    });
    _advanceAfter(const Duration(milliseconds: 450), _askSignal);
  }

  // ── 색깔에 집중 ──────────────────────────────────────────────

  void _askWord() {
    _resume = _askWord;
    setState(() {
      _word = wordTask(_random);
      _answered = false;
      _picked = null;
      _message = '';
    });
    _after(const Duration(seconds: 5), () => _answerWord(null));
  }

  void _answerWord(String? choice) {
    if (_answered) return;
    _answered = true;
    final right = choice == _word!.answer;
    if (right) _correct++;
    setState(() {
      _picked = choice;
      _done++;
      _message = right ? '맞았어요.' : '칠해진 색은 ${_word!.answer}이에요.';
    });
    _advanceAfter(const Duration(seconds: 1), _askWord);
  }

  // ── 화면 ─────────────────────────────────────────────────────

  static const _instructions = {
    Game.reaction: '밝아진 칸을 바로 누르세요. 다섯 번이면 끝나요.',
    Game.memory: '세 자리 숫자를 기억한 뒤 거꾸로 골라요. 총 두 번이에요.',
    Game.inhibition: '‘누르기’가 보이면 누르고 ‘멈추기’가 보이면 기다리세요.',
    Game.word: '글자의 뜻이 아니라 칠해진 색을 골라요. 파란색으로 쓴 ‘빨강’은 파랑이 정답이에요.',
    Game.trace: '시작점부터 도착점까지 손을 떼지 않고 중심선을 따라 그려요. 천천히 해도 괜찮아요.',
  };

  @override
  Widget build(BuildContext context) {
    final round = min(_done + 1, _game.rounds);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const BackHeader(),
            Expanded(
              child: SingleChildScrollView(
                // 선을 그리는 손가락을 스크롤이 가로채지 않게 한다.
                physics: _game == Game.trace && _started
                    ? const NeverScrollableScrollPhysics()
                    : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.screen,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_started && _game != Game.trace) ...[
                      Text('$round / ${_game.rounds}', style: AppText.label),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: _done / _game.rounds,
                        minHeight: 12,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        color: CheckColors.play,
                        backgroundColor: AppColors.pill,
                        semanticsLabel: '게임 진행 상황',
                        semanticsValue: '${_game.rounds}번 중 $_done번 완료',
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      _game.title,
                      style: AppText.headline.copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: 8),
                    Text(_instructions[_game]!, style: AppText.label),
                    const SizedBox(height: 24),
                    _stage(),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                8,
                AppSpace.screen,
                12,
              ),
              child: CheckButton(
                label: '막차 확인하기',
                kind: CheckButtonKind.route,
                onPressed: () {
                  _pause();
                  widget.openRoute(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stage() {
    if (!_started) {
      return CheckButton(label: '게임 시작', onPressed: _start);
    }
    if (_paused) {
      return Column(
        children: [
          const Text('잠깐 멈췄어요.', style: AppText.label),
          const SizedBox(height: 12),
          CheckButton(label: '이어서 하기', onPressed: _continue),
        ],
      );
    }
    return switch (_game) {
      Game.reaction => _reactionStage(),
      Game.memory => _memoryStage(),
      Game.inhibition => _inhibitionStage(),
      Game.word => _wordStage(),
      Game.trace => TraceBoard(
        key: ValueKey((_shape, _traceAttempt)),
        shape: _shape,
        onShape: (shape) => setState(() => _shape = shape),
        onRetry: () => setState(() => _traceAttempt++),
        onDone: _finish,
      ),
    };
  }

  Widget _cue() => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      liveRegion: true,
      child: Text(_message, textAlign: TextAlign.center, style: AppText.body),
    ),
  );

  Widget _reactionStage() => Column(
    children: [
      GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 9,
        crossAxisSpacing: 9,
        childAspectRatio: 1.15,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < tileCount; i++)
            Semantics(
              button: true,
              label: '${i + 1}번 타일',
              excludeSemantics: true,
              onTap: () => _pickTile(i),
              child: GestureDetector(
                // 손가락이 닿는 순간을 잰다.
                onTapDown: (_) => _pickTile(i),
                child: DecoratedBox(
                  key: ValueKey(_lit == i ? 'tile-lit' : 'tile-$i'),
                  decoration: BoxDecoration(
                    color: _lit == i
                        ? CheckColors.play
                        : _marked == i
                        ? (_markedRight ? CheckColors.green : CheckColors.red)
                        : AppColors.pill,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Center(
                    child: Text(
                      '${i + 1}',
                      style: AppText.figure(
                        size: 32,
                        color: _lit == i || _marked == i
                            ? CheckColors.onPlay
                            : AppColors.cream,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      _cue(),
    ],
  );

  /// 답한 뒤에는 정답을 초록, 잘못 고른 보기를 빨강으로 표시한다.
  Color? _flashFor(String choice, String answer) {
    if (!_answered) return null;
    if (choice == answer) return CheckColors.green;
    return choice == _picked ? CheckColors.red : null;
  }

  Widget _options(
    List<String> choices,
    ValueChanged<String> onPick, {
    required String answer,
  }) => Column(
    children: [
      for (final choice in choices)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CheckButton(
            key: ValueKey('choice-$choice'),
            label: choice,
            kind: CheckButtonKind.outline,
            flash: _flashFor(choice, answer),
            onPressed: _answered ? null : () => onPick(choice),
          ),
        ),
    ],
  );

  Widget _memoryStage() {
    final task = _memory!;
    if (_showNumber) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            task.shown,
            key: const ValueKey('number'),
            style: AppText.heroTime.copyWith(fontSize: 56, letterSpacing: 8),
          ),
        ),
      );
    }
    return Column(
      children: [
        const Text('방금 본 숫자를 거꾸로 골라요.', style: AppText.body),
        const SizedBox(height: 16),
        _options(task.choices, _answerMemory, answer: task.correct),
        _cue(),
      ],
    );
  }

  Widget _inhibitionStage() {
    final go = _signal;
    return Semantics(
      button: true,
      liveRegion: true,
      child: GestureDetector(
        onTapDown: (_) => _finishSignal(true),
        child: Container(
          height: 200,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: go == true ? CheckColors.play : AppColors.pill,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: go == false
                ? Border.all(color: CheckColors.red, width: 3)
                : null,
          ),
          child: Text(
            _message,
            style: AppText.headline.copyWith(
              fontSize: 30,
              color: go == true ? CheckColors.onPlay : AppColors.cream,
            ),
          ),
        ),
      ),
    );
  }

  Widget _wordStage() {
    final task = _word!;
    return Column(
      children: [
        SizedBox(
          height: 110,
          child: Center(
            child: Text(
              task.word,
              key: const ValueKey('color-word'),
              style: TextStyle(
                fontSize: 54,
                fontWeight: FontWeight.w700,
                color: Color(task.ink),
              ),
            ),
          ),
        ),
        _options(colorWords, _answerWord, answer: task.answer),
        _cue(),
      ],
    );
  }
}
