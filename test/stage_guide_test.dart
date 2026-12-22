import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xiaoman_bump/core/models/models.dart';
import 'package:xiaoman_bump/core/services/app_state.dart';
import 'package:xiaoman_bump/features/home/stage_guide.dart';
import 'memory_store.dart';

void main() {
  test('StageGuide advances immediately when linked checkup is completed early',
      () {
    final checkups = [
      const CheckupItem(
        id: 'c1',
        weekNumber: 24,
        title: '大排畸四维 B 超',
        description: 'desc',
        isCompleted: true,
      ),
      const CheckupItem(
        id: 'c2',
        weekNumber: 25,
        title: '糖耐量筛查 (OGTT)',
        description: 'desc',
        isCompleted: false,
      ),
    ];

    // At week 22, 大排畸 is already completed so nextMilestone skips straight to 糖耐筛查.
    final next = StageGuide.nextMilestone(22, checkups: checkups);
    expect(next?.title, '糖耐筛查');
    expect(StageGuide.isApproaching(next!, 22, checkups: checkups), isFalse);
    expect(StageGuide.isApproaching(next, 23, checkups: checkups), isTrue);
  });

  test('BumpAppState surfaces recently overdue checkup in actionCheckup', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final overdueItem = CheckupItem(
      id: 'overdue',
      weekNumber: 20,
      title: '中期常规产检',
      description: '',
      scheduledDate: today.subtract(const Duration(days: 3)),
    );
    final futureItem = CheckupItem(
      id: 'future',
      weekNumber: 24,
      title: '大排畸四维 B 超',
      description: '',
      scheduledDate: today.add(const Duration(days: 25)),
    );

    final state = BumpAppState(
      config: PregnancyConfig.initial(),
      checkups: [overdueItem, futureItem],
    );

    expect(state.overdueCheckup?.id, 'overdue');
    expect(state.upcoming?.id, 'future');
    expect(state.actionCheckup?.id, 'overdue');
  });

  test('updateConfig shifts uncompleted default checkups when dueDate changes',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final app = BumpAppNotifier(store: MemoryStore());
    await app.ready;
    addTearDown(app.dispose);

    final oldDue = app.state.config.dueDate;
    final oldFirstDate = app.state.checkups.first.scheduledDate!;

    // Shift due date forward by 10 days (e.g. after B-ultrasound calibration)
    final newDue = DateTime(oldDue.year, oldDue.month, oldDue.day + 10);
    await app.updateConfig(app.state.config.copyWith(dueDate: newDue));

    final newFirstDate = app.state.checkups.first.scheduledDate!;
    expect(newFirstDate.difference(oldFirstDate).inDays, 10);
  });
}
