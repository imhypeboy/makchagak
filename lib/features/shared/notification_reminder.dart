import 'package:flutter/material.dart';

import '../../core/tokens.dart';
import '../../state/app_controller.dart';

/// 막차 화면의 하단 버튼(주 버튼 + 보조 버튼)을 가리지 않는 바닥 여백.
const _aboveBottomActions = 148.0;

/// 알림이 꺼져 있다는 스낵바. 누르면 이 앱의 알림 설정을 연다.
///
/// SnackBarAction을 쓰면 Flutter가 스낵바를 계속 남겨 두므로(persist),
/// 버튼을 내용 안에 두고 잠시 뒤 사라지게 한다.
void showNotificationSnack(BuildContext context) {
  final native = AppScope.of(context).native;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        margin: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          0,
          AppSpace.screen,
          _aboveBottomActions,
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        backgroundColor: AppColors.pill,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          // 테두리는 옅게. 경고색은 아이콘 하나에만 쓴다.
          side: BorderSide(color: AppColors.cream.withValues(alpha: .1)),
        ),
        content: Row(
          children: [
            const Icon(
              Icons.notifications_off_rounded,
              color: AppColors.coral,
              size: 22,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('알림을 켜 주세요', style: AppText.bodyStrong),
                  SizedBox(height: 2),
                  Text('꺼져 있으면 막차 알람이 안 와요', style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.cream,
                foregroundColor: AppColors.obsidian,
                minimumSize: const Size(64, AppSize.touch),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // 안쪽 라운드 = 바깥 라운드 - 여백(12).
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card - 12),
                ),
              ),
              onPressed: () {
                messenger.hideCurrentSnackBar();
                native.openNotificationSettings();
              },
              child: const Text('켜기'),
            ),
          ],
        ),
      ),
    );
}

/// 막차 화면에 들어오거나 앱으로 돌아왔을 때 알림이 꺼져 있으면 알려 준다.
class NotificationReminder extends StatefulWidget {
  const NotificationReminder({super.key, required this.child});

  final Widget child;

  @override
  State<NotificationReminder> createState() => _NotificationReminderState();
}

class _NotificationReminderState extends State<NotificationReminder>
    with WidgetsBindingObserver {
  /// 지금 안내를 띄운 상태인지. 같은 상태에서 반복해 띄우지 않는다.
  bool _warned = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state != AppLifecycleState.resumed) return;
    await AppScope.of(context).refreshAlarmPermission();
    if (!mounted) return;
    // 설정에 다녀와도 여전히 꺼져 있으면 다시 알린다. 켜졌으면 _sync가 거둔다.
    if (AppScope.of(context).needsNotificationWarning) _warned = false;
    _sync();
  }

  void _sync() {
    final needed = AppScope.of(context).needsNotificationWarning;
    if (needed == _warned) return;
    _warned = needed;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (needed) {
        showNotificationSnack(context);
      } else {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
