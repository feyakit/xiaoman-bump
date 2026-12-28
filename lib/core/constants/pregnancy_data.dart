class WeekMilestone {
  final int week;
  final String emoji;
  final String sizeName;
  final String lengthText;
  final String weightText;
  final String babyNote;
  final String dadTip;

  const WeekMilestone({
    required this.week,
    required this.emoji,
    required this.sizeName,
    required this.lengthText,
    required this.weightText,
    required this.babyNote,
    required this.dadTip,
  });
}

class PregnancyData {
  PregnancyData._();

  static WeekMilestone milestoneForWeek(int week) {
    final clamped = week.clamp(4, 40);
    return _milestones.lastWhere(
      (m) => m.week <= clamped,
      orElse: () => _milestones.first,
    );
  }

  static const List<WeekMilestone> _milestones = [
    WeekMilestone(
      week: 4,
      emoji: '🌱',
      sizeName: '罂粟籽',
      lengthText: '约 0.2 cm',
      weightText: '< 1 g',
      babyNote: '小生命刚刚安家，正在悄悄扎根发芽。',
      dadTip: '记得提醒准妈妈每天按时补充叶酸，多休息。',
    ),
    WeekMilestone(
      week: 6,
      emoji: '🫘',
      sizeName: '小扁豆',
      lengthText: '约 0.6 cm',
      weightText: '< 1 g',
      babyNote: '小小心脏已经开始规律跳动啦！',
      dadTip: '早孕反应可能开始出现，家里常备苏打饼干和温水。',
    ),
    WeekMilestone(
      week: 8,
      emoji: '🫐',
      sizeName: '一颗蓝莓',
      lengthText: '约 1.6 cm',
      weightText: '约 1 g',
      babyNote: '小手和小脚的轮廓正在长出来。',
      dadTip: '主动包揽油烟重的家务，减少气味对她的刺激。',
    ),
    WeekMilestone(
      week: 10,
      emoji: '🍓',
      sizeName: '一颗草莓',
      lengthText: '约 3.1 cm',
      weightText: '约 4 g',
      babyNote: '重要器官已基本成型，正式进入胎儿期。',
      dadTip: '可以提前帮她预约下周的 NT 检查和医院建档。',
    ),
    WeekMilestone(
      week: 12,
      emoji: '🍋',
      sizeName: '一颗青柠',
      lengthText: '约 5.4 cm',
      weightText: '约 14 g',
      babyNote: '胎盘开始接管营养供给，孕早期快通关啦！',
      dadTip: '陪她一起去做 NT 检查，第一次清晰看到小家伙动起来。',
    ),
    WeekMilestone(
      week: 14,
      emoji: '🍑',
      sizeName: '一颗水蜜桃',
      lengthText: '约 8.7 cm',
      weightText: '约 43 g',
      babyNote: '宝宝开始会做皱眉、吸吮手指的小表情了。',
      dadTip: '进入相对舒适的孕中期，周末可以安排轻松的散步。',
    ),
    WeekMilestone(
      week: 16,
      emoji: '🥑',
      sizeName: '一个牛油果',
      lengthText: '约 11.6 cm',
      weightText: '约 100 g',
      babyNote: '骨骼逐渐变硬，很快就能感受到初次胎动。',
      dadTip: '提醒她注意补钙，也可以准备一个孕妇枕改善睡眠。',
    ),
    WeekMilestone(
      week: 18,
      emoji: '🫑',
      sizeName: '一个彩椒',
      lengthText: '约 14.2 cm',
      weightText: '约 190 g',
      babyNote: '宝宝能听到妈妈的心跳和外界隐约的声音了。',
      dadTip: '晚上可以贴近肚子轻声和宝宝说说话，熟悉爸爸的声音。',
    ),
    WeekMilestone(
      week: 20,
      emoji: '🍌',
      sizeName: '一根香蕉',
      lengthText: '约 25.6 cm',
      weightText: '约 300 g',
      babyNote: '孕期已经过半！宝宝正在练习吞咽羊水。',
      dadTip: '大排畸检查临近，提前帮她确认预约时间和注意事项。',
    ),
    WeekMilestone(
      week: 22,
      emoji: '🥭',
      sizeName: '一个大芒果',
      lengthText: '约 27.8 cm',
      weightText: '约 430 g',
      babyNote: '眉毛和眼睑清晰可见，胎动越来越有力量。',
      dadTip: '睡前帮准妈妈轻轻按摩小腿和腰部，缓解疲劳。',
    ),
    WeekMilestone(
      week: 24,
      emoji: '🌽',
      sizeName: '一根甜玉米',
      lengthText: '约 30.0 cm',
      weightText: '约 600 g',
      babyNote: '听力发育迅速，对熟悉的声音会有明显回应。',
      dadTip: '糖耐检查（OGTT）快到了，记得带点小零食陪她做完检查后吃。',
    ),
    WeekMilestone(
      week: 26,
      emoji: '🥬',
      sizeName: '一颗生菜',
      lengthText: '约 35.6 cm',
      weightText: '约 760 g',
      babyNote: '宝宝开始尝试睁开眼睛，肺部正在发育。',
      dadTip: '帮她一起留意每天的胎动规律，养成固定时间数胎动的习惯。',
    ),
    WeekMilestone(
      week: 28,
      emoji: '🍆',
      sizeName: '一根大茄子',
      lengthText: '约 37.6 cm',
      weightText: '约 1.0 kg',
      babyNote: '正式进入孕晚期！宝宝有了自己的睡眠周期。',
      dadTip: '可以开始对照待产包清单，慢慢添置母婴用品了。',
    ),
    WeekMilestone(
      week: 30,
      emoji: '🥥',
      sizeName: '一个椰子',
      lengthText: '约 39.9 cm',
      weightText: '约 1.3 kg',
      babyNote: '大脑沟回快速发育，皮下脂肪越长越厚实。',
      dadTip: '准妈妈夜间可能容易腿抽筋或尿频，多体谅和照顾她的情绪。',
    ),
    WeekMilestone(
      week: 32,
      emoji: '🍍',
      sizeName: '一个大菠萝',
      lengthText: '约 42.4 cm',
      weightText: '约 1.7 kg',
      babyNote: '宝宝大多已经转为头朝下的姿势，准备迎接见面。',
      dadTip: '熟悉一下去医院的最佳路线和急诊入口位置。',
    ),
    WeekMilestone(
      week: 34,
      emoji: '🍈',
      sizeName: '一个哈密瓜',
      lengthText: '约 45.0 cm',
      weightText: '约 2.1 kg',
      babyNote: '肺部和中枢神经日趋成熟，小脸蛋越来越圆润。',
      dadTip: '把待产包里的入院证件集中放在一个透明文件袋里。',
    ),
    WeekMilestone(
      week: 36,
      emoji: '🥬',
      sizeName: '一颗大白菜',
      lengthText: '约 47.4 cm',
      weightText: '约 2.6 kg',
      babyNote: '每周一次产检和胎心监护，宝宝随时准备足月啦！',
      dadTip: '检查待产包是否打包完毕，手机保持畅通。',
    ),
    WeekMilestone(
      week: 37,
      emoji: '🍉',
      sizeName: '一个小西瓜',
      lengthText: '约 48.6 cm',
      weightText: '约 2.9 kg',
      babyNote: '恭喜足月！宝宝随时可以平安降生。',
      dadTip: '熟悉宫缩 5-1-1 规律和破水/见红时的入院流程。',
    ),
    WeekMilestone(
      week: 39,
      emoji: '🎃',
      sizeName: '一个小南瓜',
      lengthText: '约 50.7 cm',
      weightText: '约 3.3 kg',
      babyNote: '静静等待发动的信号，放松心情迎接新成员。',
      dadTip: '给准妈妈最大的安抚和信心，你们马上就要见面啦！',
    ),
    WeekMilestone(
      week: 40,
      emoji: '👶',
      sizeName: '足月小天使',
      lengthText: '约 51.2 cm',
      weightText: '约 3.4 kg',
      babyNote: '预产期到啦！祝顺顺利利，母婴平安。',
      dadTip: '深呼吸，带上待产包和相机，准备迎接人生新阶段！',
    ),
  ];

  static const List<Map<String, dynamic>> defaultCheckupTemplates = [
    {
      'week': 7,
      'milestoneId': 'early',
      'title': '早孕 B 超确认胎心胎芽',
      'desc': '确认宫内妊娠、胎芽及胎心搏动（正常胎心 110~160 次/分）',
      'prep': '需适度憋尿（腹部 B 超）',
    },
    {
      'week': 12,
      'milestoneId': 'nt',
      'title': 'NT 检查 & 医院建档',
      'desc': '颈项透明层筛查（正常参考 < 2.5mm）+ 建档血尿常规、肝肾功能、传染病筛查',
      'prep': '需空腹 8~12 小时 · 提前预约 NT',
    },
    {
      'week': 16,
      'milestoneId': 'screening',
      'title': '唐筛 / 无创 DNA (NIPT)',
      'desc': '21/18/13 三体染色体风险筛查，同时测血压、体重与胎心',
      'prep': '唐筛建议空腹 · 无创无需空腹',
    },
    {
      'week': 20,
      'title': '中期常规产检',
      'desc': '宫高、腹围、胎心率监测（110~160 bpm）、血常规与尿常规',
      'prep': '无需空腹 · 穿宽松分体衣',
    },
    {
      'week': 24,
      'milestoneId': 'anatomy',
      'title': '大排畸四维 B 超',
      'desc': '系统排查胎儿颅脑、心脏、脊柱、四肢及羊水（AFV 30~80mm）',
      'prep': '提前 2~4 周预约 · 带块巧克力促胎动',
    },
    {
      'week': 25,
      'milestoneId': 'ogtt',
      'title': '糖耐量筛查 (OGTT)',
      'desc': '75g 葡萄糖耐量试验（标准：空腹 <5.1、1h <10.0、2h <8.5 mmol/L）',
      'prep': '严格空腹 8~12 小时 · 带水杯与零食',
    },
    {
      'week': 28,
      'title': '孕晚期评估 & 常规产检',
      'desc': '排查妊娠期贫血与高血压（<140/90 mmHg），开始规律数胎动',
      'prep': '部分医院复查血常规无需空腹',
    },
    {
      'week': 30,
      'title': '小排畸 B 超',
      'desc': '评估胎儿生长曲线（BPD/HC/AC/FL）、胎位、胎盘位置与羊水指数',
      'prep': '无需空腹 · 提前确认 B 超预约',
    },
    {
      'week': 32,
      'milestoneId': 'monitor',
      'title': '常规产检 + 胎心监护评估',
      'desc': '关注胎位变化、下肢水肿、血压尿蛋白，必要时开始胎心监护 (NST)',
      'prep': '吃饱后再做胎心监护更易过关',
    },
    {
      'week': 36,
      'title': 'GBS 筛查 & 每周胎心监护',
      'desc': 'B 族链球菌分泌物筛查、骨盆与分娩方式初步评估，此后每周产检',
      'prep': '带好过往全部产检报告',
    },
    {
      'week': 38,
      'milestoneId': 'term',
      'title': '足月评估 + B 超估重 + 胎监',
      'desc': 'B 超评估胎儿估重（EFW）、胎盘成熟度、脐带绕颈与羊水指数 (AFI 80~250mm)',
      'prep': '吃饱再做胎监 · 准备好待产包',
    },
    {
      'week': 40,
      'title': '预产期综合评估',
      'desc': '监测胎心监护与宫颈成熟度，遵产科医生指导决定待产或催产方案',
      'prep': '随时关注破水/见红/5-1-1 规律宫缩',
    },
  ];

  static const List<Map<String, dynamic>> defaultChecklistTemplates = [
    // 入院证件
    {'category': 'docs', 'title': '夫妻双方身份证 & 结婚证', 'qty': 1},
    {'category': 'docs', 'title': '医保卡 / 电子医保凭证', 'qty': 1},
    {'category': 'docs', 'title': '母子健康手册 & 全部产检报告', 'qty': 1},
    {'category': 'docs', 'title': '银行卡 & 少量现金', 'qty': 1},
    // 妈妈用品
    {'category': 'mom', 'title': '前开扣哺乳睡衣', 'qty': 2},
    {'category': 'mom', 'title': '产妇卫生巾 / 安心裤', 'qty': 2},
    {'category': 'mom', 'title': '一次性产褥垫 (60×90cm)', 'qty': 2},
    {'category': 'mom', 'title': '一次性内裤', 'qty': 2},
    {'category': 'mom', 'title': '吸管杯 / 保温杯', 'qty': 1},
    {'category': 'mom', 'title': '防滑包跟月子鞋 & 棉袜', 'qty': 1},
    {'category': 'mom', 'title': '洗漱护肤用品 & 软毛牙刷', 'qty': 1},
    {'category': 'mom', 'title': '乳头霜 & 防溢乳垫', 'qty': 1},
    // 宝宝用品
    {'category': 'baby', 'title': 'NB 码新生儿纸尿裤', 'qty': 1},
    {'category': 'baby', 'title': '52 码纯棉和尚服 / 连体衣', 'qty': 3},
    {'category': 'baby', 'title': '纯棉抱被 / 包巾', 'qty': 2},
    {'category': 'baby', 'title': '婴儿棉柔巾 & 湿巾', 'qty': 2},
    {'category': 'baby', 'title': '新生儿奶瓶 & 小罐一段奶粉(备用)', 'qty': 1},
    {'category': 'baby', 'title': '护臀膏 & 抚触油', 'qty': 1},
    // 爸爸必备
    {'category': 'dad', 'title': '手机长充电线 & 充电宝', 'qty': 1},
    {'category': 'dad', 'title': '陪产换洗衣物 & 拖鞋', 'qty': 1},
    {'category': 'dad', 'title': '巧克力 / 能量饮料(产房补充体力)', 'qty': 1},
  ];
}
