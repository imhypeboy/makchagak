// 정확한 알람이 꺼져 있으면 알리고, 켜면 경고를 거두고 알람을 다시 건다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpApp, gangnamToSuwon;

const armed = {...gangnamToSuwon, 'autoDefense': true};

void main() {
  testWidgets('저장할 때 권한이 없으면 안내하고 설정으로 보낸다', (tester) async {
    final harness = await pumpApp(tester, stored: armed);
    harness.native.exactAllowed = false;
    await tester.tap(find.text('변경'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정 저장하기'));
    await tester.pumpAndSettle();
    expect(find.text('딱 하나만 켜 주세요'), findsOneWidget);

    await tester.tap(find.text('켜러 가기'));
    await tester.pumpAndSettle();
    expect(harness.native.exactSettingsOpened, 1);
    expect(find.text('알람이 늦게 울릴 수 있어요'), findsOneWidget);
  });

  testWidgets('설정에서 켜고 돌아오면 경고가 사라지고 다시 예약한다', (tester) async {
    final harness = await pumpApp(tester, stored: armed);
    harness.native.exactAllowed = false;
    await harness.controller.refreshAlarmPermission();
    await tester.pumpAndSettle();
    expect(find.text('알람이 늦게 울릴 수 있어요'), findsOneWidget);

    harness.native.exactAllowed = true;
    final before = harness.native.synced.length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('알람이 늦게 울릴 수 있어요'), findsNothing);
    expect(harness.native.synced.length, greaterThan(before));
  });

  testWidgets('권한이 있으면 아무것도 묻지 않는다', (tester) async {
    await pumpApp(tester, stored: armed);
    await tester.tap(find.text('변경'));
    await tester.pumpAndSettle();
    expect(find.text('✓ 알람이 제시간에 울려요'), findsOneWidget);
    await tester.tap(find.text('설정 저장하기'));
    await tester.pumpAndSettle();
    expect(find.text('딱 하나만 켜 주세요'), findsNothing);
  });

  const message = '알림을 켜 주세요';

  testWidgets('알림이 꺼져 있으면 스낵바로 알리고 설정으로 보낸다', (tester) async {
    final harness = await pumpApp(tester, stored: armed);
    harness.native.notificationsOn = false;
    await harness.controller.refreshAlarmPermission();
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);

    await tester.tap(find.text('켜기'));
    await tester.pumpAndSettle();
    expect(harness.native.notificationSettingsOpened, 1);
  });

  testWidgets('알림을 켜고 돌아오면 스낵바를 거둔다', (tester) async {
    final harness = await pumpApp(tester, stored: armed);
    harness.native.notificationsOn = false;
    await harness.controller.refreshAlarmPermission();
    await tester.pumpAndSettle();

    harness.native.notificationsOn = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
  });

  testWidgets('도착지를 정하기 전에는 알림을 재촉하지 않는다', (tester) async {
    final harness = await pumpApp(tester);
    harness.native.notificationsOn = false;
    await harness.controller.refreshAlarmPermission();
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
  });

  testWidgets('스낵바는 하단 버튼을 가리지 않고 저절로 사라진다', (tester) async {
    final harness = await pumpApp(tester, stored: armed);
    harness.native.notificationsOn = false;
    await harness.controller.refreshAlarmPermission();
    await tester.pumpAndSettle();

    final bar = tester.getRect(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Material),
          )
          .first,
    );
    final cta = tester.getRect(find.text('카톡으로 먼저 간다고 알리기'));
    expect(bar.bottom, lessThan(cta.top));

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
  });
}
