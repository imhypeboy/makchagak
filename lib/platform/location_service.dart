import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class Coordinates {
  const Coordinates(this.lat, this.lng);

  final double lat;
  final double lng;
}

/// 사용자가 직접 눌렀을 때만 1회 조회하는 대략 위치.
/// 백그라운드 위치 권한은 쓰지 않는다.
abstract class LocationService {
  /// 권한 거부·시간 초과·실내 음영 등으로 못 구하면 null.
  Future<Coordinates?> currentCoarse();
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<Coordinates?> currentCoarse() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 6),
        ),
      );
      return Coordinates(position.latitude, position.longitude);
    } catch (e) {
      debugPrint('위치 조회 실패: $e');
      return null;
    }
  }
}
