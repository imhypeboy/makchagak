import 'package:flutter_test/flutter_test.dart';
import 'package:makchagak/core/formatters.dart';

void main() {
  test('원화 표기', () {
    expect(won(0), '0원');
    expect(won(800), '800원');
    expect(won(1500), '1,500원');
    expect(won(24500), '24,500원');
    expect(won(1234567), '1,234,567원');
  });

  test('시각 표기는 두 자리로 맞춘다', () {
    expect(hhmm(DateTime(2026, 11, 14, 0, 5)), '00:05');
    expect(hhmm(DateTime(2026, 11, 13, 23, 42)), '23:42');
  });

  test('남은 시간: 분은 올림, 1분 미만은 초', () {
    expect(remaining(const Duration(minutes: 14)), '14분');
    expect(remaining(const Duration(minutes: 13, seconds: 1)), '14분');
    expect(remaining(const Duration(seconds: 59)), '59초');
    expect(remaining(const Duration(minutes: 60)), '1시간');
    expect(remaining(const Duration(hours: 2, minutes: 42)), '2시간 42분');
    expect(remaining(Duration.zero), '0초');
    expect(remaining(const Duration(seconds: -5)), '0초');
  });

  test('요일 표기는 월요일부터 정렬한다', () {
    expect(daysLabel({6, 5}), '금·토');
    expect(daysLabel({5, 6}, long: true), '금요일·토요일');
    expect(daysLabel({7, 1}), '월·일');
  });
}
