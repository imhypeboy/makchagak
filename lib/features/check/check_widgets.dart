import 'package:flutter/material.dart';

import '../../core/tokens.dart';
import 'check_rules.dart';

/// 막차 화면의 ScreenHeader와 같은 자리·모양의 뒤로 가기.
class BackHeader extends StatelessWidget {
  const BackHeader({super.key, this.left = 8});

  final double left;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.header,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: left),
          child: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: '뒤로',
            icon: const Icon(Icons.arrow_back, color: AppColors.cream),
          ),
        ),
      ),
    );
  }
}

enum CheckButtonKind { play, route, outline }

class CheckButton extends StatelessWidget {
  const CheckButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = CheckButtonKind.play,
    this.flash,
  });

  /// 판정 직후의 색(맞음·틀림). 비활성 상태에서도 이 색을 보여 준다.
  final Color? flash;

  final String label;
  final VoidCallback? onPressed;
  final CheckButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, border) = switch (kind) {
      CheckButtonKind.play => (CheckColors.play, CheckColors.onPlay, null),
      CheckButtonKind.route => (
        CheckColors.routeSurface,
        AppColors.cream,
        CheckColors.route,
      ),
      CheckButtonKind.outline => (
        Colors.transparent,
        CheckColors.playSoft,
        CheckColors.play.withValues(alpha: .45),
      ),
    };
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSize.cta),
          backgroundColor: flash ?? background,
          foregroundColor: flash == null ? foreground : AppColors.obsidian,
          disabledBackgroundColor: flash,
          disabledForegroundColor: flash == null ? null : AppColors.obsidian,
          side: flash != null
              ? BorderSide(color: flash!)
              : border == null
              ? null
              : BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.cta),
          ),
          textStyle: const TextStyle(
            fontFamily: 'NotoSansKR',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// 가로로 넘기는 게임 카드. 오른쪽 카드가 걸쳐 보여 더 있다는 걸 알린다.
class GameCardStrip extends StatelessWidget {
  const GameCardStrip({super.key, required this.games, required this.onPick});

  final Iterable<Game> games;
  final ValueChanged<Game> onPick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 216,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final game in games)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _GameCard(game: game, onTap: () => onPick(game)),
            ),
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.onTap});

  final Game game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${game.title} 시작, ${game.roundsLabel}',
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: 136,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Material(
            color: AppColors.pill,
            child: InkWell(
              key: ValueKey('game-card-${game.name}'),
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Ink.image(
                    image: AssetImage('assets/check/game-${game.name}.webp'),
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -.4),
                  ),
                  // 아래쪽 글자 자리를 어둡게 눌러 대비를 확보한다.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Color(0xEB000000),
                          Color(0xB3000000),
                          Color(0x00000000),
                        ],
                        stops: [0, .24, .62],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // '누르기와 멈추 / 기'처럼 끊기지 않게 한 줄에 맞춘다.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            game.title,
                            maxLines: 1,
                            style: AppText.sectionTitle,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${game.tag} · ${game.roundsLabel}',
                          style: AppText.captionMuted.copyWith(
                            fontSize: 11,
                            color: Colors.white70,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
