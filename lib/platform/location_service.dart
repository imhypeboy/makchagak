import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class Coordinates {
  const Coordinates(this.lat, this.lng);

  final double lat;
  final double lng;
}

enum LocationIssue { permissionDenied, timedOut, unavailable, outsideArea }

class LocationLookupException implements Exception {
  const LocationLookupException(this.issue);
  final LocationIssue issue;
}

String locationIssueMessage(LocationIssue? issue) => switch (issue) {
  LocationIssue.permissionDenied =>
    '위치 권한이 꺼져 있어요. 브라우저에서 위치 접근을 허용하거나 출발역을 직접 골라 주세요.',
  LocationIssue.timedOut => '위치를 찾는 데 시간이 걸려요. 다시 시도하거나 출발역을 직접 골라 주세요.',
  LocationIssue.outsideArea => '현재 위치 주변에 등록된 주요 상권이 없어요. 출발역을 직접 골라 주세요.',
  _ => '현재 위치를 확인하지 못했어요. 다시 시도하거나 출발역을 직접 골라 주세요.',
};

/// 사용자가 직접 눌렀을 때만 1회 조회하는 대략 위치.
/// 백그라운드 위치 권한은 쓰지 않는다.
abstract class LocationService {
  /// null means unavailable; known failures carry a LocationLookupException.
  Future<Coordinates?> currentCoarse();
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<Coordinates?> currentCoarse() async {
    try {
      // The browser's position request handles permission itself. Calling the
      // web plugin's requestPermission first performs an unbounded extra lookup
      // and incorrectly turns position errors into permanent permission denial.
      if (!kIsWeb) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw const LocationLookupException(LocationIssue.unavailable);
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          throw const LocationLookupException(LocationIssue.permissionDenied);
        }
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      ).timeout(const Duration(seconds: 12));
      return Coordinates(position.latitude, position.longitude);
    } on LocationLookupException {
      rethrow;
    } on PermissionDeniedException {
      throw const LocationLookupException(LocationIssue.permissionDenied);
    } on TimeoutException {
      throw const LocationLookupException(LocationIssue.timedOut);
    } catch (e) {
      debugPrint('위치 조회 실패: $e');
      throw const LocationLookupException(LocationIssue.unavailable);
    }
  }
}
