import '../../core/services/timing.dart';
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/models/models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';

class KickCounterScreen extends ConsumerStatefulWidget {
  const KickCounterScreen({super.key});

  @override
  ConsumerState<KickCounterScreen> createState() => _KickCounterScreenState();
}

class _KickCounterScreenState extends ConsumerState<KickCounterScreen>
    with WidgetsBindingObserver {
  static const int _sessionDurationSec = 3600;
  bool saving = false;

  Timer? _timer;
  DateTime? _startTime;
  DateTime? _segmentStart;
  int _accumulatedActiveSec = 0;
  int _remainingSec = _sessionDurationSec;
  bool _isRunning = false;
  final List<DateTime> _taps = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isRunning) {
      _syncRemaining();
    }
  }

  void _syncRemaining() {
    if (_segmentStart == null) return;
    final elapsed = _accumulatedActiveSec +
        DateTime.now().difference(_segmentStart!).inSeconds;
    final nextRemaining =
        (_sessionDurationSec - elapsed).clamp(0, _sessionDurationSec);
    if (nextRemaining <= 0) {
      _timer?.cancel();
      _finishAndSave();
    } else if (mounted) {
      setState(() => _remainingSec = nextRemaining);
    }
  }

  int get _effectiveCount => effectiveKicks(_taps);

  void _recordTap() {
    if (saving) return;
    HapticFeedback.mediumImpact();
    final now = DateTime.now();
    setState(() {
      if (_startTime == null) {
        _startTime = now;
        _segmentStart = now;
        _accumulatedActiveSec = 0;
        _isRunning = true;
        _startTimer();
      } else if (!_isRunning) {
        _segmentStart = now;
        _isRunning = true;
        _startTimer();
      }
      _taps.add(now);
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer =
        Timer.periodic(const Duration(seconds: 1), (_) => _syncRemaining());
  }

  void _togglePause() {
    if (_startTime == null) return;
    setState(() {
      if (_isRunning) {
        if (_segmentStart != null) {
          _accumulatedActiveSec +=
              DateTime.now().difference(_segmentStart!).inSeconds;
          _segmentStart = null;
        }
        _isRunning = false;
        _timer?.cancel();
      } else {
        _segmentStart = DateTime.now();
        _isRunning = true;
        _startTimer();
      }
    });
  }

  Future<void> _finishAndSave() async {
    if (saving) return;
    _timer?.cancel();
    if (_startTime == null || _taps.isEmpty) {
      _reset();
      return;
    }
    final session = KickSession(
      id: const Uuid().v4(),
      startTime: _startTime!,
      endTime: DateTime.now(),
      effectiveCount: _effectiveCount,
      totalTaps: _taps.length,
      tapTimestamps: List.from(_taps),
    );
    saving = true;
    try {
      await ref.read(bumpAppProvider.notifier).addKickSession(session);
    } catch (_) {
      if (mounted) _reset();
      return;
    } finally {
      saving = false;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已保存：本次有效胎动 ${session.effectiveCount} 次')),
      );
    }
    if (mounted) _reset();
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _startTime = null;
      _segmentStart = null;
      _accumulatedActiveSec = 0;
      _remainingSec = _sessionDurationSec;
      _isRunning = false;
      _taps.clear();
    });
  }

  String _formatCountdown(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(bumpAppProvider).kickSessions;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('数胎动'),
        actions: [
          if (_startTime != null)
            TextButton(onPressed: _reset, child: const Text('重置')),
        ],
      ),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Column(
              children: [
                GlassCard(
                  padding:
                      const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                  radius: 26,
                  child: Column(
                    children: [
                      Text(
                        _startTime == null
                            ? '轻触圆环，开始 1 小时计时'
                            : '剩余时间  ${_formatCountdown(_remainingSec)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: context.inkSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 22),
                      SpringTap(
                          onTap: _recordTap,
                          scaleDown: 0.94,
                          child: Semantics(
                              button: true,
                              label: '记录胎动，当前 $_effectiveCount 次',
                              child: SizedBox.square(
                                  dimension: 183,
                                  child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Positioned.fill(
                                            child: CircularProgressIndicator(
                                                value: _remainingSec /
                                                    _sessionDurationSec,
                                                strokeWidth: 5,
                                                strokeCap: StrokeCap.round,
                                                backgroundColor:
                                                    context.inkChip,
                                                color: context.inkPillBg)),
                                        TweenAnimationBuilder<double>(
                                            key: ValueKey(_taps.length),
                                            tween: Tween(begin: .78, end: 1),
                                            duration: motion(context, 480),
                                            curve: Curves.easeOutBack,
                                            builder: (_, v, c) =>
                                                Transform.scale(
                                                    scale: v, child: c),
                                            child: Container(
                                                width: 160,
                                                height: 160,
                                                decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: context.inkChip),
                                                child: FittedBox(fit: BoxFit.scaleDown, child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Icon(
                                                          Icons
                                                              .touch_app_rounded,
                                                          color: context.inkPillBg),
                                                      Text('$_effectiveCount',
                                                          style: AppType.serif(
                                                              48,
                                                              color: context.inkPrimary,
                                                              tabular: true)),
                                                      Text('轻触记录胎动',
                                                          style: TextStyle(
                                                              color: context.inkBody,
                                                              fontSize: 13))
                                                    ]))))
                                      ])))),
                      const SizedBox(height: 16),
                      Text(
                        '总点击 ${_taps.length} 次 · 5 分钟内连续胎动自动合并计 1 次',
                        style: TextStyle(
                            fontSize: 11.5, color: context.inkSecondary),
                      ),
                      if (_startTime != null) ...[
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _togglePause,
                                child: Text(_isRunning ? '暂停' : '继续'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: _finishAndSave,
                                child: const Text('结束并保存'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: '历史胎动记录'),
                const SizedBox(height: 8),
                if (sessions.isEmpty)
                  GlassCard(
                    child: Text(
                      '还没有胎动记录。计数方式请遵循医生指导，如有异常请及时联系产科。',
                      style: TextStyle(
                          fontSize: 12.5,
                          color: context.inkSecondary,
                          height: 1.55),
                    ),
                  )
                else
                  GlassCard(
                    padding:
                        const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                    child: Column(
                      children: [
                        for (int i = 0; i < sessions.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: sessions[i].effectiveCount >= 3
                                        ? context.inkChip
                                        : context.inkPeachSoft,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${sessions[i].effectiveCount}次',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: sessions[i].effectiveCount >= 3
                                          ? context.inkSuccess
                                          : context.inkDanger,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        DateFormat('MM.dd HH:mm')
                                            .format(sessions[i].startTime),
                                        style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '总点击 ${sessions[i].totalTaps} 次 · 用时 ${sessions[i].endTime.difference(sessions[i].startTime).inMinutes} 分钟',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: context.inkSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(CupertinoIcons.trash,
                                      size: 17),
                                  color: context.inkMuted,
                                  onPressed: () => ref
                                      .read(bumpAppProvider.notifier)
                                      .deleteKickSession(sessions[i].id),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
