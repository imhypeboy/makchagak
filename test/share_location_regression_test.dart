import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/platform/share_service.dart';
import 'package:makchagak/platform/location_service.dart';
import 'widget_test.dart' show pumpApp, gangnamToSuwon;

// Regression: ISSUE-001/002 — share handoff and actionable location fallback.
// Found by /qa on 2026-11-19. Browser/host delivery is verified separately.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('공유 결과 unavailable은 실패가 아니라 완료 상태 미지원이다', () async {
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => 'dev.fluttercommunity.plus/share/unavailable',
    );
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        throw PlatformException(code: 'clipboard-denied');
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    expect(
      await const PlatformShareService().shareText('synthetic QA message'),
      ShareOutcome.shared,
    );
  });

  testWidgets('공유와 복사가 모두 막혀도 직접 복사할 메시지를 보여준다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.share.outcome = ShareOutcome.failed;
    await tester.tap(find.text('카톡으로 먼저 간다고 알리기'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
    expect(find.text('메시지 복사'), findsOneWidget);
  });

  testWidgets('위치 실패의 원인을 지하 매장으로 단정하지 않는다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.location.result = null;
    await tester.tap(find.bySemanticsLabel('현위치로 갱신'));
    await tester.pumpAndSettle();
    expect(find.textContaining('지하 매장이라'), findsNothing);
    expect(find.text('현재 위치 다시 찾기'), findsOneWidget);
  });

  for (final issue in [
    LocationIssue.permissionDenied,
    LocationIssue.timedOut,
  ]) {
    testWidgets('위치 오류 $issue 는 해당 사유와 재시도를 보여준다', (tester) async {
      final harness = await pumpApp(tester, stored: gangnamToSuwon);
      harness.location.error = LocationLookupException(issue);
      await tester.tap(find.bySemanticsLabel('현위치로 갱신'));
      await tester.pumpAndSettle();
      expect(find.text(locationIssueMessage(issue)), findsOneWidget);
      harness.location.error = null;
      harness.location.result = const Coordinates(37.5570, 126.9240);
      await tester.tap(find.text('현재 위치 다시 찾기'));
      await tester.pumpAndSettle();
      expect(harness.controller.origin.id, 'hongdae');
      expect(find.text('출발 상권 선택'), findsNothing);
    });
  }

  testWidgets('위치 조회는 성공했지만 주변 상권이 없으면 권한 오류와 구분한다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.location.result = const Coordinates(35.1796, 129.0756);
    await tester.tap(find.bySemanticsLabel('현위치로 갱신'));
    await tester.pumpAndSettle();
    expect(
      find.text(locationIssueMessage(LocationIssue.outsideArea)),
      findsOneWidget,
    );
  });

  testWidgets('복사 재시도도 막히면 메시지를 길게 눌러 복사하도록 안내한다', (tester) async {
    final harness = await pumpApp(tester, stored: gangnamToSuwon);
    harness.share.outcome = ShareOutcome.failed;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        throw PlatformException(code: 'clipboard-denied');
      }
      if (call.method == 'Clipboard.hasStrings') return {'value': false};
      if (call.method == 'LiveText.isLiveTextInputAvailable') return false;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.tap(find.text('카톡으로 먼저 간다고 알리기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('메시지 복사'));
    await tester.pumpAndSettle();
    expect(find.textContaining('길게 눌러'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
  });
}
