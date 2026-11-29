import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/formatters.dart';
import '../../core/motion.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../state/app_controller.dart';
import '../shared/station_search_sheet.dart';
import '../shared/exact_alarm_notice.dart';
import '../shared/notification_reminder.dart';

/// [F-04] 도착지 및 알림 설정.
class DestinationSettingsScreen extends StatefulWidget {
  const DestinationSettingsScreen({super.key});

  @override
  State<DestinationSettingsScreen> createState() =>
      _DestinationSettingsScreenState();
}

class _DestinationSettingsScreenState extends State<DestinationSettingsScreen> {
  Station? _destination;
  late bool _autoDefense;
  late Set<int> _days;
  late bool _vibrate;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final controller = AppScope.of(context);
    _destination = controller.destination;
    _autoDefense = controller.autoDefense;
    _days = {...controller.defenseDays};
    _vibrate = controller.vibrateAlert;
    _loaded = true;
  }

  Future<void> _pickDestination() async {
    final station = await showStationSearch(context, title: '도착역 검색');
    if (station != null && mounted) setState(() => _destination = station);
  }

  Future<void> _save() async {
    final destination = _destination;
    if (destination == null || _saving) return;
    setState(() => _saving = true);
    final controller = AppScope.of(context);
    await controller.saveSettings(
      destination: destination,
      autoDefense: _autoDefense,
      defenseDays: _days,
      vibrateAlert: _vibrate,
    );
    if (!mounted) return;
    // 알람을 켰는데 정확한 알람이 꺼져 있으면 그 자리에서 알려 준다.
    if (_autoDefense &&
        _days.isNotEmpty &&
        controller.native.supportsAlarms &&
        !controller.exactAlarmAllowed) {
      await showExactAlarmDialog(context);
      if (!mounted) return;
    }
    if (controller.needsNotificationWarning) {
      // 알림이 꺼진 채라면 '저장했어요'보다 이 안내가 먼저다.
      showNotificationSnack(context);
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop();
    showAppSnack(context, '설정을 저장했어요');
  }

  String get _scheduleStatus {
    if (!_autoDefense) return '자동 방어가 꺼져 있어요';
    if (_days.isEmpty) return '요일을 하나 이상 골라주세요';
    return '${daysLabel(_days, long: true)} 자동 실행';
  }

  @override
  Widget build(BuildContext context) {
    final supportsAlarms = AppScope.of(context).native.supportsAlarms;
    final destination = _destination;
    final armed = _autoDefense && _days.isNotEmpty;

    return ScreenScaffold(
      header: ScreenHeader(
        title: '도착지 및 알림 설정',
        onBack: () => Navigator.of(context).pop(),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('도착할 집 근처 역', style: AppText.label),
                const SizedBox(height: 12),
                Material(
                  color: AppColors.pill,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _pickDestination,
                    child: SizedBox(
                      height: AppSize.input,
                      child: Row(
                        children: [
                          const SizedBox(width: 14),
                          const Icon(
                            Icons.search,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              destination == null
                                  ? '역 이름으로 검색'
                                  : '${destination.name} (${destination.linesLabel})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: destination == null
                                  ? AppText.body.copyWith(
                                      color: AppColors.textMuted,
                                    )
                                  : AppText.bodyStrong,
                            ),
                          ),
                          if (destination != null)
                            SizedBox(
                              width: AppSize.touch,
                              height: AppSize.touch,
                              child: IconButton(
                                tooltip: '도착역 지우기',
                                onPressed: () =>
                                    setState(() => _destination = null),
                                icon: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: const BoxDecoration(
                                    color: AppColors.hairline,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close,
                                    size: 14,
                                    color: AppColors.cream,
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 14),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '막차 및 환승 노선 계산 시 기준 도착지로 사용됩니다',
                  style: AppText.captionMuted,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          AppCard(
            padding: const EdgeInsets.fromLTRB(AppSpace.card, 12, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('자동 방어 요일', style: AppText.sectionTitle),
                    ),
                    AppSwitch(
                      value: _autoDefense,
                      semanticLabel: '자동 방어',
                      onChanged: (value) =>
                          setState(() => _autoDefense = value),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    supportsAlarms
                        ? '공식 시간표가 있는 경로의 잠금화면 카운트다운이 설정한 요일 밤에 켜집니다'
                        : '공식 시간표가 있는 경로의 잠금화면 카운트다운은 Android 앱에서 동작해요',
                    style: AppText.captionMuted,
                  ),
                ),
                if (supportsAlarms && _autoDefense) const ExactAlarmStatus(),
                const SizedBox(height: 14),
                Opacity(
                  opacity: _autoDefense ? 1 : 0.38,
                  child: IgnorePointer(
                    ignoring: !_autoDefense,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Row(
                        children: [
                          for (var day = 1; day <= 7; day++)
                            Expanded(
                              child: _DayButton(
                                label: dayName(day),
                                selected: _days.contains(day),
                                onTap: () => setState(() {
                                  tapFeedback();
                                  if (!_days.remove(day)) _days.add(day);
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pill,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: armed
                                ? AppColors.emerald
                                : AppColors.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _scheduleStatus,
                            style: AppText.bodyStrong.copyWith(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          AppCard(
            padding: const EdgeInsets.fromLTRB(AppSpace.card, 18, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('알림 방식', style: AppText.sectionTitle),
                const SizedBox(height: 6),
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Text(
                    '주머니 속에서도 놓치지 않도록 강력한 진동 알림을 함께 발송합니다',
                    style: AppText.captionMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '일어날 시각 10분 전 초긴급 진동 알림',
                        style: AppText.bodyStrong.copyWith(fontSize: 14),
                      ),
                    ),
                    AppSwitch(
                      value: _vibrate,
                      semanticLabel: '일어날 시각 10분 전 진동 알림',
                      onChanged: (value) => setState(() => _vibrate = value),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: PrimaryCta(
        label: '설정 저장하기',
        onPressed: destination == null || _saving ? null : _save,
      ),
    );
  }
}

/// 44dp 터치 영역의 원형 요일 버튼.
class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label요일',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: AppSize.touch,
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: AnimatedContainer(
                  duration: AppMotion.durationOf(
                    context,
                    AppMotion.defaultEffects,
                  ),
                  curve: AppMotion.defaultEffects.curve,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.cream : AppColors.pill,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppColors.obsidian
                          : AppColors.textSecondary,
                    ),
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
