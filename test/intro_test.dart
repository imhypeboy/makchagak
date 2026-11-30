// 첫 실행 화면은 처음 한 번만 보인다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/app.dart';
import 'package:makchagak/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show FakeLocation, FakeNative, FakeShare;

Future<AppController> open(
  WidgetTester tester,
  Map<String, Object> stored,
) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(stored);
  final controller = AppController(
    prefs: await SharedPreferences.getInstance(),
    clock: () => DateTime(2026, 11, 13, 22),
    native: FakeNative(),
    location: FakeLocation(),
    share: FakeShare(),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MakchagakApp(controller: controller, checkHome: true),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('처음에는 안내 화면, 시작하면 홈으로 가고 다시 보이지 않는다', (tester) async {
    final controller = await open(tester, {});
    expect(find.text('막차, 놓치지 마세요'), findsOneWidget);

    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('체크 시작'), findsOneWidget);
    expect(controller.prefs.getBool('introSeen'), true);
  });

  testWidgets('이미 본 사람은 바로 홈', (tester) async {
    await open(tester, {'introSeen': true});
    expect(find.text('막차, 놓치지 마세요'), findsNothing);
    expect(find.text('체크 시작'), findsOneWidget);
  });
}
