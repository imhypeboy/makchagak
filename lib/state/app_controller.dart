import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:makcha_engine/makcha_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/formatters.dart';
import '../platform/location_service.dart';
import '../platform/native_bridge.dart';
import '../platform/share_service.dart';
import 'messages.dart';

enum LocationRefreshResult { switched, unchanged, notFound }

/// 앱 전역 상태: 출발 상권, 도착지, 자동 방어 설정, 현재 시각.
class AppController extends ChangeNotifier {
  AppController({
    required this.prefs,
    required this.clock,
    required this.native,
    required this.location,
    required this.share,
    this.engine = const MakchaEngine(),
    Map<String, String> launchParams = const {},
  }) : now = ValueNotifier(clock()) {
    _load(launchParams);
  }

  static const _kOrigin = 'originId';
  static const _kDestination = 'destinationId';
  static const _kAutoDefense = 'autoDefense';
  static const _kDays = 'defenseDays';
  static const _kVibrate = 'vibrateAlert';
  static const _kPlanBDismissed = 'planBDismissedFor';

  /// 자동 방어 알람이 켜지는 시각(22:30).
  static const defenseTrigger = Duration(hours: 22, minutes: 30);

  final SharedPreferences prefs;
  final DateTime Function() clock;
  final NativeBridge native;
  final LocationService location;
  final ShareService share;
  final MakchaEngine engine;

  /// 1초마다 갱신되는 현재 시각. 카운트다운 위젯이 구독한다.
  final ValueNotifier<DateTime> now;

  late Station origin;
  Station? destination;
  bool autoDefense = true;
  Set<int> defenseDays = {DateTime.friday, DateTime.saturday};
  bool vibrateAlert = true;

  String? _planBDismissedFor;
  Timer? _ticker;
  NightPlan? _cachedPlan;
  String? _cachedKey;

  void _load(Map<String, String> launchParams) {
    final hubs = engine.hubs;
    origin =
        engine.stationById(
          launchParams['origin'] ?? prefs.getString(_kOrigin) ?? '',
        ) ??
        hubs.first;
    final destinationId =
        launchParams['dest'] ?? prefs.getString(_kDestination);
    destination = destinationId == null
        ? null
        : engine.stationById(destinationId);
    autoDefense = prefs.getBool(_kAutoDefense) ?? true;
    final storedDays = prefs.getStringList(_kDays);
    if (storedDays != null) {
      defenseDays = storedDays.map(int.parse).toSet();
    }
    vibrateAlert = prefs.getBool(_kVibrate) ?? true;
    _planBDismissedFor = prefs.getString(_kPlanBDismissed);
  }

  /// 초 단위 갱신과 네이티브 알람 동기화를 시작한다.
  /// 첫 실행 안내를 본 적이 있는지.
  bool get introSeen => prefs.getBool('introSeen') ?? false;

  Future<void> markIntroSeen() => prefs.setBool('introSeen', true);

  void start() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      now.value = clock();
    });
    unawaited(_syncNative());
    unawaited(refreshAlarmPermission());
  }

  /// 정확한 알람이 꺼져 있으면 false. 화면이 경고를 띄우는 기준.
  bool exactAlarmAllowed = true;

  bool notificationsAllowed = true;

  /// 알람을 쓰도록 설정했는데 알림이 꺼져 있으면 알려야 한다.
  bool get needsNotificationWarning =>
      native.supportsAlarms &&
      autoDefense &&
      destination != null &&
      defenseDays.isNotEmpty &&
      !notificationsAllowed;

  /// 설정 화면에서 돌아왔을 때도 다시 읽는다. 새로 켜졌으면 알람을 다시 건다.
  Future<void> refreshAlarmPermission() async {
    if (!native.supportsAlarms) return;
    final exact = await native.canScheduleExactAlarms();
    final notify = await native.areNotificationsEnabled();
    if (exact == exactAlarmAllowed && notify == notificationsAllowed) return;
    final newlyAllowed =
        (exact && !exactAlarmAllowed) || (notify && !notificationsAllowed);
    exactAlarmAllowed = exact;
    notificationsAllowed = notify;
    notifyListeners();
    if (newlyAllowed) await _syncNative();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    now.dispose();
    super.dispose();
  }

  // ── 계획 ──────────────────────────────────────────────────────────

  /// 오늘 밤 계획. 도착지가 없거나 출발역과 같으면 null.
  NightPlan? planAt(DateTime at) {
    final dest = destination;
    if (dest == null || dest.id == origin.id) return null;
    final serviceDate = MakchaEngine.serviceDateOf(at);
    final key = '${origin.id}>${dest.id}@${serviceDate.toIso8601String()}';
    if (key != _cachedKey) {
      try {
        _cachedPlan = engine.planForServiceDate(
          originId: origin.id,
          destinationId: dest.id,
          serviceDate: serviceDate,
        );
      } on PlanException {
        _cachedPlan = null;
      }
      _cachedKey = key;
    }
    return _cachedPlan;
  }

  bool get sameOriginAndDestination => destination?.id == origin.id;

  /// 오늘 밤 잠금화면 자동 방어가 실제로 걸려 있는지.
  bool defenseArmedFor(NightPlan plan) =>
      native.supportsAlarms &&
      plan.timetableDate != null &&
      autoDefense &&
      defenseDays.contains(plan.serviceDate.weekday);

  // ── 플랜 B 자동 전환 ───────────────────────────────────────────────

  bool planBDismissed(NightPlan plan) =>
      _planBDismissedFor == plan.serviceDate.toIso8601String();

  void dismissPlanB(NightPlan plan) {
    _planBDismissedFor = plan.serviceDate.toIso8601String();
    prefs.setString(_kPlanBDismissed, _planBDismissedFor!);
    notifyListeners();
  }

  void reopenPlanB() {
    _planBDismissedFor = null;
    prefs.remove(_kPlanBDismissed);
    notifyListeners();
  }

  // ── 출발 상권 ──────────────────────────────────────────────────────

  /// 탭 즉시 저장한다(확인 버튼 없음).
  void selectOrigin(Station station) {
    if (station.id == origin.id) return;
    origin = station;
    prefs.setString(_kOrigin, station.id);
    notifyListeners();
    unawaited(_syncNative());
  }

  /// 현위치에서 가장 가까운 상권으로 바꾼다.
  LocationIssue? lastLocationIssue;

  Future<LocationRefreshResult> refreshLocation() async {
    lastLocationIssue = null;
    Coordinates? position;
    try {
      position = await location.currentCoarse();
    } on LocationLookupException catch (error) {
      lastLocationIssue = error.issue;
      return LocationRefreshResult.notFound;
    }
    if (position == null) {
      lastLocationIssue = LocationIssue.unavailable;
      return LocationRefreshResult.notFound;
    }
    final hub = engine.nearestHub(position.lat, position.lng);
    if (hub == null) {
      lastLocationIssue = LocationIssue.outsideArea;
      return LocationRefreshResult.notFound;
    }
    if (hub.id == origin.id) return LocationRefreshResult.unchanged;
    selectOrigin(hub);
    return LocationRefreshResult.switched;
  }

  // ── 설정 ──────────────────────────────────────────────────────────

  Future<void> saveSettings({
    required Station destination,
    required bool autoDefense,
    required Set<int> defenseDays,
    required bool vibrateAlert,
  }) async {
    this.destination = destination;
    this.autoDefense = autoDefense;
    this.defenseDays = {...defenseDays};
    this.vibrateAlert = vibrateAlert;
    await Future.wait([
      prefs.setString(_kDestination, destination.id),
      prefs.setBool(_kAutoDefense, autoDefense),
      prefs.setStringList(_kDays, [for (final d in defenseDays) '$d']),
      prefs.setBool(_kVibrate, vibrateAlert),
    ]);
    notifyListeners();
    if (native.supportsAlarms && autoDefense) {
      await native.ensureNotificationPermission();
    }
    await _syncNative();
    await refreshAlarmPermission();
  }

  // ── 네이티브 알람 동기화 ───────────────────────────────────────────

  /// 앞으로 7일 중 자동 방어 요일의 계획을 네이티브에 넘긴다.
  List<Map<String, Object?>> buildSchedule(DateTime at) {
    final dest = destination;
    if (!autoDefense || dest == null || dest.id == origin.id) return const [];
    final first = MakchaEngine.serviceDateOf(at);
    final nights = <Map<String, Object?>>[];
    for (var offset = 0; offset < 7; offset++) {
      final serviceDate = DateTime(first.year, first.month, first.day + offset);
      if (!defenseDays.contains(serviceDate.weekday)) continue;
      final NightPlan plan;
      try {
        plan = engine.planForServiceDate(
          originId: origin.id,
          destinationId: dest.id,
          serviceDate: serviceDate,
        );
      } on PlanException {
        continue;
      }
      if (plan.timetableDate == null) continue;
      final imminentAt = plan.wakeDeadlineAt.subtract(NightPlan.imminentWindow);
      var triggerAt = serviceDate.add(defenseTrigger);
      if (!triggerAt.isBefore(imminentAt)) {
        triggerAt = imminentAt.subtract(const Duration(minutes: 30));
      }
      nights.add({
        'id':
            serviceDate.year * 10000 +
            serviceDate.month * 100 +
            serviceDate.day,
        'triggerAt': triggerAt.millisecondsSinceEpoch,
        'imminentAt': imminentAt.millisecondsSinceEpoch,
        'wakeAt': plan.wakeDeadlineAt.millisecondsSinceEpoch,
        'lastTrainAt': plan.lastTrainAt.millisecondsSinceEpoch,
        'vibrateAt': vibrateAlert
            ? plan.vibrateAlertAt.millisecondsSinceEpoch
            : 0,
        'originName': plan.origin.name,
        'destinationName': plan.destination.name,
        'wakeLabel': hhmm(plan.wakeDeadlineAt),
        'lastTrainLabel': hhmm(plan.lastTrainAt),
        'exitLabel': plan.exitLabel,
        'savingsLabel': won(plan.savings),
        'taxiFareLabel': won(plan.missedTaxiFare),
        'shareText': leavingMessage(plan),
      });
    }
    return nights;
  }

  Future<void> _syncNative() async {
    if (!native.supportsAlarms) return;
    await native.syncSchedule(buildSchedule(clock()));
  }
}

/// 위젯 트리에서 [AppController]를 꺼내는 스코프.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
