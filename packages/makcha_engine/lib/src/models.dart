/// 주요 상권(거점)에만 붙는 부가 정보.
class HubInfo {
  const HubInfo({required this.exitNo, required this.walkMinutes});

  /// 술자리에서 역으로 들어갈 때 기준이 되는 출구 번호.
  final int exitNo;

  /// 상권 평균 도보 시간(술집 → 개찰구).
  final int walkMinutes;
}

class Station {
  const Station({
    required this.id,
    required this.name,
    required this.lines,
    required this.lat,
    required this.lng,
    this.hub,
  });

  final String id;
  final String name;
  final List<String> lines;
  final double lat;
  final double lng;
  final HubInfo? hub;

  bool get isHub => hub != null;
  String get linesLabel => lines.join(' · ');

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'lines': lines,
    'lat': lat,
    'lng': lng,
    if (hub != null) 'exitNo': hub!.exitNo,
    if (hub != null) 'walkMinutes': hub!.walkMinutes,
  };
}

/// 잠금화면 상태 머신(F-06)과 같은 4단계.
enum PlanPhase {
  /// 기상 마지노선 30분 전까지.
  relaxed,

  /// 기상 마지노선 30분 전 ~ 마지노선.
  imminent,

  /// 마지노선 경과 ~ 막차 출발.
  golden,

  /// 막차 출발 이후.
  missed,
}

/// 택시 심야 할증 구간. 분 단위는 영업일 자정 기준(02:00 = 1560).
class TaxiBand {
  const TaxiBand({
    required this.startMinute,
    required this.endMinute,
    required this.percent,
    required this.fare,
  });

  final int startMinute;
  final int endMinute;
  final int percent;
  final int fare;

  bool containsMinute(int minute) =>
      minute >= startMinute && minute < endMinute;

  Map<String, Object?> toJson() => {
    'startMinute': startMinute,
    'endMinute': endMinute,
    'percent': percent,
    'fare': fare,
  };
}

/// 막차를 놓친 뒤의 이동 대안.
class NightAlternative {
  const NightAlternative({
    required this.title,
    required this.detail,
    required this.fare,
    this.savings,
    this.durationMinutes,
  });

  final String title;
  final String detail;
  final int fare;

  /// 지금 택시를 타는 것과 비교한 절약액. 절약이 없으면 null.
  final int? savings;
  final int? durationMinutes;

  Map<String, Object?> toJson() => {
    'title': title,
    'detail': detail,
    'fare': fare,
    'savings': savings,
    'durationMinutes': durationMinutes,
  };
}

/// 절약액을 생활 단위로 바꾼 표현.
class SavingsUnit {
  const SavingsUnit(this.emoji, this.label);

  final String emoji;
  final String label;
}

/// 하룻밤(영업일 05:00 ~ 다음 날 05:00)의 귀가 계획.
class NightPlan {
  const NightPlan({
    required this.origin,
    required this.destination,
    required this.serviceDate,
    required this.lastTrainAt,
    this.timetableDate,
    required this.walkMinutes,
    required this.exitNo,
    required this.viaTransfer,
    required this.distanceKm,
    required this.transitFare,
    required this.dayTaxiFare,
    required this.taxiOutsideFraction,
    required this.taxiBands,
    required this.alternativesBuilder,
  });

  final Station origin;
  final Station destination;

  /// 영업일의 00:00.
  final DateTime serviceDate;
  final DateTime lastTrainAt;

  /// 공식 운행시각표의 기준일. 추정 시각에는 값이 없다.
  final String? timetableDate;
  final int walkMinutes;
  final int? exitNo;
  final bool viaTransfer;
  final double distanceKm;
  final int transitFare;
  final int dayTaxiFare;

  /// 전체 거리 중 서울 밖 구간의 비율(택시 시계외 할증 대상). 없으면 0.
  final double taxiOutsideFraction;
  final List<TaxiBand> taxiBands;
  final List<NightAlternative> Function(NightPlan plan, DateTime now)
  alternativesBuilder;

  static const imminentWindow = Duration(minutes: 30);
  static const vibrateLead = Duration(minutes: 10);

  /// 자리에서 일어나야 하는 마지노선.
  DateTime get wakeDeadlineAt =>
      lastTrainAt.subtract(Duration(minutes: walkMinutes));

  /// 진동 알림 시각(마지노선 10분 전).
  DateTime get vibrateAlertAt => wakeDeadlineAt.subtract(vibrateLead);

  /// 이 영업일이 끝나는 시각(다음 날 05:00).
  DateTime get serviceEndsAt => serviceDate.add(const Duration(hours: 29));

  String get exitLabel =>
      exitNo == null ? '${origin.name} 가까운 출구' : '${origin.name} $exitNo번 출구';

  int minuteOf(DateTime t) => t.difference(serviceDate).inMinutes;

  PlanPhase phaseAt(DateTime now) {
    if (!now.isBefore(lastTrainAt)) return PlanPhase.missed;
    if (!now.isBefore(wakeDeadlineAt)) return PlanPhase.golden;
    if (!now.isBefore(wakeDeadlineAt.subtract(imminentWindow))) {
      return PlanPhase.imminent;
    }
    return PlanPhase.relaxed;
  }

  /// 해당 시각의 할증 구간. 할증 시간대가 아니면 null.
  TaxiBand? bandAt(DateTime t) {
    final minute = minuteOf(t);
    for (final band in taxiBands) {
      if (band.containsMinute(minute)) return band;
    }
    return null;
  }

  int taxiFareAt(DateTime t) => bandAt(t)?.fare ?? dayTaxiFare;
  int taxiPercentAt(DateTime t) => bandAt(t)?.percent ?? 0;

  /// 막차를 놓친 직후 택시를 탔을 때의 요금과 할증률.
  int get missedTaxiFare => taxiFareAt(lastTrainAt);
  int get missedTaxiPercent => taxiPercentAt(lastTrainAt);

  /// 막차를 타면 아끼는 금액.
  int get savings => missedTaxiFare - transitFare;

  List<NightAlternative> alternativesAt(DateTime now) =>
      alternativesBuilder(this, now);

  Map<String, Object?> toJson({DateTime? now}) => {
    'origin': origin.toJson(),
    'destination': destination.toJson(),
    'serviceDate': serviceDate.toIso8601String(),
    'lastTrainAt': lastTrainAt.toIso8601String(),
    'timetableDate': timetableDate,
    'wakeDeadlineAt': wakeDeadlineAt.toIso8601String(),
    'vibrateAlertAt': vibrateAlertAt.toIso8601String(),
    'walkMinutes': walkMinutes,
    'exitNo': exitNo,
    'exitLabel': exitLabel,
    'viaTransfer': viaTransfer,
    'distanceKm': distanceKm,
    'transitFare': transitFare,
    'dayTaxiFare': dayTaxiFare,
    'taxiOutsideFraction': taxiOutsideFraction,
    'missedTaxiFare': missedTaxiFare,
    'missedTaxiPercent': missedTaxiPercent,
    'savings': savings,
    'taxiBands': [for (final band in taxiBands) band.toJson()],
    if (now != null) 'now': now.toIso8601String(),
    if (now != null) 'phase': phaseAt(now).name,
    if (now != null) 'taxiFareNow': taxiFareAt(now),
    if (now != null) 'taxiPercentNow': taxiPercentAt(now),
    if (now != null)
      'alternatives': [for (final alt in alternativesAt(now)) alt.toJson()],
  };
}
