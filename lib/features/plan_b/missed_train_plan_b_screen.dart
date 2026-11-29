import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/formatters.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../platform/checker_navigation.dart';
import '../shared/share_message.dart';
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

  Future<void> _share(BuildContext context) =>
      shareMessage(context, planBMessage(plan, now));

  Future<void> _openTaxi(BuildContext context) async {
    final opened = await AppScope.of(context).share.openTaxiApp();
    if (!opened && context.mounted) {
      showAppSnack(context, '택시 앱을 열지 못했어요. 직접 실행해주세요');
    }
  }

  Future<void> _openTransitDirections(BuildContext context) async {
    final opened = await AppScope.of(
      context,
    ).share.openTransitDirections(plan.origin, plan.destination);
    if (!opened && context.mounted) {
      showAppSnack(context, '카카오맵에서 출발역과 도착역을 직접 검색해주세요');
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final percent = plan.taxiPercentAt(now);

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
                    StatusBadge(
                      plan.timetableDate == null ? '예상 시각 경과' : '막차 종료',
                    ),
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
                  plan.timetableDate == null
                      ? '${plan.destination.name}행 예상 막차 시간이 지났어요'
                      : '${plan.destination.name}행 막차 시간이 지났어요',
                  style: AppText.headline,
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: AppText.label,
                    children: [
                      TextSpan(
                        text: percent > 0
                            ? '지금 택시를 타면 할증 $percent% 포함 '
                            : '지금 택시를 타면 ',
                      ),
                      TextSpan(
                        text: won(plan.taxiFareAt(now)),
                        style: AppText.figure(size: 14, color: AppColors.coral),
                      ),
                      const TextSpan(text: ' 예상'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('심야 대중교통', style: AppText.sectionTitle),
                const SizedBox(height: 8),
                const Text(
                  '심야버스 운행 여부와 첫차 시간은 지도에서 확인하세요.',
                  style: AppText.caption,
                ),
                const SizedBox(height: 12),
                SecondaryCta(
                  label: '카카오맵에서 대중교통 확인',
                  onPressed: () => _openTransitDirections(context),
                ),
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
          SizedBox(
            width: double.infinity,
            child: SizedBox(
              height: 52,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.cream,
                  side: const BorderSide(color: AppColors.textSecondary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.cta),
                  ),
                ),
                onPressed: () => _openTaxi(context),
                child: const Text('택시 호출 앱 바로 열기'),
              ),
            ),
          ),
          if (canReturnToChecker) ...[
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                minimumSize: const Size(160, 44),
              ),
              onPressed: returnToChecker,
              child: const Text('술취했어?로 돌아가기'),
            ),
          ],
        ],
      ),
    );
  }
}
