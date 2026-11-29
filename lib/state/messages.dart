import 'package:makcha_engine/makcha_engine.dart';

/// 공유 링크는 받는 사람이 그대로 열 수 있는 운영 주소를 쓴다.
/// 카카오톡은 이 주소의 OG 태그로 링크 카드를 그린다.
const shareOrigin = 'https://sultwihaesseo.vercel.app';

/// 받는 사람이 같은 출발·도착 경로의 막차를 바로 볼 수 있는 링크.
String routeShareLink(NightPlan plan) => Uri.parse('$shareOrigin/makchagak/')
    .replace(
      queryParameters: {'origin': plan.origin.id, 'dest': plan.destination.id},
    )
    .toString();

String _trainLabel(NightPlan plan) =>
    plan.timetableDate == null ? '예상 막차' : '막차';

/// 친구에게 말하듯 "12시 5분", "11시 40분"으로 읽는다.
String spokenTime(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return time.minute == 0 ? '$hour시' : '$hour시 ${time.minute}분';
}

/// 대략 금액은 천 원 단위로 반올림해 "2만 4천 원", "만 3천 원", "8천 원"처럼 말한다.
String spokenWon(int amount) {
  final rounded = ((amount + 500) ~/ 1000) * 1000;
  final man = rounded ~/ 10000;
  final cheon = (rounded % 10000) ~/ 1000;
  final parts = <String>[
    if (man > 0) man == 1 ? '만' : '$man만',
    if (cheon > 0) cheon == 1 ? '천' : '$cheon천',
  ];
  return parts.isEmpty ? '천 원' : '${parts.join(' ')} 원';
}

/// "잠실역" → "잠실". 대화에서는 역을 붙이지 않는 편이 자연스럽다.
String _place(String name) => name.length > 2 && name.endsWith('역')
    ? name.substring(0, name.length - 1)
    : name;

/// "먼저 간다" 카톡 메시지. 본문은 짧게 두고, 자세한 내용은 링크 카드가 맡는다.
String leavingMessage(NightPlan plan) =>
    '나 먼저 갈게!\n'
    '${_place(plan.destination.name)} 가는 ${_trainLabel(plan)}가 '
    '${spokenTime(plan.lastTrainAt)}이라 지금 나가야 돼.\n'
    '놓치면 택시비 ${spokenWon(plan.missedTaxiFare)}쯤 나와서 ㅠ\n'
    '\n'
    '${routeShareLink(plan)}';

/// 막차를 놓친 뒤 귀가 경로 공유 메시지.
String planBMessage(NightPlan plan, DateTime now) =>
    '${_place(plan.destination.name)} 가는 ${_trainLabel(plan)} 끊겼어 ㅠ '
    '다른 방법으로 갈게.\n'
    '지금 ${_place(plan.origin.name)}에서 택시 타면 '
    '${spokenWon(plan.taxiFareAt(now))}쯤 나오네.\n'
    '\n'
    '${routeShareLink(plan)}';
