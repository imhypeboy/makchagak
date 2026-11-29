import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import 'check_rules.dart';
import 'check_widgets.dart';
import 'game_screen.dart';

/// 앱의 첫 화면. 게임으로 가볍게 체크하거나 바로 막차를 확인한다.
class CheckHomeScreen extends StatelessWidget {
  const CheckHomeScreen({super.key, required this.openRoute});

  /// 막차 화면 열기. 게임·결과 화면에도 그대로 넘긴다.
  final Future<void> Function(BuildContext context) openRoute;

  void _start(BuildContext context, Game game) => pushScreen<void>(
    context,
    (_) => GameScreen(game: game, openRoute: openRoute),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            12,
            AppSpace.screen,
            24,
          ),
          children: [
            const Text('막차각', style: AppText.logo),
            const SizedBox(height: 16),
            const _Hero(),
            const SizedBox(height: 16),
            CheckButton(
              label: '체크 시작',
              onPressed: () {
                tapFeedback();
                _start(context, Game.reaction);
              },
            ),
            const SizedBox(height: 10),
            CheckButton(
              label: '막차 확인하기',
              kind: CheckButtonKind.route,
              onPressed: () => openRoute(context),
            ),
            const SizedBox(height: 16),
            _Disclosure(
              title: '다른 게임 고르기',
              child: GameCardStrip(
                games: Game.values,
                onPick: (game) => _start(context, game),
              ),
            ),
            const SizedBox(height: 12),
            const _Disclosure(title: '게임 방법', child: _Guide()),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: AspectRatio(
        aspectRatio: 7 / 8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/check/home-diorama.webp',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              excludeFromSemantics: true,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x99161412),
                    Color(0x00161412),
                    Color(0x0008090C),
                    Color(0xD908090C),
                  ],
                  stops: [0, .4, .68, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.card),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '지금 상태를\n짧게 체크해요',
                    style: AppText.headline.copyWith(fontSize: 30),
                  ),
                  Text(
                    '한 게임만 끝내도 바로 신호등으로 확인해요.',
                    style: AppText.label.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Disclosure extends StatelessWidget {
  const _Disclosure({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text(title, style: AppText.bodyStrong),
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
        children: [child],
      ),
    );
  }
}

class _Guide extends StatelessWidget {
  const _Guide();

  static const _items = {
    Game.reaction: '밝아진 칸을 5번 눌러요.',
    Game.memory: '숫자를 기억한 뒤 거꾸로 골라요. 총 2번이에요.',
    Game.inhibition: '‘누르기’일 때만 누르고 ‘멈추기’에는 기다려요. 총 6번이에요.',
    Game.word: '글자의 뜻 대신 칠해진 색을 골라요. 총 5번이에요.',
    Game.trace: '하트·원·지그재그 중 골라 밝은 중심선을 따라 그려요. 손을 떼면 결과가 나와요.',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in _items.entries) ...[
          Text(entry.key.title, style: AppText.bodyStrong),
          const SizedBox(height: 2),
          Text(entry.value, style: AppText.label),
          const SizedBox(height: 14),
        ],
        const Text(
          '게임 결과는 수행 기록이에요. 음주 상태나 운전 가능 여부를 판정하지 않아요.',
          style: AppText.caption,
        ),
      ],
    );
  }
}
