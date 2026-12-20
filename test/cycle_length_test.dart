import 'package:flutter_test/flutter_test.dart';
import 'package:xiaoman_bump/core/models/models.dart';

void main() {
  test('cycleLengthDays adjusts dueDate and gestational age consistently', () {
    final lmp = DateTime(2026, 10, 31);
    final today = DateTime(2026, 12, 20);

    // 28-day standard cycle: 50 days = 7w1d, due 2027-08-07
    final due28 = PregnancyConfig.calcDueDate(lmp, cycleLengthDays: 28);
    final cfg28 =
        PregnancyConfig(lmpDate: lmp, dueDate: due28, cycleLengthDays: 28);
    expect(due28, DateTime(2027, 8, 7));
    expect(cfg28.gestationalDaysAt(today), 50);
    expect(cfg28.gestationalDaysAt(today) ~/ 7, 7);
    expect(cfg28.gestationalDaysAt(today) % 7, 1);

    // 31-day cycle (+3 days shift): 47 days = 6w5d, due 2027-08-10
    final due31 = PregnancyConfig.calcDueDate(lmp, cycleLengthDays: 31);
    final cfg31 =
        PregnancyConfig(lmpDate: lmp, dueDate: due31, cycleLengthDays: 31);
    expect(due31, DateTime(2027, 8, 10));
    expect(cfg31.gestationalDaysAt(today), 47);
    expect(cfg31.gestationalDaysAt(today) ~/ 7, 6);
    expect(cfg31.gestationalDaysAt(today) % 7, 5);
    expect(PregnancyConfig.calcLmpDate(due31, cycleLengthDays: 31), lmp);

    // JSON round-trip preserves cycleLengthDays and clamps out-of-range values
    final roundTrip = PregnancyConfig.fromJson(cfg31.toJson());
    expect(roundTrip.cycleLengthDays, 31);
    final clamped = PregnancyConfig.fromJson(
        {...cfg31.toJson(), 'cycleLengthDays': 99});
    expect(clamped.cycleLengthDays, PregnancyConfig.maxCycleLengthDays);
  });
}
