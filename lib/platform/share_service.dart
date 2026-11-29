import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:makcha_engine/makcha_engine.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum ShareOutcome { shared, cancelled, copied, failed }

/// 메신저 공유와 외부 택시 앱 호출.
abstract class ShareService {
  /// OS 공유 시트를 띄운다. 시트를 못 띄우면 클립보드에 복사한다.
  Future<ShareOutcome> shareText(String text);

  /// 택시 호출 앱을 연다. 하나도 못 열면 false.
  Future<bool> openTaxiApp();

  Future<bool> openTransitDirections(Station origin, Station destination);
}

class PlatformShareService implements ShareService {
  const PlatformShareService();

  static final _taxiTargets = [Uri.parse('kakaot://'), Uri.parse('uber://')];
  static final _taxiStorePage = Uri.parse(
    'https://play.google.com/store/apps/details?id=com.kakao.taxi',
  );

  @override
  Future<bool> openTransitDirections(
    Station origin,
    Station destination,
  ) async {
    String point(Station station) =>
        '${station.name},${station.lat},${station.lng}';
    final url = Uri(
      scheme: 'https',
      host: 'map.kakao.com',
      pathSegments: [
        'link',
        'by',
        'traffic',
        point(origin),
        point(destination),
      ],
    );
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ShareOutcome> shareText(String text) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: text,
          mailToFallbackEnabled: false,
          downloadFallbackEnabled: false,
        ),
      );
      // Web resolves with unavailable after a successful navigator.share call:
      // it cannot report the chosen destination, not whether the API opened.
      return result.status == ShareResultStatus.dismissed
          ? ShareOutcome.cancelled
          : ShareOutcome.shared;
    } catch (e) {
      debugPrint('공유 시트 실패, 복사로 대체: $e');
    }
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return ShareOutcome.copied;
    } catch (_) {
      return ShareOutcome.failed;
    }
  }

  @override
  Future<bool> openTaxiApp() async {
    if (!kIsWeb) {
      for (final target in _taxiTargets) {
        try {
          if (await launchUrl(target, mode: LaunchMode.externalApplication)) {
            return true;
          }
        } catch (_) {
          // 설치되지 않은 앱이면 다음 후보로 넘어간다.
        }
      }
    }
    try {
      return await launchUrl(
        _taxiStorePage,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
