import 'package:flutter/material.dart';

import 'motion.dart';
import 'tokens.dart';

/// 테두리 없는 매트 카드.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.card),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: child,
    );
  }
}

class Hairline extends StatelessWidget {
  const Hairline({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: double.infinity,
    height: 1,
    child: ColoredBox(color: AppColors.hairline),
  );
}

/// 금액·시각처럼 한 줄을 지켜야 하는 고정폭 숫자.
class Figure extends StatelessWidget {
  const Figure(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: style ?? AppText.figure(),
        softWrap: false,
        maxLines: 1,
      ),
    );
  }
}

/// 코랄 긴급 배지 / 중립 배지.
class StatusBadge extends StatelessWidget {
  const StatusBadge(
    this.text, {
    super.key,
    this.urgent = true,
    this.compact = false,
  });

  final String text;
  final bool urgent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.durationOf(context, AppMotion.defaultEffects),
      curve: AppMotion.defaultEffects.curve,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 14,
        vertical: compact ? 3 : 7,
      ),
      decoration: BoxDecoration(
        color: urgent ? AppColors.coral : AppColors.pill,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        text,
        softWrap: false,
        maxLines: 1,
        style: AppText.badge.copyWith(
          fontSize: compact ? 11 : 12.5,
          // 대비는 2.8:1이지만 어두운 글자보다 흰 글자를 쓰기로 했다(2026-11-30).
          color: urgent ? Colors.white : AppColors.cream,
        ),
      ),
    );
  }
}

/// 크림 아이보리 메인 CTA(56dp).
class PrimaryCta extends StatelessWidget {
  const PrimaryCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// 처리 중: 회전 표시를 보이고 다시 누르지 못하게 한다.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null || busy;
    return AnimatedOpacity(
      opacity: enabled ? 1 : 0.38,
      duration: AppMotion.durationOf(context, AppMotion.defaultEffects),
      curve: AppMotion.defaultEffects.curve,
      child: Pressable(
        enabled: enabled,
        child: Material(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(AppRadius.cta),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onPressed,
            child: SizedBox(
              height: AppSize.cta,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.obsidian,
                        semanticsLabel: '처리 중',
                      ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 20, color: AppColors.obsidian),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: AppText.cta,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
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

/// 누른 일이 끝날 때까지 회전 표시를 보이는 주 버튼. 짧은 진동도 준다.
class AsyncCta extends StatefulWidget {
  const AsyncCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final Future<void> Function() onPressed;

  @override
  State<AsyncCta> createState() => _AsyncCtaState();
}

class _AsyncCtaState extends State<AsyncCta> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    tapFeedback();
    setState(() => _busy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PrimaryCta(
    label: widget.label,
    icon: widget.icon,
    busy: _busy,
    onPressed: _run,
  );
}

/// 다크 슬레이트 보조 버튼(52dp).
class SecondaryCta extends StatelessWidget {
  const SecondaryCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      enabled: onPressed != null,
      child: Material(
        color: AppColors.pill,
        borderRadius: BorderRadius.circular(AppRadius.control),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: AppSize.secondaryCta,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: AppColors.cream),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: AppText.bodyStrong.copyWith(fontSize: 14.5),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 뒤로가기 + 제목 헤더(56dp, 뒤로가기 터치 48dp).
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
  });

  final String title;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.header,
      child: Padding(
        padding: const EdgeInsets.only(left: 8, right: AppSpace.screen),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                onPressed: onBack,
                tooltip: '뒤로',
                icon: const Icon(Icons.arrow_back, color: AppColors.cream),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                title,
                style: AppText.screenTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// 크림 트랙 + 옵시디언 썸 토글.
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: semanticLabel,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                tapFeedback();
                onChanged!(!value);
              },
        child: SizedBox(
          width: 56,
          height: AppSize.touch,
          child: Center(
            child: AnimatedContainer(
              // 트랙 색은 효과 스프링, 썸 이동은 빠른 공간 스프링.
              duration: AppMotion.durationOf(context, AppMotion.defaultEffects),
              curve: AppMotion.defaultEffects.curve,
              width: 52,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? AppColors.cream : AppColors.pill,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: AnimatedAlign(
                duration: AppMotion.durationOf(context, AppMotion.fastSpatial),
                curve: AppMotion.fastSpatial.curve,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: AnimatedContainer(
                  duration: AppMotion.durationOf(
                    context,
                    AppMotion.defaultEffects,
                  ),
                  curve: AppMotion.defaultEffects.curve,
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: value ? AppColors.obsidian : AppColors.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 화면 공통 골격: 헤더·스크롤 본문·하단 고정 액션.
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    super.key,
    required this.header,
    required this.body,
    this.bottom,
  });

  final Widget header;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(child: body),
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  8,
                  AppSpace.screen,
                  16,
                ),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

void showAppSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
