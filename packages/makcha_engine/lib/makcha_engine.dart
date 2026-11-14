/// 막차각 계산 엔진.
///
/// 출발역·도착역·현재 시각을 받아 막차 시각, 기상 마지노선, 요금 비교,
/// 심야 대안 경로를 산출한다. Flutter 앱과 API 서버가 이 패키지 하나를 공유한다.
library;

export 'src/engine.dart';
export 'src/models.dart';
export 'src/seed_data.dart' show seedOutsideSeoulIds, seedStations;
