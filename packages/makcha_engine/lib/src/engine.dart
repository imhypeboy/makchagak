import 'dart:math' as math;

import 'models.dart';
import 'seed_data.dart';

/// 계획을 만들 수 없는 입력(없는 역, 출발·도착 동일 등).
class PlanException implements Exception {
  const PlanException(this.message);

  final String message;

  @override
  String toString() => 'PlanException: $message';
}

/// 표본 데이터로 고정해 둔 경로. 값이 있으면 추정식보다 우선한다.
class _CuratedRoute {
  const _CuratedRoute({
    required this.lastTrainMinute,
    required this.distanceKm,
    required this.transitFare,
    required this.bandFares,
    required this.alternatives,
  });

  final int lastTrainMinute;
  final double distanceKm;
  final int transitFare;
  final Map<int, int> bandFares;
  final List<NightAlternative> Function(NightPlan plan, DateTime now)
  alternatives;
}

class MakchaEngine {
  const MakchaEngine({this.stations = seedStations});

  final List<Station> stations;

  // ── 요금·시간 추정 계수 ─────────────────────────────────────────────
  // 택시 요금 계수는 기획서 예시 경로(강남역→수원역 28.4km, 40% 할증 24,500원)에
  // 맞춰 보정한 값이다. 실제 요금 API를 붙이면 이 계수를 다시 맞춘다.
  static const _taxiBaseFare = 4800;
  static const _taxiBaseKm = 1.6;
  static const _taxiPerKm = 474;
  static const _nightBusFare = 2500;
  static const _transitBaseFare = 1550;

  /// (시작 분, 끝 분, 할증률). 분은 영업일 자정 기준.
  static const _bandDefs = [
    (1320, 1380, 20),
    (1380, 1560, 40),
    (1560, 1680, 20),
  ];

  static final _curated = <String, _CuratedRoute>{
    'gangnam>suwon': _CuratedRoute(
      lastTrainMinute: 23 * 60 + 54,
      distanceKm: 28.4,
      transitFare: 1500,
      bandFares: {20: 21200, 40: 24500},
      alternatives: _gangnamSuwonAlternatives,
    ),
  };

  List<Station> get hubs => [
    for (final s in stations)
      if (s.isHub) s,
  ];

  Station? stationById(String id) {
    for (final s in stations) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// 역 이름이나 호선으로 검색한다. 빈 검색어면 전체를 돌려준다.
  List<Station> search(String query) {
    final q = _normalize(query);
    if (q.isEmpty) return stations;
    return [
      for (final s in stations)
        if (_normalize(s.name).contains(q) ||
            s.lines.any((line) => _normalize(line).contains(q)))
          s,
    ];
  }

  /// 좌표에서 가장 가까운 주요 상권. [maxKm]보다 멀면 null.
  Station? nearestHub(double lat, double lng, {double maxKm = 2.5}) {
    Station? best;
    var bestKm = double.infinity;
    for (final hub in hubs) {
      final km = haversineKm(lat, lng, hub.lat, hub.lng);
      if (km < bestKm) {
        best = hub;
        bestKm = km;
      }
    }
    return bestKm <= maxKm ? best : null;
  }

  /// 새벽 05:00 전은 전날 밤의 연장으로 본다.
  static DateTime serviceDateOf(DateTime now) {
    final shifted = now.subtract(const Duration(hours: 5));
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  NightPlan plan({
    required String originId,
    required String destinationId,
    required DateTime now,
  }) => planForServiceDate(
    originId: originId,
    destinationId: destinationId,
    serviceDate: serviceDateOf(now),
  );

  NightPlan planForServiceDate({
    required String originId,
    required String destinationId,
    required DateTime serviceDate,
  }) {
    final origin = stationById(originId);
    final destination = stationById(destinationId);
    if (origin == null) throw PlanException('출발역을 찾을 수 없어요: $originId');
    if (destination == null) {
      throw PlanException('도착역을 찾을 수 없어요: $destinationId');
    }
    if (origin.id == destination.id) {
      throw const PlanException('출발역과 도착역이 같아요');
    }

    final day = DateTime(serviceDate.year, serviceDate.month, serviceDate.day);
    final curated = _curated['${origin.id}>${destination.id}'];
    final viaTransfer = !origin.lines.any(destination.lines.contains);
    final distanceKm =
        curated?.distanceKm ??
        _round1(
          haversineKm(
                origin.lat,
                origin.lng,
                destination.lat,
                destination.lng,
              ) *
              1.1,
        );
    final lastTrainMinute =
        curated?.lastTrainMinute ??
        _estimateLastTrainMinute(day, distanceKm, viaTransfer);
    final dayTaxiFare = _dayTaxiFare(distanceKm);

    return NightPlan(
      origin: origin,
      destination: destination,
      serviceDate: day,
      lastTrainAt: day.add(Duration(minutes: lastTrainMinute)),
      walkMinutes: origin.hub?.walkMinutes ?? 10,
      exitNo: origin.hub?.exitNo,
      viaTransfer: viaTransfer,
      distanceKm: distanceKm,
      transitFare: curated?.transitFare ?? _transitFare(distanceKm),
      dayTaxiFare: dayTaxiFare,
      taxiBands: [
        for (final (start, end, percent) in _bandDefs)
          TaxiBand(
            startMinute: start,
            endMinute: end,
            percent: percent,
            fare:
                curated?.bandFares[percent] ??
                _round100(dayTaxiFare * (100 + percent) / 100),
          ),
      ],
      alternativesBuilder: curated?.alternatives ?? _genericAlternatives,
    );
  }

  // ── 추정식 ────────────────────────────────────────────────────────

  static int _dayTaxiFare(double km) =>
      _round100(_taxiBaseFare + math.max(0, km - _taxiBaseKm) * _taxiPerKm);

  /// 수도권 통합 거리비례 요금(10km 기본, 50km까지 5km마다, 이후 8km마다 100원).
  static int _transitFare(double km) {
    if (km <= 10) return _transitBaseFare;
    if (km <= 50) return _transitBaseFare + ((km - 10) / 5).ceil() * 100;
    return _transitBaseFare + 800 + ((km - 50) / 8).ceil() * 100;
  }

  /// 도착역 운행 종료 시각에서 이동 시간을 거꾸로 빼서 출발역 막차를 추정한다.
  /// 금요일 밤은 평일 시간표, 토·일 밤은 주말 시간표로 본다.
  static int _estimateLastTrainMinute(
    DateTime serviceDate,
    double km,
    bool viaTransfer,
  ) {
    final weekend = serviceDate.weekday >= DateTime.saturday;
    final arrivalCutoff = weekend ? 1440 : 1490;
    final originLast = weekend ? 1425 : 1465;
    final travel = (km * 1.9).round() + 6 + (viaTransfer ? 7 : 0);
    return (arrivalCutoff - travel).clamp(1320, originLast);
  }

  static List<NightAlternative> _genericAlternatives(
    NightPlan plan,
    DateTime now,
  ) {
    final taxiNow = plan.taxiFareAt(now);
    final percent = plan.taxiPercentAt(now);
    final relayFare =
        _nightBusFare +
        _round100(_dayTaxiFare(plan.distanceKm * 0.45) * (100 + percent) / 100);
    final relaySavings = taxiNow - relayFare;
    return [
      if (relaySavings > 0)
        NightAlternative(
          title: '심야버스(N버스) → 중간 환승 후 택시',
          detail: '${plan.origin.name} 인근 정류장 · 노선은 지도 앱에서 확인',
          fare: relayFare,
          savings: relaySavings,
          durationMinutes: (plan.distanceKm * 2.2).round() + 15,
        ),
      NightAlternative(
        title: '첫차까지 기다렸다가 지하철',
        detail: '05:30 전후 첫차 · ${plan.destination.name}까지',
        fare: plan.transitFare,
      ),
    ];
  }

  static List<NightAlternative> _gangnamSuwonAlternatives(
    NightPlan plan,
    DateTime now,
  ) {
    const n61Anchor = 23 * 60 + 34;
    const n61Headway = 25;
    const n61End = 27 * 60 + 30;
    const m5422Departure = 24 * 60 + 30;
    const m5422Walk = 4;

    final minute = plan.minuteOf(now);
    final taxiNow = plan.taxiFareAt(now);
    final percent = plan.taxiPercentAt(now);
    final alternatives = <NightAlternative>[];

    if (minute <= n61End) {
      final waited = math.max(0, minute - n61Anchor);
      final wait = (n61Headway - waited % n61Headway) % n61Headway;
      final fare = _nightBusFare + _round100(7857 * (100 + percent) / 100);
      alternatives.add(
        NightAlternative(
          title: '심야버스 N61번 → 사당역 환승 후 택시',
          detail: '${plan.exitLabel} 앞 · ${wait == 0 ? '곧 도착' : '$wait분 뒤 도착'}',
          fare: fare,
          savings: taxiNow > fare ? taxiNow - fare : null,
          durationMinutes: 42,
        ),
      );
    }
    if (minute + m5422Walk <= m5422Departure) {
      alternatives.add(
        const NightAlternative(
          title: '심야 광역버스 M5422번 막차',
          detail: '00:30 출발 · 도보 $m5422Walk분 거리',
          fare: 2800,
        ),
      );
    }
    if (alternatives.isEmpty) return _genericAlternatives(plan, now);
    return alternatives;
  }
}

/// 절약액을 누구나 바로 체감하는 생활 단위로 바꾼다.
SavingsUnit savingsUnitFor(int savings) {
  if (savings < 6000) return const SavingsUnit('☕', '아메리카노 한 잔');
  if (savings < 12000) return const SavingsUnit('🍜', '국밥 한 그릇');
  if (savings < 20000) return const SavingsUnit('🍻', '생맥주 세 잔');
  if (savings < 30000) return const SavingsUnit('🍗', '치킨 한 마리');
  if (savings < 45000) return const SavingsUnit('🍗', '치킨에 맥주까지');
  return const SavingsUnit('🥩', '삼겹살 2인분');
}

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthKm = 6371.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

String _normalize(String value) {
  final compact = value.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  return compact.endsWith('역') && compact.length > 1
      ? compact.substring(0, compact.length - 1)
      : compact;
}

int _round100(num value) => (value / 100).round() * 100;
double _round1(double value) => (value * 10).round() / 10;
