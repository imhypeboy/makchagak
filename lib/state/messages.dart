import 'package:makcha_engine/makcha_engine.dart';

import '../core/formatters.dart';

/// "먼저 간다" 카톡 선언 템플릿.
String leavingMessage(NightPlan plan) =>
    '[막차각] 나 ${plan.destination.name} 가는 막차(${hhmm(plan.lastTrainAt)}) 타려고 '
    '${plan.origin.name}에서 지금 먼저 일어날게! '
    '놓치면 택시비 ${won(plan.missedTaxiFare)}이라 먼저 출발함 🏃';

/// 막차를 놓친 뒤 귀가 경로 공유 템플릿.
String planBMessage(NightPlan plan, DateTime now) {
  final alternatives = plan.alternativesAt(now);
  final route = alternatives.isEmpty
      ? '택시(예상 ${won(plan.taxiFareAt(now))})'
      : '${alternatives.first.title}(예상 ${won(alternatives.first.fare)})';
  return '[막차각] ${plan.destination.name} 가는 막차가 끊겨서 $route로 귀가할게. '
      '${hhmm(now)} ${plan.origin.name} 출발 🚌';
}
