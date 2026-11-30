import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import 'core/motion.dart';
import 'core/tokens.dart';
import 'features/check/check_home_screen.dart';
import 'features/check/intro_screen.dart';
import 'features/dashboard/main_dashboard_screen.dart';
import 'features/origin/origin_hub_selection_screen.dart';
import 'features/plan_b/missed_train_plan_b_screen.dart';
import 'features/shared/notification_reminder.dart';
import 'platform/native_bridge.dart';
import 'state/app_controller.dart';

class MakchagakApp extends StatefulWidget {
  const MakchagakApp({
    super.key,
    required this.controller,
    this.checkHome = false,
  });

  final AppController controller;

  /// 앱에서는 게임 체크 홈이 첫 화면이다. 웹의 /makchagak/은 체커가 따로 있어
  /// 막차 화면에서 시작한다.
  final bool checkHome;

  @override
  State<MakchagakApp> createState() => _MakchagakAppState();
}

class _MakchagakAppState extends State<MakchagakApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final native = widget.controller.native;
    native.setActionListener(_handleNativeAction);
    native.takeLaunchAction().then((action) {
      if (action != null && mounted) _handleNativeAction(action);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.native.setActionListener(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshAlarmPermission();
    }
  }

  /// 잠금화면 알림 버튼으로 들어온 경우 해당 화면 상태로 맞춘다.
  Future<void> _handleNativeAction(String action) async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    navigator.popUntil((route) => route.isFirst);
    if (widget.checkHome) {
      navigator.push(AppPageRoute<void>(builder: (_) => const HomeGate()));
    }
    switch (action) {
      case NativeAction.planB:
        widget.controller.reopenPlanB();
      case NativeAction.refreshLocation:
        final result = await widget.controller.refreshLocation();
        if (result == LocationRefreshResult.notFound && mounted) {
          navigator.push(
            AppPageRoute<void>(
              builder: (_) =>
                  const OriginHubSelectionScreen(locationMissed: true),
            ),
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      child: MaterialApp(
        title: '막차각',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        navigatorKey: _navigatorKey,
        builder: (context, child) => ColoredBox(
          color: AppColors.obsidian,
          child: Center(
            child: ConstrainedBox(
              // 넓은 브라우저에서도 휴대폰 폭으로 보여준다.
              constraints: const BoxConstraints(maxWidth: 480),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: child!,
              ),
            ),
          ),
        ),
        home: widget.checkHome
            ? _FirstRun(controller: widget.controller)
            : const HomeGate(),
      ),
    );
  }
}

/// 처음 한 번은 안내 화면, 그 뒤로는 게임 체크 홈.
class _FirstRun extends StatefulWidget {
  const _FirstRun({required this.controller});

  final AppController controller;

  @override
  State<_FirstRun> createState() => _FirstRunState();
}

class _FirstRunState extends State<_FirstRun> {
  late bool _seen = widget.controller.introSeen;

  @override
  Widget build(BuildContext context) {
    if (!_seen) {
      return IntroScreen(
        onStart: () {
          widget.controller.markIntroSeen();
          setState(() => _seen = true);
        },
      );
    }
    return CheckHomeScreen(
      openRoute: (context) =>
          pushScreen<void>(context, (_) => const HomeGate()),
    );
  }
}

/// 막차가 끊기면 플랜 B로 자동 전환하는 첫 화면.
class HomeGate extends StatelessWidget {
  const HomeGate({super.key});

  static Widget _gateTransition(Widget child, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        if (t >= 1) return child!;
        final moved = AppMotion.defaultSpatial.curve.transform(t);
        return Opacity(
          opacity: AppMotion.defaultEffects.curve.transform(t).clamp(0.0, 1.0),
          child: Transform.scale(
            scale:
                AppMotion.cardStartScale +
                (1 - AppMotion.cardStartScale) * moved,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return ValueListenableBuilder<DateTime>(
      valueListenable: controller.now,
      builder: (context, now, _) {
        final plan = controller.planAt(now);
        final showPlanB =
            plan != null &&
            plan.phaseAt(now) == PlanPhase.missed &&
            !controller.planBDismissed(plan);
        // 화면이 통째로 바뀌는 순간이라 갑자기 튀지 않게 이어준다.
        return NotificationReminder(
          child: AnimatedSwitcher(
            duration: AppMotion.durationOf(context, AppMotion.defaultSpatial),
            reverseDuration: AppMotion.durationOf(
              context,
              AppMotion.fastEffects,
            ),
            transitionBuilder: _gateTransition,
            child: showPlanB
                ? MissedTrainPlanBScreen(
                    key: const ValueKey('plan-b'),
                    plan: plan,
                    now: now,
                  )
                : MainDashboardScreen(
                    key: const ValueKey('dashboard'),
                    plan: plan,
                    now: now,
                  ),
          ),
        );
      },
    );
  }
}
