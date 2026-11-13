/// 1500 → "1,500원".
String won(int amount) => '${thousands(amount)}원';

String thousands(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer(amount < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// "23:42".
String hhmm(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// 남은 시간. 분은 올림해서 마감 전에 "0분"이 보이지 않게 한다.
/// 1분 미만은 초 단위로 보여준다.
String remaining(Duration duration) {
  if (duration <= Duration.zero) return '0초';
  if (duration < const Duration(minutes: 1)) return '${duration.inSeconds}초';
  final minutes = (duration.inSeconds / 60).ceil();
  if (minutes < 60) return '$minutes분';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours시간' : '$hours시간 $rest분';
}

const _dayNames = ['월', '화', '수', '목', '금', '토', '일'];

/// DateTime.weekday(1=월 … 7=일) → "금".
String dayName(int weekday) => _dayNames[weekday - 1];

/// {5, 6} → "금·토". [long]이면 "금요일·토요일".
String daysLabel(Set<int> weekdays, {bool long = false}) {
  final sorted = weekdays.toList()..sort();
  return sorted.map((d) => long ? '${dayName(d)}요일' : dayName(d)).join('·');
}
