import 'features/settings/privacy.dart';
import 'features/medicine/medicine_screen.dart';
import 'features/medicine/reminders.dart';
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/services/app_state.dart';
import 'core/services/app_update_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/liquid_glass.dart';
import 'core/widgets/motion_widgets.dart';
import 'core/widgets/update_dialog.dart';
import 'features/ai_assistant/ai_assistant_screen.dart';
import 'features/checklist/checklist_and_diary_screen.dart';
import 'features/checkups/checkup_detail_screen.dart';
import 'features/checkups/checkups_screen.dart';
import 'features/contraction_timer/contraction_timer_screen.dart';
import 'features/emergency/emergency_card_screen.dart';
import 'features/food_guide/food_guide_screen.dart';
import 'features/health_metrics/health_metrics_screen.dart';
import 'features/home/home_screen.dart';
import 'features/kick_counter/kick_counter_screen.dart';
import 'features/memory_book/memory_book_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/tools/tools_hub_screen.dart';

CustomTransitionPage<void> _smoothPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, .05),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class XiaoManApp extends ConsumerStatefulWidget {
  const XiaoManApp({super.key});

  @override
  ConsumerState<XiaoManApp> createState() => _XiaoManAppState();
}

class _XiaoManAppState extends ConsumerState<XiaoManApp> {
  GoRouter? _router;
  late final AppLifecycleListener lifecycle;
  Timer? midnight;
  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: _refresh);
    Reminders.open.addListener(_openMedicine);
    _refresh();
  }

  void _openMedicine() {
    final router = _router;
    if (!mounted ||
        router == null ||
        !ref.read(bumpAppProvider).config.isInitialized) {
      return;
    }
    if (Reminders.action?.payload == 'visit') {
      Reminders.action = null;
      router.go('/checkups');
      return;
    }
    if (router.routeInformationProvider.value.uri.path != '/medicine') {
      router.push('/medicine');
    }
  }

  void _refresh() {
    midnight?.cancel();
    final now = DateTime.now();
    midnight = Timer(
        DateTime(now.year, now.month, now.day + 1).difference(now), _refresh);
    ref.read(bumpAppProvider.notifier).refreshDay();
    final snapshot = ref.read(bumpAppProvider);
    if (snapshot.loaded) {
      unawaited(ref.read(bumpAppProvider.notifier).resumeFamily());
      unawaited(ref.read(bumpAppProvider.notifier).scheduleVisits());
    }
    if (snapshot.loaded && snapshot.medicine.plans.isNotEmpty) {
      Reminders.sync(snapshot.medicine);
    }
  }

  GoRouter _ensureRouter(bool isInitialized) {
    return _router ??= GoRouter(
      redirect: (_, state) {
        if (!ref.read(bumpAppProvider).config.isInitialized &&
            state.uri.path != '/onboarding') {
          return '/onboarding';
        }
        if (state.uri.scheme == 'xiaomantide') {
          return const ['/medicine', '/tools/kicks', '/checkups']
                  .contains(state.uri.path)
              ? state.uri.path
              : '/home';
        }
        return null;
      },
      initialLocation: isInitialized ? '/home' : '/onboarding',
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (_, __) => const OnboardingScreen(),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return _MainScaffold(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/home',
                  builder: (_, __) => const HomeScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tools',
                  builder: (_, __) => const ToolsHubScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/checkups',
                  builder: (_, __) => const CheckupsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (_, __) => const ProfileScreen(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/checklist-detail',
          pageBuilder: (_, state) => _smoothPage(
            state,
            ChecklistAndDiaryScreen(
              initialTab:
                  int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0,
            ),
          ),
        ),
        GoRoute(
          path: '/tools/kicks',
          pageBuilder: (_, state) =>
              _smoothPage(state, const KickCounterScreen()),
        ),
        GoRoute(
          path: '/tools/contractions',
          pageBuilder: (_, state) =>
              _smoothPage(state, const ContractionTimerScreen()),
        ),
        GoRoute(
          path: '/tools/metrics',
          pageBuilder: (_, state) => _smoothPage(state,
              HealthMetricsScreen(add: state.uri.queryParameters['add'])),
        ),
        GoRoute(
          path: '/checkups/:id',
          pageBuilder: (_, state) => _smoothPage(
            state,
            CheckupDetailScreen(
              checkupId: state.pathParameters['id']!,
            ),
          ),
        ),
        GoRoute(
          path: '/ai-assistant',
          pageBuilder: (_, state) =>
              _smoothPage(state, const AiAssistantScreen()),
        ),
        GoRoute(
            path: '/medicine',
            pageBuilder: (_, state) =>
                _smoothPage(state, const MedicineScreen())),
        GoRoute(
          path: '/food-guide',
          pageBuilder: (_, state) =>
              _smoothPage(state, const FoodGuideScreen()),
        ),
        GoRoute(
          path: '/emergency-card',
          pageBuilder: (_, state) =>
              _smoothPage(state, const EmergencyCardScreen()),
        ),
        GoRoute(
          path: '/memory-book',
          pageBuilder: (_, state) =>
              _smoothPage(state, const MemoryBookScreen()),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (_, state) => _smoothPage(state, const SettingsScreen()),
        ),
      ],
    );
  }

  @override
  void dispose() {
    Reminders.open.removeListener(_openMedicine);
    midnight?.cancel();
    lifecycle.dispose();
    _router?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(bumpAppProvider.select((s) => s.loaded));
    final isInitialized =
        ref.watch(bumpAppProvider.select((s) => s.config.isInitialized));
    final darkMode =
        ref.watch(bumpAppProvider.select((s) => s.config.darkMode));

    final failed = ref.watch(bumpAppProvider.select((s) => s.saveFailed));
    if (ref.watch(bumpAppProvider.select((s) => s.loadFailed))) {
      return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: Scaffold(
              body: SafeArea(
                  child: Center(
                      child: Padding(
                          padding: const EdgeInsets.all(32),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.lock_outline_rounded, size: 42),
                            const SizedBox(height: 20),
                            const Text('暂时无法读取档案',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 21)),
                            const SizedBox(height: 10),
                            const Text(
                                '原记录已保留。请先解锁设备并检查剩余空间，再重新载入。恢复上一版会退回最近一次保存前的状态。'),
                            const SizedBox(height: 20),
                            FilledButton(
                                onPressed: () =>
                                    ref.read(bumpAppProvider.notifier).load(),
                                child: const Text('重新载入')),
                            TextButton(
                                onPressed: () => ref
                                    .read(bumpAppProvider.notifier)
                                    .load(previous: true),
                                child: const Text('尝试恢复上一版')),
                          ]))))));
    }
    if (!loaded) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final first = _router == null;
    final router = _ensureRouter(isInitialized);
    if (first && isInitialized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Reminders.sync(ref.read(bumpAppProvider).medicine);
          ref.read(bumpAppProvider.notifier).scheduleVisits();
        }
      });
    }

    final prefs = ref.watch(bumpAppProvider.select((s) => s.personal));
    ThemeData apply(ThemeData theme) {
      final index = prefs['accent'];
      if (index != 1 && index != 2) return theme;
      final color =
          index == 1 ? const Color(0xff485ca6) : const Color(0xffa04b38);
      return theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: color),
          filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                  backgroundColor: color, foregroundColor: Colors.white)));
    }

    return MaterialApp.router(
      title: '小满孕记',
      locale: const Locale('zh', 'CN'),
      debugShowCheckedModeBanner: false,
      theme: apply(AppTheme.light()),
      darkTheme: apply(AppTheme.dark()),
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final clamped = media.textScaler
            .scale(1.0)
            .clamp(prefs["large"] == true ? 1.13 : 0.85, 1.25);
        return MediaQuery(
          data: media.copyWith(
              disableAnimations:
                  media.disableAnimations || prefs['quiet'] == true,
              textScaler: TextScaler.linear(clamped)),
          child: Column(children: [
            if (failed)
              Material(
                  color: AppColors.alertSoft,
                  child: SafeArea(
                      bottom: false,
                      child: Row(children: [
                        const Expanded(
                            child: Text('  未保存，请检查存储空间',
                                style:
                                    TextStyle(color: AppColors.textPrimary))),
                        TextButton(
                            onPressed: () async {
                              try {
                                await ref
                                    .read(bumpAppProvider.notifier)
                                    .retrySave();
                              } catch (_) {}
                            },
                            child: const Text('重试',
                                style: TextStyle(color: AppColors.alertRed)))
                      ]))),
            Expanded(
                child: PrivacyGate(
                    enabled: prefs['lock'] == true,
                    child: child ?? const SizedBox.shrink()))
          ]),
        );
      },
      routerConfig: router,
    );
  }
}

class _MainScaffold extends StatefulWidget {
  final StatefulNavigationShell navigationShell;
  const _MainScaffold({required this.navigationShell});

  @override
  State<_MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<_MainScaffold> {
  static const _tabs = [
    (CupertinoIcons.sun_max, CupertinoIcons.sun_max_fill, '孕期'),
    (CupertinoIcons.waveform_path_ecg, CupertinoIcons.waveform_path_ecg, '记录'),
    (CupertinoIcons.calendar, CupertinoIcons.calendar_today, '产检'),
    (CupertinoIcons.person, CupertinoIcons.person_fill, '我的'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkUpdateSilently();
    });
  }

  Future<void> _checkUpdateSilently() async {
    if (!AppUpdateService.shouldRunAutoCheck) return;
    try {
      final info = await AppUpdateService.checkForUpdate();
      if (!mounted || !info.hasUpdate) return;
      await showAppUpdateDialog(context, info);
    } catch (_) {
      // Silent startup check: ignore network/API errors
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    final index = navigationShell.currentIndex;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final isDark = context.isDarkMode;

    final slotIndex = index < 2 ? index : index + 1;
    final lensAlignX = -1.0 + (slotIndex * 0.5);

    return Scaffold(
      extendBody: true,
      body: LiquidAuroraBackdrop(child: navigationShell),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              narrow ? 12 : 18, 0, narrow ? 12 : 18, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: LiquidGlassSurface(
                radius: 36,
                blur: 28,
                material: LiquidGlassMaterial.clear,
                shadows: [
                  BoxShadow(
                    color: (isDark ? Colors.black : AppColors.warmShadow)
                        .withAlpha(isDark ? 105 : 40),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
                child: SizedBox(
                  height: 70,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 6),
                    child: Stack(
                      children: [
                        // Sliding translucent Liquid Glass droplet lens
                        Positioned.fill(
                          child: AnimatedAlign(
                            duration: motion(context, 320),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment(lensAlignX, 0),
                            child: FractionallySizedBox(
                              widthFactor: 0.2,
                              heightFactor: 1,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: LiquidGlassSurface(
                                  radius: 26,
                                  blur: 10,
                                  enableBlur: false,
                                  material: LiquidGlassMaterial.clear,
                                  tintColor: isDark
                                      ? const Color(0xFF43C5B6)
                                      : Colors.white,
                                  shadows: [
                                    BoxShadow(
                                      color: (isDark
                                              ? Colors.black
                                              : const Color(0xFF0B6E68))
                                          .withAlpha(isDark ? 55 : 26),
                                      blurRadius: 12,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (int i = 0; i < 5; i++)
                              if (i == 2)
                                Expanded(
                                  child: Center(
                                    child: Semantics(
                                      button: true,
                                      label: 'AI 孕期助手',
                                      child: SpringTap(
                                        onTap: () =>
                                            context.push('/ai-assistant'),
                                        child: LiquidGlassSurface(
                                          radius: 999,
                                          blur: 14,
                                          material: LiquidGlassMaterial.tinted,
                                          tintColor: const Color(0xFF0E7C73),
                                          shadows: [
                                            BoxShadow(
                                              color: const Color(0xFF0E7C73)
                                                  .withAlpha(isDark ? 105 : 85),
                                              offset: const Offset(0, 5),
                                              blurRadius: 16,
                                            ),
                                          ],
                                          child: SizedBox(
                                            height: narrow ? 46 : 50,
                                            width: narrow ? 46 : 50,
                                            child: const Icon(
                                              CupertinoIcons.sparkles,
                                              color: Colors.white,
                                              size: 22,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Expanded(child: _tab(i < 2 ? i : i - 1, index)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int i, int index) {
    final active = i == index;
    final (icon, selected, label) = _tabs[i];
    final color = active ? context.inkPillBg : context.inkSecondary;

    return Semantics(
      selected: active,
      button: true,
      child: SpringTap(
        onTap: () => widget.navigationShell.goBranch(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: motion(context, 240),
              scale: active ? 1.1 : 1,
              curve: Curves.easeOutBack,
              child: Icon(active ? selected : icon, size: 20, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: color,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
