// 경로별 추정 요금을 눈으로 확인하는 스크립트.
//   dart run tool/print_fares.dart gangnam suwon 2026-11-14T00:18
import 'package:makcha_engine/makcha_engine.dart';

void main(List<String> args) {
  const engine = MakchaEngine();
  final origin = args.isNotEmpty ? args[0] : 'gangnam';
  final destination = args.length > 1 ? args[1] : 'suwon';
  final now = args.length > 2 ? DateTime.parse(args[2]) : DateTime.now();
  final plan = engine.plan(
    originId: origin,
    destinationId: destination,
    now: now,
  );
  print('${plan.origin.name} → ${plan.destination.name} ${plan.distanceKm}km');
  print('서울 밖 구간 비율: ${plan.taxiOutsideFraction.toStringAsFixed(3)}');
  print('주간 택시: ${plan.dayTaxiFare}원');
  for (final band in plan.taxiBands) {
    print(
      '할증 ${band.percent}% (${band.startMinute}~${band.endMinute}분): ${band.fare}원',
    );
  }
  print('지하철: ${plan.transitFare}원 · 절약: ${plan.savings}원');
  for (final alt in plan.alternativesAt(now)) {
    print('대안: ${alt.title} ${alt.fare}원 (절약 ${alt.savings})');
  }
}
