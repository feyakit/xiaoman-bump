String clockText(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
int dayDiff(DateTime a, DateTime b) => DateTime.utc(a.year, a.month, a.day)
    .difference(DateTime.utc(b.year, b.month, b.day))
    .inDays;

class Medicine {
  final String id, name, dose, note;
  final List<int> times, days;
  final DateTime start;
  final DateTime? end, expiry;
  final bool enabled, followUp;
  final int? stock;
  final int low, interval;
  final String unit;
  final List<String> photos;
  final String leaflet;
  final int perDose, cycleOn, cycleOff;
  bool get archived => end != null && dayDiff(DateTime.now(), end!) > 0;
  DateTime? runsOut(PillBox box, DateTime now) {
    if (stock == null || !enabled) return null;
    int left = stock! ~/ perDose;
    if (left == 0) return dayOf(now);
    for (int i = 0; i < 730; i++) {
      final date = DateTime(now.year, now.month, now.day + i);
      if (!activeOn(date)) continue;
      for (final minute in times) {
        final time = DateTime(
            date.year, date.month, date.day, minute ~/ 60, minute % 60);
        final log = box.logs[Dose.keyFor(id, time)];
        if (log != null && log.status != DoseState.delayed) continue;
        if (--left == 0) {
          if (log?.later != null && dayDiff(log!.later!, date) > 0) {
            return dayOf(log.later!);
          }
          return date;
        }
      }
    }
    return null;
  }

  const Medicine(
      {required this.id,
      required this.name,
      required this.dose,
      required this.times,
      required this.start,
      this.note = '',
      this.days = const [1, 2, 3, 4, 5, 6, 7],
      this.interval = 1,
      this.unit = '次',
      this.photos = const [],
      this.leaflet = '',
      this.perDose = 1,
      this.cycleOn = 1,
      this.cycleOff = 0,
      this.end,
      this.expiry,
      this.enabled = true,
      this.followUp = false,
      this.stock,
      this.low = 3});
  bool get lowStock => stock != null && (stock! <= low || stock! < perDose);
  bool activeOn(DateTime day) =>
      enabled &&
      dayDiff(day, start) >= 0 &&
      (end == null || dayDiff(day, end!) <= 0) &&
      days.contains(day.weekday) &&
      dayDiff(day, start) % (cycleOn + cycleOff) < cycleOn &&
      dayDiff(day, start) % interval == 0;
  Medicine change({bool? enabled, int? stock}) => Medicine.fromJson({
        ...toJson(),
        'enabled': enabled ?? this.enabled,
        'stock': stock ?? this.stock
      });
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dose': dose,
        'note': note,
        'times': times,
        'days': days,
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'expiry': expiry?.toIso8601String(),
        'enabled': enabled,
        'followUp': followUp,
        'stock': stock,
        'low': low,
        'unit': unit,
        'photos': photos,
        'leaflet': leaflet,
        'perDose': perDose,
        'cycleOn': cycleOn,
        'cycleOff': cycleOff,
        'interval': interval
      };
  factory Medicine.fromJson(Map m) {
    final times = List<int>.from(m['times']), days = List<int>.from(m['days']);
    if ((m['perDose'] ?? 1) < 1 ||
        (m['cycleOn'] ?? 1) < 1 ||
        (m['cycleOff'] ?? 0) < 0 ||
        times.isEmpty ||
        times.length > 8 ||
        times.any((t) => t < 0 || t >= 1440) ||
        times.toSet().length != times.length ||
        days.isEmpty ||
        days.any((d) => d < 1 || d > 7) ||
        m['interval'] < 1 ||
        m['interval'] > 30) {
      throw const FormatException('用药计划格式有误');
    }
    return Medicine(
        id: m['id'],
        name: m['name'],
        dose: m['dose'],
        note: m['note'],
        times: times..sort(),
        days: days,
        start: DateTime.parse(m['start']),
        end: DateTime.tryParse(m['end'] ?? ''),
        expiry: DateTime.tryParse(m['expiry'] ?? ''),
        enabled: m['enabled'],
        followUp: m['followUp'],
        stock: m['stock'],
        low: m['low'],
        photos: List<String>.from(m['photos'] ?? []),
        leaflet: m['leaflet'] ?? '',
        unit: m['unit'] ?? '次',
        perDose: m['perDose'] ?? 1,
        cycleOn: m['cycleOn'] ?? 1,
        cycleOff: m['cycleOff'] ?? 0,
        interval: m['interval']);
  }
}

enum DoseState { taken, skipped, delayed }

class DoseLog {
  final String id, name, dose;
  final DateTime planned, recorded;
  final DateTime? later;
  final DoseState status;
  final bool deducted;
  final int quantity;
  const DoseLog(this.id, this.name, this.dose, this.planned, this.recorded,
      this.status, this.deducted, this.later,
      [this.quantity = 1]);
  String get key => Dose.keyFor(id, planned);
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dose': dose,
        'planned': planned.toIso8601String(),
        'recorded': recorded.toIso8601String(),
        'status': status.name,
        'deducted': deducted,
        'quantity': quantity,
        'later': later?.toIso8601String()
      };
  factory DoseLog.fromJson(Map m) => DoseLog(
      m['id'],
      m['name'],
      m['dose'],
      DateTime.parse(m['planned']),
      DateTime.parse(m['recorded']),
      DoseState.values.byName(m['status']),
      m['deducted'],
      DateTime.tryParse(m['later'] ?? ''),
      m['quantity'] ?? 1);
}

class Dose {
  final Medicine med;
  final DateTime planned;
  final DoseLog? log;
  const Dose(this.med, this.planned, this.log);
  static String keyFor(String id, DateTime time) =>
      '$id/${time.toIso8601String()}';
  String get key => keyFor(med.id, planned);
  bool get pending => log == null || log!.status == DoseState.delayed;
  DateTime get due => log?.later ?? planned;
}

class PillBox {
  final List<Medicine> plans;
  final Map<String, DoseLog> logs;
  const PillBox({this.plans = const [], this.logs = const {}});
  factory PillBox.fromJson(Map? m) {
    final events = [for (final e in m?['logs'] ?? []) DoseLog.fromJson(e)];
    return PillBox(
        plans: [for (final e in m?['plans'] ?? []) Medicine.fromJson(e)],
        logs: {for (final e in events) e.key: e});
  }
  Map<String, dynamic> toJson() => {
        'plans': plans.map((m) => m.toJson()).toList(),
        'logs': logs.values.map((e) => e.toJson()).toList()
      };
  PillBox put(Medicine med) => PillBox(plans: [
        if (!plans.any((e) => e.id == med.id)) med,
        for (final m in plans) m.id == med.id ? med : m
      ], logs: logs);
  PillBox remove(String id) => PillBox(
      plans: plans.where((m) => m.id != id).toList(),
      logs: Map.of(logs)
        ..removeWhere((_, e) => e.id == id && e.status == DoseState.delayed));
  List<Dose> on(DateTime day) {
    final result = <Dose>[];
    for (final m in plans.where((m) => m.activeOn(day))) {
      for (final minute in m.times) {
        final time =
            DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);
        result.add(Dose(m, time, logs[Dose.keyFor(m.id, time)]));
      }
    }
    // A snooze crossing midnight belongs to its original slot.
    for (final e in logs.values.where((e) =>
        e.later != null &&
        dayDiff(e.later!, day) == 0 &&
        dayDiff(e.planned, day) < 0)) {
      final med = plans
          .where((m) =>
              m.id == e.id &&
              m.activeOn(e.planned) &&
              m.times.contains(e.planned.hour * 60 + e.planned.minute))
          .firstOrNull;
      if (med != null) result.add(Dose(med, e.planned, e));
    }
    return result..sort((a, b) => a.due.compareTo(b.due));
  }

  PillBox record(Dose slot, DoseState? status, DateTime now, {int delay = 10}) {
    final med = plans.where((m) => m.id == slot.med.id).firstOrNull;
    if (med == null || !med.enabled) return this;
    final previous = logs[slot.key];
    if (previous != null &&
        previous.status != DoseState.delayed &&
        status != null) {
      return this;
    }
    if (status == null && previous == null) return this;
    final updated = Map.of(logs)..remove(slot.key);
    final quantity = (med.stock ?? 0).clamp(0, med.perDose);
    final deduct = status == DoseState.taken && quantity > 0;
    final stock = med.stock == null
        ? null
        : med.stock! +
            (previous?.deducted == true ? previous!.quantity : 0) -
            (deduct ? quantity : 0);
    if (status != null) {
      updated[slot.key] = DoseLog(
          med.id,
          med.name,
          med.dose,
          slot.planned,
          now,
          status,
          deduct,
          status == DoseState.delayed
              ? (slot.due.isAfter(now) ? slot.due : now)
                  .add(Duration(minutes: delay))
              : null,
          quantity);
    }
    return PillBox(plans: put(med.change(stock: stock)).plans, logs: updated);
  }

  // Notification IDs encode the delivery minute. A follow-up can belong
  // to yesterday and delayed doses may appear on both calendar days.
  List<Dose> forNotification(int? minute, DateTime now) {
    if (minute == null) return [];
    final current = now.millisecondsSinceEpoch ~/ 60000;
    if (minute > current || current - minute > 1440) return [];
    final sent = DateTime.fromMillisecondsSinceEpoch(minute * 60000);
    final matches = <String,Dose>{};
    for (final day in [sent,DateTime(sent.year,sent.month,sent.day - 1)]) {
      for (final slot in on(day)) {
        final due = slot.due.millisecondsSinceEpoch ~/ 60000;
        if (slot.pending && (due == minute || slot.med.followUp && due + 15 == minute)) {
          matches[slot.key] = slot;
        }
      }
    }
    return matches.values.toList();
  }

  /// Notifications sharing a minute open the same grouped daily schedule.
  List<DateTime> notifications(DateTime now, {int capacity = 60}) {
    if (!plans.any((p) => p.enabled)) return [];
    final times = <DateTime>{};
    // Include yesterday's final follow-up when it falls after midnight.
    for (int i = -1; i <= 366 && times.length < capacity; i++) {
      for (final d in on(DateTime(now.year, now.month, now.day + i))
          .where((d) => d.pending)) {
        if (d.due.isAfter(now)) times.add(d.due);
        if (d.med.followUp) {
          final follow = d.due.add(const Duration(minutes: 15));
          if (follow.isAfter(now)) times.add(follow);
        }
      }
    }
    return (times.toList()..sort()).take(capacity).toList();
  }
}
