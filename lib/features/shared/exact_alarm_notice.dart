import 'package:flutter/material.dart';

import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../state/app_controller.dart';

/// 정확한 알람이 꺼져 있을 때의 안내. 권한 이름 대신 사용자에게 생기는 일을 말한다.
const _why = '지금은 휴대폰이 알람을 최대 1시간까지 늦게 울릴 수 있어요. 그러면 막차가 떠난 뒤에 알게 돼요.';
const _how = '다음 화면에서 ‘알람 및 리마인더’ 허용을 켜고 돌아오면 끝이에요.';
const _action = '켜러 가기';

Future<void> _openSettings(BuildContext context) async {
  final opened = await AppScope.of(context).native.openExactAlarmSettings();
  if (!opened && context.mounted) {
    showAppSnack(context, '휴대폰 설정 → 앱 → 막차각에서 ‘알람 및 리마인더’를 켜 주세요');
  }
}

/// 설정을 저장한 직후 한 번 묻는다. 나중에 해도 저장은 유지된다.
Future<void> showExactAlarmDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    backgroundColor: AppColors.slate,
    title: const Text('딱 하나만 켜 주세요', style: AppText.headline),
    content: const Text('$_why\n\n$_how', style: AppText.label),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('나중에'),
      ),
      FilledButton(
        onPressed: () async {
          await _openSettings(context);
          if (dialogContext.mounted) Navigator.of(dialogContext).pop();
        },
        child: const Text(_action),
      ),
    ],
  ),
);

/// 대시보드 맨 위의 경고. 켜기 전까지 계속 보인다.
class ExactAlarmCard extends StatelessWidget {
  const ExactAlarmCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '알람이 늦게 울릴 수 있어요',
            style: AppText.sectionTitle.copyWith(color: AppColors.coral),
          ),
          const SizedBox(height: 8),
          const Text(_why, style: AppText.label),
          const SizedBox(height: 14),
          PrimaryCta(
            label: '제시간에 울리게 켜기',
            onPressed: () => _openSettings(context),
          ),
        ],
      ),
    );
  }
}

/// 설정 화면의 현재 상태 한 줄.
class ExactAlarmStatus extends StatelessWidget {
  const ExactAlarmStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final allowed = AppScope.of(context).exactAlarmAllowed;
    return Padding(
      padding: const EdgeInsets.only(top: 10, right: 6),
      child: allowed
          ? const Text('✓ 알람이 제시간에 울려요', style: AppText.caption)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '알람이 최대 1시간 늦을 수 있어요',
                  style: AppText.caption.copyWith(color: AppColors.coral),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.cream,
                    side: const BorderSide(color: AppColors.coral),
                    minimumSize: const Size.fromHeight(AppSize.touch),
                  ),
                  onPressed: () => _openSettings(context),
                  icon: const Icon(Icons.alarm, size: 18),
                  label: const Text('제시간에 울리게 켜기'),
                ),
              ],
            ),
    );
  }
}
