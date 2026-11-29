import 'package:flutter/material.dart';

import '../../core/tokens.dart';
import '../../state/app_controller.dart';

/// 알림이 꺼져 있다는 스낵바. 누르면 이 앱의 알림 설정을 연다.
void showNotificationSnack(BuildContext context) {
  final native = AppScope.of(context).native;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('알림을 켜주세요. 꺼져 있으면 막차 알람이 오지 않아요.'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: '켜기',
          textColor: CheckColors.play,
          onPressed: () => native.openNotificationSettings(),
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
