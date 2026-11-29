import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/state/messages.dart';

void main() {
  test('막차 시각은 말하듯 읽는다', () {
    expect(spokenTime(DateTime(2026, 11, 20, 0, 5)), '12시 5분');
    expect(spokenTime(DateTime(2026, 11, 19, 23, 40)), '11시 40분');
    expect(spokenTime(DateTime(2026, 11, 19, 23)), '11시');
  });

  test('택시비는 천 원 단위로 말한다', () {
    expect(spokenWon(24200), '2만 4천 원');
    expect(spokenWon(12900), '만 3천 원');
    expect(spokenWon(38600), '3만 9천 원');
    expect(spokenWon(20300), '2만 원');
    expect(spokenWon(8400), '8천 원');
    expect(spokenWon(1200), '천 원');
  });
}
