import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/formatters.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../state/app_controller.dart';

/// [F-03] 시간대별 택시 할증 비교.
class TaxiSurchargeCompareScreen extends StatelessWidget {
  const TaxiSurchargeCompareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return ValueListenableBuilder<DateTime>(
      valueListenable: controller.now,
      builder: (context, now, _) {
        final plan = controller.planAt(now);
        return ScreenScaffold(
          header: ScreenHeader(
            title: '시간대별 택시 할증 비교',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: plan == null
              ? const Center(child: Text('도착지를 먼저 정해주세요', style: AppText.label))
              : _Body(plan: plan, now: now),
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '탑승 시간 기준 정산 · 경로에 따라 상이할 수 있음',
                textAlign: TextAlign.center,
                style: AppText.captionMuted,
              ),
              const SizedBox(height: 12),
              PrimaryCta(
                label: '확인',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.plan, required this.now});

  final NightPlan plan;
  final DateTime now;

  static String _clock(int minute) {
    final hour = (minute ~/ 60) % 24;
    return '${hour.toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final current = plan.bandAt(now);
    final peak = plan.taxiBands.reduce((a, b) => b.percent > a.percent ? b : a);
    // 새벽 2시 이후 구간은 그 시간대에 들어섰을 때만 보여준다.
    final bands = [
      for (final band in plan.taxiBands)
        if (band.startMinute <= peak.startMinute || band == current) band,
    ];
    final missed = plan.phaseAt(now) == PlanPhase.missed;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        16,
      ),
      children: [
        Text(
          '${plan.origin.name} → ${plan.destination.name} · ${plan.distanceKm.toStringAsFixed(1)}km',
          style: AppText.captionMuted.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.card),
          child: Column(
            children: [
              for (final band in bands) ...[
                _Row(
                  title:
                      '${_clock(band.startMinute)} – ${_clock(band.endMinute)}',
                  subtitle: band == peak
                      ? '집중 할증 ${band.percent}% 구간'
                      : '심야 할증 ${band.percent}%',
                  amount: won(band.fare),
                  badge: band == current ? '지금' : null,
                  emphasized: band == peak,
                ),
                const Hairline(),
              ],
              _Row(
                title: missed
                    ? '막차 탑승 · ${hhmm(plan.lastTrainAt)} 출발 종료'
                    : '막차 탑승 · ${hhmm(plan.lastTrainAt)} 출발',
                subtitle: missed ? '오늘은 끊겼어요' : '${won(plan.savings)} 절약',
                amount: won(plan.transitFare),
                strongTitle: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.subtitle,
    required this.amount,
    this.badge,
    this.emphasized = false,
    this.strongTitle = false,
  });

  final String title;
  final String subtitle;
  final String amount;
  final String? badge;
  final bool emphasized;
  final bool strongTitle;

  @override
  Widget build(BuildContext context) {
    final bold = emphasized || strongTitle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (badge != null) ...[
                      StatusBadge(badge!, compact: true),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                          fontSize: emphasized ? 16 : 15,
                          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                          color: bold
                              ? AppColors.cream
                              : AppColors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  // 할증률과 절약액은 판단에 필요한 정보라 읽히는 밝기로 둔다.
                  style: AppText.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Figure(
            amount,
            style: AppText.figure(
              size: emphasized ? 22 : 17,
              color: emphasized ? AppColors.coral : AppColors.cream,
            ),
          ),
        ],
      ),
    );
  }
}
