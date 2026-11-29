import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/formatters.dart';
import '../../core/motion.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../platform/checker_navigation.dart';
import '../shared/share_message.dart';
import '../../state/app_controller.dart';
import '../../state/messages.dart';
import '../origin/origin_hub_selection_screen.dart';
import '../shared/exact_alarm_notice.dart';
import '../settings/destination_settings_screen.dart';
import '../taxi/taxi_surcharge_compare_screen.dart';

/// [F-01] 메인 대시보드.
class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key, required this.plan, required this.now});

  /// 도착지가 없거나 출발역과 같으면 null.
  final NightPlan? plan;
  final DateTime now;

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen>
    with SingleTickerProviderStateMixin {
  /// 카드 진입 모션은 앱을 켠 뒤 한 번만 보여준다.
  static bool _introPlayed = false;

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: RiseIn.totalDuration(RiseIn.slots),
    value: _introPlayed ? 1 : 0,
  );
  bool _locating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introPlayed) return;
    _introPlayed = true;
    if (AppMotion.reduced(context)) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _openOrigin({bool locationMissed = false}) => pushScreen<void>(
    context,
    (_) => OriginHubSelectionScreen(locationMissed: locationMissed),
  );

  Future<void> _openSettings() =>
      pushScreen<void>(context, (_) => const DestinationSettingsScreen());

  Future<void> _refreshLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    final controller = AppScope.of(context);
    final result = await controller.refreshLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    switch (result) {
      case LocationRefreshResult.switched:
        showAppSnack(context, '현위치 기준 ${controller.origin.name}으로 바꿨어요');
      case LocationRefreshResult.unchanged:
        showAppSnack(context, '지금 ${controller.origin.name} 근처에 있어요');
      case LocationRefreshResult.notFound:
        await _openOrigin(locationMissed: true);
    }
  }

  Future<void> _shareLeaving(NightPlan plan) =>
      shareMessage(context, leavingMessage(plan));

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final plan = widget.plan;
    final now = widget.now;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              originName: controller.origin.name,
              locating: _locating,
              onOriginTap: _openOrigin,
              onRefresh: _refreshLocation,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshLocation,
                color: AppColors.obsidian,
                backgroundColor: AppColors.cream,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    8,
                    AppSpace.screen,
                    16,
                  ),
                  children: plan == null
                      ? [
                          RiseIn(
                            animation: _intro,
                            index: 0,
                            child: _SetupCard(
                              sameStation: controller.sameOriginAndDestination,
                            ),
                          ),
                        ]
                      : [
                          if (controller.defenseArmedFor(plan) &&
                              !controller.exactAlarmAllowed) ...[
                            const ExactAlarmCard(),
                            const SizedBox(height: AppSpace.gap),
                          ],
                          RiseIn(
                            animation: _intro,
                            index: 0,
                            child: _HeroCard(
                              plan: plan,
                              now: now,
                              vibrateArmed:
                                  controller.defenseArmedFor(plan) &&
                                  controller.vibrateAlert,
                            ),
                          ),
                          const SizedBox(height: AppSpace.gap),
                          RiseIn(
                            animation: _intro,
                            index: 1,
                            child: _FareCard(plan: plan),
                          ),
                          const SizedBox(height: AppSpace.gap),
                          RiseIn(
                            animation: _intro,
                            index: 2,
                            child: _DestinationCard(
                              plan: plan,
                              defenseLabel: controller.defenseArmedFor(plan)
                                  ? controller.exactAlarmAllowed
                                        ? '${daysLabel(controller.defenseDays)} 자동 방어 켜짐'
                                        : '알람이 늦을 수 있어요'
                                  : null,
                              onChange: _openSettings,
                            ),
                          ),
                        ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                8,
                AppSpace.screen,
                8,
              ),
              child: plan == null
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          if (canReturnToChecker) ...[
                            const Expanded(child: _CheckerReturnButton()),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: PrimaryCta(
                              label: controller.sameOriginAndDestination
                                  ? '도착지 다시 정하기'
                                  : '도착지 정하기',
                              onPressed: _openSettings,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (plan.phaseAt(now) == PlanPhase.missed)
                          PrimaryCta(
                            label: '심야 귀가 플랜 B 보기',
                            onPressed: controller.reopenPlanB,
                          )
                        else
                          PrimaryCta(
                            icon: Icons.chat_bubble,
                            label: '카톡으로 먼저 간다고 알리기',
                            onPressed: () => _shareLeaving(plan),
                          ),
                        _PreviewLink(
                          label: '${_peakStartHour(plan)}시 택시 할증 구간 미리보기',
                          onTap: () => pushScreen<void>(
                            context,
                            (_) => const TaxiSurchargeCompareScreen(),
                          ),
                        ),
                        if (canReturnToChecker) const _CheckerReturnButton(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckerReturnButton extends StatelessWidget {
  const _CheckerReturnButton();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: AppSize.cta,
    child: SecondaryCta(label: '술취했어?로', onPressed: returnToChecker),
  );
}

int _peakStartHour(NightPlan plan) {
  final peak = plan.taxiBands.reduce((a, b) => b.percent > a.percent ? b : a);
  return (peak.startMinute ~/ 60) % 24;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.originName,
    required this.locating,
    required this.onOriginTap,
    required this.onRefresh,
  });

  final String originName;
  final bool locating;
  final VoidCallback onOriginTap;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    // 체커에 내장됐거나 앱의 체크 홈에서 들어온 경우.
    final canGoBack = isEmbeddedChecker || Navigator.of(context).canPop();
    return SizedBox(
      height: AppSize.header,
      child: Padding(
        // 내장 화면은 다른 화면의 AppHeader처럼 뒤로 가기 아이콘과 이름을 함께 둔다.
        padding: EdgeInsets.only(
          left: canGoBack ? 8 : AppSpace.screen,
          right: AppSpace.screen,
        ),
        child: Row(
          children: [
            if (canGoBack) ...[
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  onPressed: isEmbeddedChecker
                      ? returnToChecker
                      : () => Navigator.of(context).maybePop(),
                  tooltip: isEmbeddedChecker ? '술취했어?로 돌아가기' : '뒤로',
                  icon: const Icon(Icons.arrow_back, color: AppColors.cream),
                ),
              ),
              const SizedBox(width: 4),
            ],
            const Text('막차각', style: AppText.logo),
            const Spacer(),
            Semantics(
              button: true,
              label: '출발 상권 $originName 변경',
              excludeSemantics: true,
              child: Material(
                color: AppColors.pill,
                borderRadius: BorderRadius.circular(AppRadius.full),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onOriginTap,
                  child: Container(
                    height: AppSize.touch,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.place_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        SwapUp(
                          child: Text(
                            originName,
                            key: ValueKey(originName),
                            style: AppText.bodyStrong.copyWith(fontSize: 14),
                            softWrap: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.pill,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: locating ? null : onRefresh,
                child: SizedBox(
                  width: AppSize.touch,
                  height: AppSize.touch,
                  child: Center(
                    child: locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.cream,
                            ),
                          )
                        : const Icon(
                            Icons.sync,
                            size: 20,
                            color: AppColors.cream,
                            semanticLabel: '현위치로 갱신',
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 카드 1 — 기상 카운트다운.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.plan,
    required this.now,
    required this.vibrateArmed,
  });

  final NightPlan plan;
  final DateTime now;
  final bool vibrateArmed;

  @override
  Widget build(BuildContext context) {
    final phase = plan.phaseAt(now);
    final walk = '도보 ${plan.walkMinutes}분';
    final estimated = plan.timetableDate == null;
    final trainLabel = estimated ? '예상 막차' : '막차';
    final lastTrain =
        '$trainLabel ${hhmm(plan.lastTrainAt)}${plan.viaTransfer ? ' · 환승 포함' : ''}';

    final String command;
    final DateTime heroTime;
    final String badge;
    final bool urgent;
    final String caption;
    switch (phase) {
      case PlanPhase.relaxed:
        command = '이 시각에 일어나면 돼요 · $walk';
        heroTime = plan.wakeDeadlineAt;
        badge = '${remaining(plan.wakeDeadlineAt.difference(now))} 남음';
        urgent = false;
        caption = vibrateArmed ? '$lastTrain · 10분 전 진동 알림 예약됨' : lastTrain;
      case PlanPhase.imminent:
        command = '지금 일어나야 해요 · $walk';
        heroTime = plan.wakeDeadlineAt;
        badge = '${remaining(plan.wakeDeadlineAt.difference(now))} 남음';
        urgent = true;
        caption = vibrateArmed ? '$lastTrain · 10분 전 진동 알림 예약됨' : lastTrain;
      case PlanPhase.golden:
        command = '지금 바로 ${plan.exitLabel}로 뛰세요';
        heroTime = plan.lastTrainAt;
        final departureLabel = estimated ? '예상 출발' : '출발';
        badge =
            '$departureLabel ${remaining(plan.lastTrainAt.difference(now))} 전';
        urgent = true;
        caption = '일어날 시각 ${hhmm(plan.wakeDeadlineAt)}이 지났어요 · $walk';
      case PlanPhase.missed:
        command = estimated
            ? '${plan.destination.name}행 예상 막차 시간이 지났어요'
            : '${plan.destination.name}행 막차 시간이 지났어요';
        heroTime = plan.lastTrainAt;
        badge = estimated ? '예상 시각 경과' : '막차 종료';
        urgent = true;
        caption = '지금 택시 ${won(plan.taxiFareAt(now))} · 플랜 B에서 대안을 확인하세요';
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwapUp(
            child: Text(command, key: ValueKey(phase), style: AppText.label),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SwapUp(
                    child: Figure(
                      hhmm(heroTime),
                      key: ValueKey((heroTime, phase == PlanPhase.missed)),
                      style: phase == PlanPhase.missed
                          ? AppText.heroTime.copyWith(
                              color: AppColors.textSecondary,
                            )
                          : AppText.heroTime,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              StatusBadge(badge, urgent: urgent),
            ],
          ),
          const SizedBox(height: 12),
          // 막차 시각이 들어 있는 줄이라 어두운 곳에서도 읽히는 밝기로 둔다.
          SwapUp(
            child: Text(caption, key: ValueKey(phase), style: AppText.caption),
          ),
          if (estimated) ...[
            const SizedBox(height: 6),
            const Text('이 경로는 막차 알림을 예약할 수 없어요', style: AppText.caption),
          ],
        ],
      ),
    );
  }
}

/// 카드 2 — 손실 회피 요금 비교.
class _FareCard extends StatelessWidget {
  const _FareCard({required this.plan});

  final NightPlan plan;

  @override
  Widget build(BuildContext context) {
    final unit = savingsUnitFor(plan.savings);
    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(child: Text('막차 탑승 시', style: AppText.body)),
              Figure(won(plan.transitFare)),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Hairline(),
          ),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Flexible(
                      child: Text(
                        '놓치고 심야택시',
                        style: AppText.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (plan.missedTaxiPercent > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.coral.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.badge),
                        ),
                        child: Text(
                          '할증 ${plan.missedTaxiPercent}%',
                          softWrap: false,
                          style: AppText.badge.copyWith(
                            fontSize: 11.5,
                            color: AppColors.coral,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Figure(
                won(plan.missedTaxiFare),
                style: AppText.figure(color: AppColors.coral),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.pill,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                plan.savings > 0
                    ? '${unit.emoji} 막차 타면 ${won(plan.savings)} 아껴요 · ${unit.label}'
                    : '택시와 요금 차이가 거의 없어요',
                softWrap: false,
                style: AppText.bodyStrong.copyWith(
                  fontSize: 13.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 카드 3 — 도착지 및 출구 안내.
class _DestinationCard extends StatelessWidget {
  const _DestinationCard({
    required this.plan,
    required this.defenseLabel,
    required this.onChange,
  });

  final NightPlan plan;

  /// 자동 방어가 걸려 있을 때만 값이 있다.
  final String? defenseLabel;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final exit = '${plan.exitLabel} 방향';
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.card, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${plan.destination.name}까지',
                  style: AppText.bodyStrong,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (defenseLabel != null) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        defenseLabel == null ? exit : '$exit · $defenseLabel',
                        style: AppText.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // 보이는 알약은 36dp, 터치 영역은 44dp.
          InkWell(
            onTap: onChange,
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: SizedBox(
              height: AppSize.touch,
              child: Center(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.pill,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(
                    '변경',
                    style: AppText.bodyStrong.copyWith(fontSize: 13),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 도착지를 아직 정하지 않았을 때의 빈 상태.
class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.sameStation});

  final bool sameStation;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sameStation ? '출발역과 도착지가 같아요' : '오늘 밤 어디로 돌아가세요?',
            style: AppText.headline,
          ),
          const SizedBox(height: 8),
          Text(
            sameStation
                ? '출발 상권을 바꾸거나 도착지를 다시 정해주세요.'
                : '집 근처 역을 정하면 자리에서 일어나야 할 시각과 막차를 놓쳤을 때의 택시비를 바로 계산해요.',
            style: AppText.label,
          ),
        ],
      ),
    );
  }
}

class _PreviewLink extends StatelessWidget {
  const _PreviewLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: SizedBox(
        height: AppSize.touch,
        child: Center(child: Text(label, style: AppText.label)),
      ),
    );
  }
}
