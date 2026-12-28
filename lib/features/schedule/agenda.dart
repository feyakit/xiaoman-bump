import '../../core/models/models.dart';
import '../medicine/medicine.dart';

String doseLabel(Dose dose) => switch (dose.log?.status) {
  DoseState.taken => '已服',
  DoseState.skipped => '已跳过',
  DoseState.delayed => '已延后',
  null => '待确认',
};

class AgendaEntry {
  final DateTime time;
  final String title, status, route;
  final bool visit;
  const AgendaEntry(this.time, this.title, this.status, this.route, {this.visit = false});

  static List<AgendaEntry> forDay(DateTime day, PillBox box, List<CheckupItem> visits) {
    final rows = [
      for (final d in box.on(day))
        if (dayDiff(d.due, day) == 0)
          AgendaEntry(d.due, d.med.name, doseLabel(d),
            '/medicine?day=${dayOf(day).toIso8601String()}'),
      for (final v in visits)
        if (v.scheduledDate != null && dayDiff(v.scheduledDate!, day) == 0)
          AgendaEntry(v.scheduledDate!, v.title, v.isCompleted ? '已完成' : '待确认',
            '/checkups/${v.id}', visit: true),
    ];
    return rows..sort((a,b) => a.time.compareTo(b.time));
  }
}
