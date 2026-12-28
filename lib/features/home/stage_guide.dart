import '../../core/constants/pregnancy_data.dart';
import '../../core/models/models.dart';

class PregnancyStageInfo {
  final int index; // 0: 孕早期, 1: 孕中期, 2: 孕晚期, 3: 临产冲刺
  final String name;
  final String subtitle;
  final String weekRange;
  final String focusTip;

  const PregnancyStageInfo({
    required this.index,
    required this.name,
    required this.subtitle,
    required this.weekRange,
    required this.focusTip,
  });
}

class KeyMilestone {
  final String title;
  final int week;
  final String brief;
  final String id;

  const KeyMilestone({
    required this.title,
    required this.week,
    required this.brief,
    required this.id,
  });
}

enum MilestoneStatus { done, current, upcoming, unconfirmed }

class StageGuide {
  StageGuide._();

  /// 7 key milestones aligned with [PregnancyData.defaultCheckupTemplates].
  static const List<KeyMilestone> milestones = [
    KeyMilestone(
      title: '早孕胎心',
      week: 7,
      brief: 'B 超确认宫内妊娠与胎心胎芽',
      id: 'early',
    ),
    KeyMilestone(
      title: 'NT 建档',
      week: 12,
      brief: '颈项透明层筛查与医院建档',
      id: 'nt',
    ),
    KeyMilestone(
      title: '唐筛/无创',
      week: 16,
      brief: '染色体风险筛查与中期评估',
      id: 'screening',
    ),
    KeyMilestone(
      title: '大排畸',
      week: 24,
      brief: '四维系统超声全面排查宝宝结构',
      id: 'anatomy',
    ),
    KeyMilestone(
      title: '糖耐筛查',
      week: 25,
      brief: '75g OGTT 妊娠期糖尿病筛查',
      id: 'ogtt',
    ),
    KeyMilestone(
      title: '胎心监护',
      week: 32,
      brief: '开始定期胎心监护与胎位复查',
      id: 'monitor',
    ),
    KeyMilestone(
      title: '足月评估',
      week: 38,
      brief: '足月 B 超估重与待产评估，备齐待产包',
      id: 'term',
    ),
  ];

  static PregnancyStageInfo stageForWeek(int week) {
    if (week < 14) {
      return const PregnancyStageInfo(
        index: 0,
        name: '孕早期',
        subtitle: '胚胎发育与建档期',
        weekRange: '0–13 周',
        focusTip: '重点补充叶酸、注意休息，按时完成早孕 B 超与 12 周 NT 建档。',
      );
    }
    if (week < 28) {
      return const PregnancyStageInfo(
        index: 1,
        name: '孕中期',
        subtitle: '舒适黄金与排畸期',
        weekRange: '14–27 周',
        focusTip: '重点关注唐筛/无创、大排畸与糖耐筛查，适当补钙铁并记录体重曲线。',
      );
    }
    if (week < 36) {
      return const PregnancyStageInfo(
        index: 2,
        name: '孕晚期',
        subtitle: '胎动监测与准备期',
        weekRange: '28–35 周',
        focusTip: '每天规律数胎动，每 2 周产检一次，逐步把待产包备齐。',
      );
    }
    return const PregnancyStageInfo(
      index: 3,
      name: '临产冲刺',
      subtitle: '足月待产冲刺期',
      weekRange: '36–40+ 周',
      focusTip: '每周胎心监护，熟悉 5-1-1 宫缩规律，核对住院紧急联系卡。',
    );
  }

  /// Match a key milestone to the user's real [CheckupItem], if present.
  static CheckupItem? matchCheckup(
    KeyMilestone m,
    List<CheckupItem> checkups,
  ) {
    final tagged = checkups.where((c) => c.milestoneId == m.id).toList();
    if (tagged.isNotEmpty) return tagged.length == 1 ? tagged.single : null;

    // Older backups carry no template ID. Avoid guessing from a nearby week.
    final template = PregnancyData.defaultCheckupTemplates
        .where((t) => t['milestoneId'] == m.id).firstOrNull;
    if (template == null) return null;
    final legacy = checkups.where((v) => v.milestoneId == null &&
        v.weekNumber == template['week'] && v.title == template['title']).toList();
    return legacy.length == 1 ? legacy.single : null;
  }

  /// Real-time status linked with actual checkup completion state.
  static MilestoneStatus statusFor(
    KeyMilestone m,
    int week, {
    List<CheckupItem> checkups = const [],
  }) {
    final linked = matchCheckup(m, checkups);
    if (linked != null && linked.isCompleted) {
      return MilestoneStatus.done;
    }
    final targetWeek = linked?.weekNumber ?? m.week;
    // Older entries leave the focus queue without implying completion.
    if (week > targetWeek + 3) return MilestoneStatus.unconfirmed;
    if (week >= targetWeek - 2) {
      return MilestoneStatus.current;
    }
    return MilestoneStatus.upcoming;
  }

  /// Number of confirmed milestones.
  static int completedCount(
    int week, {
    List<CheckupItem> checkups = const [],
  }) {
    return milestones
        .where((m) => statusFor(m, week, checkups: checkups) == MilestoneStatus.done)
        .length;
  }

  /// Next uncompleted/upcoming milestone to focus on.
  static KeyMilestone? nextMilestone(
    int week, {
    List<CheckupItem> checkups = const [],
  }) {
    for (final m in milestones) {
      final status = statusFor(m, week, checkups: checkups);
      if (status == MilestoneStatus.current || status == MilestoneStatus.upcoming) {
        return m;
      }
    }
    return null;
  }

  /// True when [m] is within 2 weeks or currently due (so Home should surface the focus card).
  static bool isApproaching(
    KeyMilestone m,
    int week, {
    List<CheckupItem> checkups = const [],
  }) {
    return statusFor(m, week, checkups: checkups) == MilestoneStatus.current;
  }

  /// One-line plain Chinese summary linked with real checkup completion.
  static String summaryLine(
    int week, {
    List<CheckupItem> checkups = const [],
  }) {
    final next = nextMilestone(week, checkups: checkups);
    if (next == null) {
      return '暂无下一节点，请核对产检记录。';
    }
    final linked = matchCheckup(next, checkups);
    final targetWeek = linked?.weekNumber ?? next.week;
    final diff = targetWeek - week;
    if (diff < 0) {
      return '「${next.title}」已到检查窗口（${next.brief}），如已完成记得点击打卡。';
    }
    if (diff == 0) {
      return '本周正是「${next.title}」关键节点（${next.brief}）。';
    }
    final passedCount = completedCount(week, checkups: checkups);
    if (passedCount == 0) {
      return '距离下一关键节点「${next.title}（孕 $targetWeek 周）」还有约 $diff 周。';
    }
    return '已完成 $passedCount/${milestones.length} 站，下一关键节点是约 $diff 周后的「${next.title}」。';
  }
}
