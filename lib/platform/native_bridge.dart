import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 잠금화면 알림에서 앱으로 넘어올 때 실어 보내는 액션.
abstract final class NativeAction {
  static const refreshLocation = 'refresh_location';
  static const planB = 'plan_b';
  static const showExit = 'show_exit';
}

/// OS 네이티브 기능(정각 알람, 잠금화면 카운트다운) 연동 지점.
///
/// 기능 코드는 플랫폼을 몰라도 되도록 이 인터페이스만 호출한다.
/// iOS(ActivityKit)를 붙일 때도 같은 인터페이스의 구현만 추가한다.
abstract class NativeBridge {
  /// 자동 방어(22:30 알람 + 잠금화면 카운트다운)를 지원하는 플랫폼인지.
  bool get supportsAlarms;

  /// 앞으로 며칠 치 밤 계획을 넘겨 알람을 다시 건다. 빈 목록이면 전부 해제.
  Future<void> syncSchedule(List<Map<String, Object?>> nights);

  /// 알림 권한을 확인하고 필요하면 요청한다.
  Future<bool> ensureNotificationPermission();

  Future<bool> openExactAlarmSettings() async => false;

  /// 정각에 울리는 알람을 걸 수 있는지. 아니면 최대 1시간까지 늦어질 수 있다.
  Future<bool> canScheduleExactAlarms() async => true;

  /// 휴대폰 설정에서 이 앱의 알림이 켜져 있는지.
  Future<bool> areNotificationsEnabled() async => true;

  Future<bool> openNotificationSettings() async => false;

  /// 앱을 띄운 알림 액션을 한 번만 꺼낸다.
  Future<String?> takeLaunchAction();

  /// 앱이 떠 있는 동안 들어오는 알림 액션.
  void setActionListener(void Function(String action)? listener);
}

class NoopNativeBridge implements NativeBridge {
  const NoopNativeBridge();

  @override
  bool get supportsAlarms => false;

  @override
  Future<void> syncSchedule(List<Map<String, Object?>> nights) async {}

  @override
  Future<bool> ensureNotificationPermission() async => false;

  @override
  Future<bool> openExactAlarmSettings() async => false;

  @override
  Future<bool> canScheduleExactAlarms() async => true;

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<bool> openNotificationSettings() async => false;

  @override
  Future<String?> takeLaunchAction() async => null;

  @override
  void setActionListener(void Function(String action)? listener) {}
}

/// Android Kotlin 브릿지(`MainActivity` ↔ `NightAlarmScheduler`).
class MethodChannelNativeBridge implements NativeBridge {
  MethodChannelNativeBridge() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAction' && call.arguments is String) {
        _listener?.call(call.arguments as String);
      }
    });
  }

  static const _channel = MethodChannel('com.makchagak/native');

  void Function(String action)? _listener;

  @override
  bool get supportsAlarms => true;

  @override
  Future<void> syncSchedule(List<Map<String, Object?>> nights) async {
    try {
      await _channel.invokeMethod<void>('syncSchedule', {'nights': nights});
    } on PlatformException catch (e) {
      debugPrint('알람 예약 실패: ${e.message}');
    }
  }

  @override
  Future<bool> ensureNotificationPermission() async {
    try {
      return await _channel.invokeMethod<bool>(
            'ensureNotificationPermission',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openExactAlarmSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openExactAlarmSettings') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> canScheduleExactAlarms() async {
    try {
      return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ??
          true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('areNotificationsEnabled') ??
          true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Future<bool> openNotificationSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openNotificationSettings') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<String?> takeLaunchAction() async {
    try {
      return await _channel.invokeMethod<String>('takeLaunchAction');
    } on PlatformException {
      return null;
    }
  }

  @override
  void setActionListener(void Function(String action)? listener) {
    _listener = listener;
  }
}

NativeBridge createNativeBridge() {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return MethodChannelNativeBridge();
  }
  return const NoopNativeBridge();
}
