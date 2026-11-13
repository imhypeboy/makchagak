import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/formatters.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../platform/share_service.dart';
import '../../state/app_controller.dart';
import '../../state/messages.dart';

/// [F-05] 막차 종료 시 심야 귀가 플랜 B.
class MissedTrainPlanBScreen extends StatelessWidget {
  const MissedTrainPlanBScreen({
    super.key,
    required this.plan,
    required this.now,
  });

  final NightPlan plan;
  final DateTime now;

  Future<void> _share(BuildContext context) async {
    final outcome = await AppScope.of(
      context,
    ).share.shareText(planBMessage(plan, now));
    if (!context.mounted) return;
    switch (outcome) {
      case ShareOutcome.shared:
        break;
      case ShareOutcome.copied:
        showAppSnack(context, '메시지를 복사했어요. 카톡에 붙여넣어 주세요');
      case ShareOutcome.failed:
        showAppSnack(context, '공유를 열지 못했어요. 다시 시도해주세요');
    }
  }

  Future<void> _openTaxi(BuildContext context) async {
    final opened = await AppScope.of(context).share.openTaxiApp();
    if (!opened && context.mounted) {
      showAppSnack(context, '택시 앱을 열지 못했어요. 직접 실행해주세요');
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final percent = plan.taxiPercentAt(now);
    final alternatives = plan.alternativesAt(now);

    return ScreenScaffold(
      header: ScreenHeader(
        title: '심야 귀가 플랜 B',
        onBack: () => controller.dismissPlanB(plan),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.pill,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Text(
            '${plan.origin.name} 출발',
            softWrap: false,
            style: AppText.caption.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          8,
          AppSpace.screen,
          16,
        ),
        children: [
          AppCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const StatusBadge('막차 종료'),
                    const SizedBox(width: 8),
                    Text(
                      '${hhmm(now)} 기준',
                      style: AppText.captionMuted.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${plan.destination.name}행 열차가 모두 끊겼어요',
                  style: AppText.headline,
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: AppText.label,
                    children: [
                      const TextSpan(text: '지금 바로 택시 탑승 시 예상 '),
                      TextSpan(
                        text: won(plan.taxiFareAt(now)),
                        style: AppText.figure(size: 14, color: AppColors.coral),
                      ),
                      if (percent > 0) TextSpan(text: '\n(할증 $percent%)'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                for (var i = 0; i < alternatives.length; i++) ...[
                  if (i > 0) const Hairline(),
                  _AlternativeRow(alternative: alternatives[i]),
                ],
              ],
            ),
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrimaryCta(
            icon: Icons.chat_bubble,
            label: '카톡으로 귀가 경로 공유하기',
            onPressed: () => _share(context),
          ),
          const SizedBox(height: 10),
          SecondaryCta(
            label: '택시 호출 앱 바로 열기',
            onPressed: () => _openTaxi(context),
          ),
        ],
      ),
    );
  }
}

class _AlternativeRow extends StatelessWidget {
  const _AlternativeRow({required this.alternative});

  final NightAlternative alternative;

  @override
  Widget build(BuildContext context) {
    final savings = alternative.savings;
    final minutes = alternative.durationMinutes;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (savings != null || minutes != null) ...[
            Row(
              children: [
                if (savings != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pill,
                      borderRadius: BorderRadius.circular(AppRadius.badge),
                    ),
                    child: Text(
                      '${won(savings)} 절약',
                      softWrap: false,
                      style: AppText.badge.copyWith(
                        fontSize: 12,
                        color: AppColors.cream,
                      ),
                    ),
                  ),
                if (savings != null && minutes != null)
                  const SizedBox(width: 8),
                if (minutes != null)
                  Text('약 $minutes분 소요', style: AppText.captionMuted),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Text(alternative.title, style: AppText.sectionTitle),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: Text(alternative.detail, style: AppText.caption)),
              const SizedBox(width: 12),
              Figure(won(alternative.fare), style: AppText.figure(size: 18)),
            ],
          ),
        ],
      ),
    );
  }
}
