import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/app.dart';
import 'package:makchagak/platform/location_service.dart';
import 'package:makchagak/platform/native_bridge.dart';
import 'package:makchagak/platform/share_service.dart';
import 'package:makchagak/state/app_controller.dart';
import 'package:makcha_engine/makcha_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeNative implements NativeBridge {
  FakeNative({this.supportsAlarms = true});

  @override
  final bool supportsAlarms;
  final synced = <List<Map<String, Object?>>>[];
  String? launchAction;

  @override
  Future<void> syncSchedule(List<Map<String, Object?>> nights) async =>
      synced.add(nights);

  @override
  Future<bool> ensureNotificationPermission() async => true;

  bool exactAllowed = true;
  var exactSettingsOpened = 0;

  @override
  Future<bool> openExactAlarmSettings() async {
    exactSettingsOpened++;
    return true;
  }

  @override
  Future<bool> canScheduleExactAlarms() async => exactAllowed;

  bool notificationsOn = true;
  var notificationSettingsOpened = 0;

  @override
  Future<bool> areNotificationsEnabled() async => notificationsOn;

  @override
  Future<bool> openNotificationSettings() async {
    notificationSettingsOpened++;
    return true;
  }

  @override
  Future<String?> takeLaunchAction() async => launchAction;

  @override
  void setActionListener(void Function(String action)? listener) {}
}

class FakeLocation implements LocationService {
  Coordinates? result;
  Exception? error;

  @override
  Future<Coordinates?> currentCoarse() async {
    if (error != null) throw error!;
    return result;
  }
}

class FakeShare implements ShareService {
  final shared = <String>[];
  ShareOutcome outcome = ShareOutcome.shared;
  int taxiOpens = 0;
  final transitRoutes = <(String, String)>[];

  @override
  Future<ShareOutcome> shareText(String text) async {
    shared.add(text);
    return outcome;
  }

  @override
  Future<bool> openTaxiApp() async {
    taxiOpens++;
    return true;
  }

  @override
  Future<bool> openTransitDirections(
    Station origin,
    Station destination,
  ) async {
    transitRoutes.add((origin.id, destination.id));
    return true;
  }
}

/// 2026-11-13(금) 22:43 — 강남 → 수원 출발 임박 시각.
final fridayNight = DateTime(2026, 11, 13, 22, 43);

class Harness {
  Harness(this.controller, this.native, this.location, this.share);

  final AppController controller;
  final FakeNative native;
  final FakeLocation location;
  final FakeShare share;
}

Future<Harness> pumpApp(
  WidgetTester tester, {
  Map<String, Object> stored = const {},
  DateTime? now,
  bool supportsAlarms = true,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 884 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  final native = FakeNative(supportsAlarms: supportsAlarms);
  final location = FakeLocation();
  final share = FakeShare();
  final at = now ?? fridayNight;
  final controller = AppController(
    prefs: prefs,
    clock: () => at,
    native: native,
    location: location,
    share: share,
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(MakchagakApp(controller: controller));
  await tester.pumpAndSettle();
  return Harness(controller, native, location, share);
}

const gangnamToSuwon = {'originId': 'gangnam', 'destinationId': 'suwon'};

void main() {
  testWidgets('처음 진입 → 도착지 검색·저장 → 계산 결과 → 재진입 후에도 유지', (tester) async {
    await pumpApp(tester);

    expect(find.text('오늘 밤 어디로 돌아가세요?'), findsOneWidget);
    expect(find.text('카톡으로 먼저 간다고 알리기'), findsNothing);

    await tester.tap(find.text('도착지 정하기'));
    await tester.pumpAndSettle();
    expect(find.text('도착지 및 알림 설정'), findsOneWidget);

    // 도착지가 비어 있으면 저장할 수 없다.
    await tester.tap(find.text('설정 저장하기'));
    await tester.pumpAndSettle();
    expect(find.text('도착지 및 알림 설정'), findsOneWidget);

    await tester.tap(find.text('역 이름으로 검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '수원');
    await tester.pumpAndSettle();
    await tester.tap(find.text('수원역'));
    await tester.pumpAndSettle();
    expect(find.text('수원역 (1호선 · 수인분당선)'), findsOneWidget);

    await tester.tap(find.text('설정 저장하기'));
    await tester.pumpAndSettle();

    expect(find.text('지금 일어나야 해요 · 도보 12분'), findsOneWidget);
    expect(find.text('22:57'), findsOneWidget);
    expect(find.text('15분 남음'), findsOneWidget);
    expect(find.text('막차 23:09 · 환승 포함 · 10분 전 진동 알림 예약됨'), findsOneWidget);
    expect(find.text('1,500원'), findsOneWidget);
    expect(find.text('할증 40%'), findsOneWidget);
    expect(find.text('38,600원'), findsOneWidget);
    expect(find.text('🍗 막차 타면 37,100원 아껴요 · 치킨에 맥주까지'), findsOneWidget);
    expect(find.text('수원역까지'), findsOneWidget);
    expect(find.text('강남역 2번 출구 방향 · 금·토 자동 방어 켜짐'), findsOneWidget);

    // 앱을 다시 켜도(같은 저장소, 새 컨트롤러) 도착지가 남아 있다.
    final prefs = await SharedPreferences.getInstance();
    final reopened = AppController(
      prefs: prefs,
      clock: () => fridayNight,
      native: FakeNative(),
      location: FakeLocation(),
      share: FakeShare(),
    );
    addTearDown(reopened.dispose);
    expect(reopened.destination?.name, '수원역');
    expect(reopened.planAt(fridayNight)?.savings, 37100);
  });

  testWidgets('출발 상권은 카드 1회 탭으로 확인 버튼 없이 바로 바뀐다', (tester) async {
    // 홍대입구역 → 수원역 막차가 남아 있는 시각으로 맞춘다.
    final harness = await pumpApp(
      tester,
      stored: gangnamToSuwon,
      now: DateTime(2026, 11, 13, 21, 0),
    );

    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.text('출발 상권 선택'), findsOneWidget);
    expect(find.text('역을 누르면 바로 적용됩니다'), findsOneWidget);
    expect(find.text('2호선 · 공항철도 · 경의중앙선'), findsOneWidget);

    await tester.tap(find.text('홍대입구역'));
    await tester.pumpAndSettle();

    expect(find.text('출발 상권 선택'), findsNothing);
    expect(find.text('홍대입구역'), findsOneWidget);
    expect(harness.controller.origin.id, 'hongdae');
    expect(find.textContaining('홍대입구역 9번 출구 방향'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('originId'), 'hongdae');
  });

  testWidgets('현위치를 못 찾으면 상권 선택 화면이 안내 문구와 함께 열린다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.location.result = null;

    await tester.tap(find.bySemanticsLabel('현위치로 갱신'));
    await tester.pumpAndSettle();

    expect(find.text('출발 상권 선택'), findsOneWidget);
    expect(
      find.text('현재 위치를 확인하지 못했어요. 다시 시도하거나 출발역을 직접 골라 주세요.'),
      findsOneWidget,
    );
  });

  testWidgets('현위치가 다른 상권 근처면 그 상권으로 바꾸고 알려준다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.location.result = const Coordinates(37.5570, 126.9240);

    await tester.tap(find.bySemanticsLabel('현위치로 갱신'));
    await tester.pumpAndSettle();

    expect(harness.controller.origin.id, 'hongdae');
    expect(find.text('현위치 기준 홍대입구역으로 바꿨어요'), findsOneWidget);
  });

  testWidgets('카톡 공유 버튼은 귀가 선언 템플릿을 공유 시트로 넘긴다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);

    await tester.tap(find.text('카톡으로 먼저 간다고 알리기'));
    await tester.pumpAndSettle();

    expect(harness.share.shared, [
      '나 먼저 갈게!\n'
          '수원 가는 막차가 11시 9분이라 지금 나가야 돼.\n'
          '놓치면 택시비 3만 9천 원쯤 나와서 ㅠ\n'
          '\n'
          'https://sultwihaesseo.vercel.app/makchagak/?origin=gangnam&dest=suwon',
    ]);
  });

  testWidgets('공유 시트를 못 띄우면 복사했다고 알려준다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.share.outcome = ShareOutcome.copied;

    await tester.tap(find.text('카톡으로 먼저 간다고 알리기'));
    await tester.pumpAndSettle();

    expect(find.text('메시지를 복사했어요. 카톡에 붙여넣어 주세요'), findsOneWidget);
  });

  testWidgets('할증 비교 화면은 구간별 요금과 현재 구간을 보여준다', (tester) async {
    await pumpApp(
      tester,
      stored: gangnamToSuwon,
      now: DateTime(2026, 11, 13, 23, 1),
    );

    await tester.tap(find.text('23시 택시 할증 구간 미리보기'));
    await tester.pumpAndSettle();

    expect(find.text('시간대별 택시 할증 비교'), findsOneWidget);
    expect(find.text('강남역에서 수원역까지 · 28.4km'), findsOneWidget);
    expect(find.text('22:00 – 23:00'), findsOneWidget);
    expect(find.text('심야 할증 20%'), findsOneWidget);
    expect(find.text('33,600원'), findsOneWidget);
    expect(find.text('지금'), findsOneWidget);
    expect(find.text('23:00 – 02:00'), findsOneWidget);
    expect(find.text('집중 할증 40% 구간'), findsOneWidget);
    expect(find.text('38,600원'), findsOneWidget);
    expect(find.text('막차 탑승 · 23:09 출발'), findsOneWidget);
    expect(find.text('37,100원 절약'), findsOneWidget);
    expect(find.text('02:00 – 04:00'), findsNothing);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('막차각'), findsOneWidget);
  });

  testWidgets('막차가 끊기면 플랜 B로 자동 전환되고, 닫았다가 다시 열 수 있다', (tester) async {
    final harness = await pumpApp(
      tester,
      stored: gangnamToSuwon,
      now: DateTime(2026, 11, 14, 0, 18),
    );

    expect(find.text('심야 귀가 플랜 B'), findsOneWidget);
    expect(find.text('강남역 출발'), findsOneWidget);
    expect(find.text('막차 종료'), findsOneWidget);
    expect(find.text('00:18 기준'), findsOneWidget);
    expect(find.text('수원역행 막차 시간이 지났어요'), findsOneWidget);
    expect(find.text('심야버스 운행 여부와 첫차 시간은 지도에서 확인하세요.'), findsOneWidget);
    expect(find.textContaining('M5422'), findsNothing);
    expect(find.textContaining('N61'), findsNothing);
    await tester.tap(find.text('카카오맵에서 대중교통 확인'));
    await tester.pumpAndSettle();
    expect(harness.share.transitRoutes, [('gangnam', 'suwon')]);

    await tester.tap(find.text('카톡으로 귀가 경로 공유하기'));
    await tester.pumpAndSettle();
    expect(harness.share.shared.single, contains('택시 타면 3만 9천 원쯤 나오네'));

    await tester.tap(find.text('택시 호출 앱 바로 열기'));
    await tester.pumpAndSettle();
    expect(harness.share.taxiOpens, 1);

    // 뒤로가기 → 대시보드의 막차 종료 상태.
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.text('막차각'), findsOneWidget);
    expect(find.text('수원역행 막차 시간이 지났어요'), findsOneWidget);
    expect(find.text('카톡으로 먼저 간다고 알리기'), findsNothing);

    await tester.tap(find.text('심야 귀가 플랜 B 보기'));
    await tester.pumpAndSettle();
    expect(find.text('심야 귀가 플랜 B'), findsOneWidget);
  });

  testWidgets('시간이 흐르면 여유 → 임박 → 이동 골든타임 순으로 안내가 바뀐다', (tester) async {
    final harness = await pumpApp(
      tester,
      stored: gangnamToSuwon,
      now: DateTime(2026, 11, 13, 21, 0),
    );

    expect(find.text('이 시각에 일어나면 돼요 · 도보 12분'), findsOneWidget);
    expect(find.text('1시간 58분 남음'), findsOneWidget);

    harness.controller.now.value = DateTime(2026, 11, 13, 22, 57);
    await tester.pumpAndSettle();
    expect(find.text('지금 일어나야 해요 · 도보 12분'), findsOneWidget);
    expect(find.text('30초 남음'), findsOneWidget);

    harness.controller.now.value = DateTime(2026, 11, 13, 23, 2);
    await tester.pumpAndSettle();
    expect(find.text('지금 바로 강남역 2번 출구로 뛰세요'), findsOneWidget);
    expect(find.text('23:09'), findsOneWidget);
    expect(find.text('출발 8분 전'), findsOneWidget);
  });

  testWidgets('자동 방어를 지원하지 않는 환경(웹)에서는 알림 예약 문구를 띄우지 않는다', (tester) async {
    await pumpApp(tester, stored: gangnamToSuwon, supportsAlarms: false);

    expect(find.text('막차 23:09 · 환승 포함'), findsOneWidget);
    expect(find.text('강남역 2번 출구 방향'), findsOneWidget);
    expect(find.textContaining('자동 방어 켜짐'), findsNothing);
  });

  testWidgets('출발역과 도착지가 같으면 계산 대신 안내를 보여준다', (tester) async {
    await pumpApp(
      tester,
      stored: const {'originId': 'gangnam', 'destinationId': 'gangnam'},
    );

    expect(find.text('출발역과 도착지가 같아요'), findsOneWidget);
    expect(find.text('도착지 다시 정하기'), findsOneWidget);
  });

  group('잠금화면 자동 방어 예약', () {
    testWidgets('예상 막차 경로는 추정임을 표시하고 알람을 예약하지 않는다', (tester) async {
      final harness = await pumpApp(
        tester,
        stored: const {'originId': 'gangnam', 'destinationId': 'gwanggyo'},
        now: DateTime(2026, 11, 13, 21),
      );
      expect(find.textContaining('예상 막차'), findsOneWidget);
      expect(find.text('이 경로는 막차 알림을 예약할 수 없어요'), findsOneWidget);
      expect(find.textContaining('자동 방어 켜짐'), findsNothing);
      expect(harness.controller.buildSchedule(fridayNight), isEmpty);
    });

    testWidgets('금·토 밤의 알람 시각과 문구를 네이티브로 넘긴다', (tester) async {
      final harness = await pumpApp(tester, stored: gangnamToSuwon);
      final nights = harness.controller.buildSchedule(fridayNight);

      expect(nights.map((n) => n['id']), [20261113, 20261114]);
      final friday = nights.first;
      expect(
        friday['triggerAt'],
        DateTime(2026, 11, 13, 21, 57, 30).millisecondsSinceEpoch,
      );
      expect(
        friday['imminentAt'],
        DateTime(2026, 11, 13, 22, 27, 30).millisecondsSinceEpoch,
      );
      expect(
        friday['wakeAt'],
        DateTime(2026, 11, 13, 22, 57, 30).millisecondsSinceEpoch,
      );
      expect(
        friday['lastTrainAt'],
        DateTime(2026, 11, 13, 23, 9, 30).millisecondsSinceEpoch,
      );
      expect(
        friday['vibrateAt'],
        DateTime(2026, 11, 13, 22, 47, 30).millisecondsSinceEpoch,
      );
      expect(friday['wakeLabel'], '22:57');
      expect(friday['exitLabel'], '강남역 2번 출구');
      expect(friday['savingsLabel'], '37,100원');
      expect(friday['taxiFareLabel'], '38,600원');
    });

    testWidgets('설정을 저장하면 다시 예약하고, 끄면 전부 해제한다', (tester) async {
      final harness = await pumpApp(tester, stored: gangnamToSuwon);
      final suwon = harness.controller.destination!;

      await harness.controller.saveSettings(
        destination: suwon,
        autoDefense: true,
        defenseDays: {DateTime.saturday},
        vibrateAlert: false,
      );
      expect(harness.native.synced.last.map((n) => n['id']), [20261114]);
      expect(harness.native.synced.last.single['vibrateAt'], 0);

      await harness.controller.saveSettings(
        destination: suwon,
        autoDefense: false,
        defenseDays: {DateTime.saturday},
        vibrateAlert: false,
      );
      expect(harness.native.synced.last, isEmpty);
    });
  });
}
