import 'package:makcha_engine/makcha_engine.dart';

import '../core/formatters.dart';

/// "먼저 간다" 카톡 선언 템플릿.
String leavingMessage(NightPlan plan) =>
    '[막차각] 나 ${plan.destination.name} 가는 ${plan.timetableDate == null ? '예상 막차' : '막차'}(${hhmm(plan.lastTrainAt)}) 타려고 '
    '${plan.origin.name}에서 지금 먼저 일어날게! '
    '놓치면 택시비 ${won(plan.missedTaxiFare)}이라 먼저 출발함 🏃';

/// 막차를 놓친 뒤 귀가 경로 공유 템플릿.
String planBMessage(NightPlan plan, DateTime now) {
  return '[막차각] ${plan.destination.name} 가는 ${plan.timetableDate == null ? '예상 막차' : '막차'} 시간이 지나서 귀가 방법을 확인 중이야. '
      '${hhmm(now)} ${plan.origin.name} 기준 택시 예상 요금은 ${won(plan.taxiFareAt(now))}이야.';
}
