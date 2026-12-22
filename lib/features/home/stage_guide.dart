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

  const KeyMilestone({
    required this.title,
    required this.week,
    required this.brief,
  });
}

enum MilestoneStatus { done, current, upcoming }

class StageGuide {
  StageGuide._();

  static const List<KeyMilestone> milestones = [
    KeyMilestone(title: '早孕胎心', week: 7, brief: 'B 超确认宫内妊娠与胎心胎芽'),
    KeyMilestone(title: 'NT 建档', week: 12, brief: '颈项透明层筛查与医院建档'),
    KeyMilestone(title: '唐筛/无创', week: 16, brief: '染色体风险筛查与中期评估'),
    KeyMilestone(title: '大排畸', week: 22, brief: '系统超声全面排查宝宝结构'),
    KeyMilestone(title: '糖耐筛查', week: 26, brief: '75g OGTT 妊娠期糖尿病筛查'),
    KeyMilestone(title: '胎心监护', week: 34, brief: '开始定期胎心监护与胎位复查'),
    KeyMilestone(title: '足月待产', week: 37, brief: '宝宝已足月，备齐待产包随时迎新'),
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

  /// Returns status for each milestone relative to [week].
  static MilestoneStatus statusFor(KeyMilestone m, int week) {
    if (week > m.week + 1) return MilestoneStatus.done;
    if (week >= m.week - 1 && week <= m.week + 1) {
      return MilestoneStatus.current;
    }
    return MilestoneStatus.upcoming;
  }

  /// Next upcoming or current milestone to highlight.
  static KeyMilestone? nextMilestone(int week) {
    for (final m in milestones) {
      if (week <= m.week + 1) return m;
    }
    return null;
  }

  /// One-line plain Chinese summary telling the user where they are and what's next.
  static String summaryLine(int week) {
    final next = nextMilestone(week);
    if (next == null) {
      return '你已走完所有孕期关键里程碑，随时安心迎接宝宝到来。';
    }
    final diff = next.week - week;
    if (diff <= 0) {
      return '当前正处于「${next.title}」关键节点（${next.brief}）。';
    }
    final passedCount =
        milestones.where((m) => statusFor(m, week) == MilestoneStatus.done).length;
    if (passedCount == 0) {
      return '距离第一个关键节点「${next.title}（孕${next.week}周）」还有约 $diff 周。';
    }
    return '已顺利通过前 $passedCount 个阶段节点，下一关键节点是约 $diff 周后的「${next.title}」。';
  }
}
