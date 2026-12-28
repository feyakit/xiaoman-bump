import 'package:flutter_test/flutter_test.dart';
import 'package:xiaoman_bump/core/models/models.dart';
import 'package:xiaoman_bump/features/home/stage_guide.dart';
import 'package:xiaoman_bump/features/medicine/medicine.dart';
import 'package:xiaoman_bump/features/schedule/agenda.dart';

void main() {
  test('historic entries never count as confirmed', () {
    expect(StageGuide.completedCount(42), 0);
    expect(StageGuide.statusFor(StageGuide.milestones.first, 15), MilestoneStatus.unconfirmed);
  });
  test('a neighbouring appointment cannot complete an unrelated milestone', () {
    const visit = CheckupItem(id: 'x', weekNumber: 25, title: '糖耐', description: '', isCompleted: true);
    expect(StageGuide.matchCheckup(StageGuide.milestones[3], [visit]), isNull);
    expect(StageGuide.matchCheckup(StageGuide.milestones[4], [visit]), visit);
  });
  test('a skip is distinct from taking a dose', () {
    final day = DateTime(2026,12,24,9);
    final box = PillBox(plans: [Medicine(id: 'a', name: 'A', dose: '1', times: [480], start: dayOf(day))]);
    final next = box.record(box.on(day).single, DoseState.skipped, day);
    expect(AgendaEntry.forDay(day, next, []).single.status, '已跳过');
  });
}
