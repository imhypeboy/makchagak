import 'package:makchagak_server/api.dart';
import 'package:test/test.dart';

void main() {
  final api = MakchaApi(now: () => DateTime(2026, 11, 13, 22, 43));

  Map<String, Object?> body(ApiResponse response) =>
      response.body as Map<String, Object?>;

  test('/v1/plan은 기획서 예시 경로의 계산 결과를 돌려준다', () {
    final response = api.handle(
      'GET',
      Uri.parse('/v1/plan?origin=gangnam&destination=suwon'),
    );
    expect(response.status, 200);
    final json = body(response);
    expect(json['lastTrainAt'], '2026-11-13T23:09:30.000');
    expect(json['wakeDeadlineAt'], '2026-11-13T22:57:30.000');
    expect(json['timetableDate'], '2026-09-01');
    expect(json['exitLabel'], '강남역 2번 출구');
    expect(json['transitFare'], 1500);
    expect(json['missedTaxiFare'], 38600);
    expect(json['savings'], 37100);
    expect(json['phase'], 'imminent');
    expect(json['alternatives'], isNotEmpty);
  });

  test('now 파라미터로 기준 시각을 바꿀 수 있다', () {
    final response = api.handle(
      'GET',
      Uri.parse(
        '/v1/plan?origin=gangnam&destination=suwon&now=2026-11-14T00:18',
      ),
    );
    expect(body(response)['phase'], 'missed');
    expect(body(response)['serviceDate'], '2026-11-13T00:00:00.000');
  });

  test('잘못된 입력은 400', () {
    expect(api.handle('GET', Uri.parse('/v1/plan?origin=gangnam')).status, 400);
    expect(
      api
          .handle(
            'GET',
            Uri.parse('/v1/plan?origin=gangnam&destination=gangnam'),
          )
          .status,
      400,
    );
    expect(
      api
          .handle(
            'GET',
            Uri.parse('/v1/plan?origin=gangnam&destination=suwon&now=어제'),
          )
          .status,
      400,
    );
  });

  test('상권·역 목록과 기타 경로', () {
    final hubs = body(api.handle('GET', Uri.parse('/v1/hubs')))['hubs'] as List;
    expect(hubs, hasLength(8));
    final stations =
        body(api.handle('GET', Uri.parse('/v1/stations?q=수원')))['stations']
            as List;
    expect(stations, isNotEmpty);
    expect(api.handle('GET', Uri.parse('/health')).status, 200);
    expect(api.handle('GET', Uri.parse('/nope')).status, 404);
    expect(api.handle('POST', Uri.parse('/v1/plan')).status, 405);
  });
}
