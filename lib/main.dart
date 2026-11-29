import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'platform/checker_navigation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'platform/location_service.dart';
import 'platform/native_bridge.dart';
import 'platform/share_service.dart';
import 'state/app_controller.dart';

/// 시연·검증용 기준 시각. `?now=2026-11-13T23:28`(웹) 또는
/// `--dart-define=DEMO_NOW=...`로 주면 그 시각부터 시계가 흐른다.
DateTime Function() buildClock(String? demoNow) {
  final start = demoNow == null || demoNow.isEmpty
      ? null
      : DateTime.tryParse(demoNow);
  if (start == null) return DateTime.now;
  final offset = start.difference(DateTime.now());
  return () => DateTime.now().add(offset);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final fonts = FontLoader('NotoSansKR')
    ..addFont(rootBundle.load('assets/fonts/NotoSansKR-400.ttf'))
    ..addFont(rootBundle.load('assets/fonts/NotoSansKR-700.ttf'));
  await fonts.load();
  final prefs = await SharedPreferences.getInstance();
  final params = Uri.base.queryParameters;
  final controller = AppController(
    prefs: prefs,
    clock: buildClock(
      params['now'] ?? const String.fromEnvironment('DEMO_NOW'),
    ),
    native: createNativeBridge(),
    location: const GeolocatorLocationService(),
    share: const PlatformShareService(),
    launchParams: params,
  )..start();
  runApp(MakchagakApp(controller: controller, checkHome: !kIsWeb));
  WidgetsBinding.instance.addPostFrameCallback((_) => notifyCheckerReady());
}
