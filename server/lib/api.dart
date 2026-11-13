import 'package:makcha_engine/makcha_engine.dart';

class ApiResponse {
  const ApiResponse(this.status, this.body);

  final int status;
  final Object body;
}

/// HTTP와 분리한 라우팅. 서버와 테스트가 같은 함수를 쓴다.
class MakchaApi {
  const MakchaApi({this.engine = const MakchaEngine(), required this.now});

  final MakchaEngine engine;

  /// 한국 표준시 기준 현재 시각(타임존 없는 벽시계 값).
  final DateTime Function() now;

  ApiResponse handle(String method, Uri uri) {
    if (method != 'GET') {
      return const ApiResponse(405, {'error': 'GET만 지원해요'});
    }
    switch (uri.path) {
      case '/health':
        return const ApiResponse(200, {'ok': true});
      case '/v1/hubs':
        return ApiResponse(200, {
          'hubs': [for (final hub in engine.hubs) hub.toJson()],
        });
      case '/v1/stations':
        final results = engine.search(uri.queryParameters['q'] ?? '');
        return ApiResponse(200, {
          'stations': [for (final station in results) station.toJson()],
        });
      case '/v1/plan':
        return _plan(uri.queryParameters);
      default:
        return const ApiResponse(404, {'error': '없는 경로예요'});
    }
  }

  ApiResponse _plan(Map<String, String> query) {
    final origin = query['origin'];
    final destination = query['destination'];
    if (origin == null || destination == null) {
      return const ApiResponse(400, {'error': 'origin과 destination이 필요해요'});
    }
    final DateTime at;
    final rawNow = query['now'];
    if (rawNow == null) {
      at = now();
    } else {
      final parsed = DateTime.tryParse(rawNow);
      if (parsed == null) {
        return const ApiResponse(400, {
          'error': 'now는 ISO 8601 형식이어야 해요 (예: 2026-11-13T23:28)',
        });
      }
      at = parsed;
    }
    try {
      final plan = engine.plan(
        originId: origin,
        destinationId: destination,
        now: at,
      );
      return ApiResponse(200, plan.toJson(now: at));
    } on PlanException catch (e) {
      return ApiResponse(400, {'error': e.message});
    }
  }
}
