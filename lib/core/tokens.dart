import 'package:flutter/material.dart';

/// 확정 컬러 토큰. 화면 코드는 HEX를 직접 쓰지 않고 여기서만 가져온다.
abstract final class AppColors {
  /// 앱 전체 배경.
  static const obsidian = Color(0xFF0D0E11);

  /// 정보 카드 표면.
  static const slate = Color(0xFF16181D);

  /// 요약 배지·보조 버튼·입력창.
  static const pill = Color(0xFF22252D);

  /// 카드 내부 1px 구분선.
  static const hairline = Color(0xFF242730);

  /// CTA 배경, 히어로 숫자, 선택 상태.
  static const cream = Color(0xFFF5F2EB);

  /// 긴급 배지, 집중 할증 요금, 막차 종료 경고.
  static const coral = Color(0xFFFF6B4A);

  /// 자동 방어 활성 상태 점에만 쓴다.
  static const emerald = Color(0xFF10B981);

  static const textSecondary = Color(0xFF9CA3AF);
  static const textMuted = Color(0xFF888F9D);
}

/// 게임 체크 화면의 색. 웹 체커와 같은 값을 쓴다.
abstract final class CheckColors {
  static const play = Color(0xFFC8F56B);
  static const onPlay = Color(0xFF202B0E);
  static const playSoft = Color(0xFFDCFFAB);
  static const route = Color(0xFF75D3FF);
  static const routeSurface = Color(0xFF1F323D);
  static const red = Color(0xFFFFADA6);
  static const yellow = Color(0xFFFFDA77);
  static const green = Color(0xFFA1E8B4);
  static const redSurface = Color(0xFF382320);
  static const yellowSurface = Color(0xFF352B19);
  static const greenSurface = Color(0xFF1D3428);
  static const traceGuide = Color(0xFF35402B);

  /// 앱 아이콘·시작 화면의 밤하늘 남색.
  static const night = Color(0xFF040C32);
}

abstract final class AppRadius {
  static const card = 20.0;
  static const cta = 18.0;
  static const control = 14.0;
  static const chip = 12.0;
  static const badge = 6.0;
  static const full = 999.0;
}

abstract final class AppSpace {
  /// 화면 좌우 여백.
  static const screen = 20.0;

  /// 카드 안쪽 여백.
  static const card = 20.0;

  /// 카드 사이 간격.
  static const gap = 12.0;
}

abstract final class AppSize {
  static const header = 56.0;
  static const cta = 56.0;
  static const secondaryCta = 52.0;
  static const input = 52.0;

  /// 취중 오터치를 막는 최소 터치 높이.
  static const touch = 44.0;
}

abstract final class AppText {
  static const _tabular = [FontFeature.tabularFigures()];

  static const logo = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.cream,
    letterSpacing: -0.4,
  );
  static const screenTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.cream,
    letterSpacing: -0.2,
  );
  static const headline = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w700,
    color: AppColors.cream,
    height: 1.3,
    letterSpacing: -0.3,
  );
  static const sectionTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.cream,
  );
  static const bodyStrong = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.cream,
  );
  static const body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );
  static const label = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.4,
  );
  static const caption = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.45,
  );
  static const captionMuted = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.5,
  );
  static const cta = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.obsidian,
  );
  static const badge = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    fontFeatures: _tabular,
  );

  /// 기상 마지노선 대형 시각.
  static const heroTime = TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w800,
    color: AppColors.cream,
    height: 1.1,
    letterSpacing: 1,
    fontFeatures: _tabular,
  );

  /// 고정폭 숫자(요금·시각). 초 단위로 바뀌어도 자간이 흔들리지 않는다.
  static TextStyle figure({
    double size = 17,
    Color color = AppColors.cream,
    FontWeight weight = FontWeight.w700,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: 0.3,
    fontFeatures: _tabular,
  );
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.cream,
    onPrimary: AppColors.obsidian,
    secondary: AppColors.coral,
    surface: AppColors.obsidian,
    onSurface: AppColors.cream,
    error: AppColors.coral,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'NotoSansKR',
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.obsidian,
    splashFactory: InkSparkle.splashFactory,
    textTheme: Typography.whiteMountainView.apply(
      fontFamily: 'NotoSansKR',
      bodyColor: AppColors.cream,
      displayColor: AppColors.cream,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.pill,
      contentTextStyle: TextStyle(
        fontFamily: 'NotoSansKR',
        color: AppColors.cream,
        fontSize: 14,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
      ),
    ),
  );
}
