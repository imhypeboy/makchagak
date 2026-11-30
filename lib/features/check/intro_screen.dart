import 'package:flutter/material.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';

/// 처음 설치한 사람에게 한 번만 보여 주는 첫 화면.
class IntroScreen extends StatelessWidget {
  const IntroScreen({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CheckColors.night,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 짧은 화면에서는 위쪽 하늘부터 잘리고 버스와 타워는 남는다.
          Image.asset(
            'assets/check/intro.webp',
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            excludeFromSemantics: true,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                48,
                AppSpace.screen,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '막차, 놓치지 마세요',
                    textAlign: TextAlign.center,
                    style: AppText.headline.copyWith(fontSize: 30),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '일어날 시각을 잠금화면에서 알려드려요',
                    textAlign: TextAlign.center,
                    style: AppText.label.copyWith(fontSize: 15),
                  ),
                  const Spacer(),
                  PrimaryCta(
                    label: '시작하기',
                    onPressed: () {
                      tapFeedback();
                      onStart();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
