import 'metro_timetable_data.dart';

const _transferSeconds = 5 * 60;

// 한국천문연구원 및 우주항공청의 2026·2027 월력요항과 추가 지정일.
const _holidays = {
  2026: {
    101,
    216,
    217,
    218,
    301,
    302,
    501,
    505,
    524,
    525,
    603,
    606,
    717,
    815,
    817,
    924,
    925,
    926,
    1003,
    1005,
    1009,
    1225,
  },
  2027: {
    101,
    206,
    207,
    208,
    209,
    301,
    501,
    503,
    505,
    513,
    606,
    717,
    719,
    815,
    816,
    914,
    915,
    916,
    1003,
    1004,
    1009,
    1011,
    1225,
    1227,
  },
};

typedef _Connection = ({
  int departure,
  int arrival,
  String origin,
  String destination,
  int train,
});

typedef ScheduledLastTrain = ({int departureSeconds, int transfers});

final _parsedDays = <String, List<_Connection>>{};

String? _dayType(DateTime day) {
  final holidays = _holidays[day.year];
  if (holidays == null || day.isBefore(DateTime.parse(metroTimetableDate))) {
    return null;
  }
  if (day.weekday == DateTime.sunday ||
      holidays.contains(day.month * 100 + day.day)) {
    return 'END';
  }
  return day.weekday == DateTime.saturday ? 'SAT' : 'DAY';
}

List<_Connection> _parseDay(String day) => [
  for (final row in metroConnections[day]!.trim().split('\n'))
    _parseConnection(row),
];

_Connection _parseConnection(String row) {
  final parts = row.split(',');
  return (
    departure: int.parse(parts[0]),
    arrival: int.parse(parts[1]),
    origin: parts[2],
    destination: parts[3],
    train: int.parse(parts[4]),
  );
}

ScheduledLastTrain? scheduledLastTrain(
  String origin,
  String destination,
  DateTime serviceDate,
) {
  final day = _dayType(serviceDate);
  if (day == null) return null;

  final connections = _parsedDays.putIfAbsent(day, () => _parseDay(day));
  final latestBoarding = <String, ScheduledLastTrain>{};
  final reachableTrains = <int, ({String station, int transfers})>{};

  // Scan backwards. A segment works if it reaches the destination, continues
  // on the same train, or arrives in time to board a connecting train.
  for (final leg in connections) {
    final continuing = reachableTrains[leg.train];
    var transfers = continuing?.station == leg.destination
        ? continuing?.transfers
        : null;
    final onward = latestBoarding[leg.destination];
    if (leg.destination == destination) {
      transfers = 0;
    } else if (onward != null &&
        leg.arrival + _transferSeconds <= onward.departureSeconds) {
      final viaStation = onward.transfers + 1;
      if (transfers == null || viaStation < transfers) transfers = viaStation;
    }
    if (transfers == null) {
      reachableTrains.remove(leg.train);
      continue;
    }
    reachableTrains[leg.train] = (station: leg.origin, transfers: transfers);

    final prior = latestBoarding[leg.origin];
    if (prior == null ||
        (prior.departureSeconds == leg.departure &&
            prior.transfers > transfers)) {
      latestBoarding[leg.origin] = (
        departureSeconds: leg.departure,
        transfers: transfers,
      );
    }
  }
  return latestBoarding[origin];
}
