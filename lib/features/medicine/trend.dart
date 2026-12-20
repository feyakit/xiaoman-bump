import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'medicine.dart';

class DoseTrend extends StatelessWidget {
  final List<DoseLog> logs;
  final DateTimeRange? range;
  const DoseTrend({super.key, required this.logs, required this.range});
  @override
  Widget build(BuildContext context) {
    final end = range?.end ?? DateTime.now();
    final start = range?.start ?? DateTime(end.year, end.month, end.day - 6);
    final count = dayDiff(end, start) + 1;
    final span = (count / 14).ceil();
    final totals = List.filled((count / span).ceil(), 0);
    for (final row in logs) {
      final n = dayDiff(row.recorded, start);
      if (n >= 0 && n < count && row.status == DoseState.taken) {
        totals[n ~/ span]++;
      }
    }
    final max = totals.fold(1, (n, v) => n > v ? n : v);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('已服记录 · 每柱 $span 天', style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, n) in totals.indexed)
          Expanded(
              child: Tooltip(
                  message:
                      '${DateFormat('M.d').format(DateTime(start.year, start.month, start.day + i * span))} 起 · $n 次',
                  child: Column(children: [
                    Text('$n', style: const TextStyle(fontSize: 11)),
                    AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 4 + 48 * n / max,
                        decoration: BoxDecoration(
                            color: n == 0
                                ? Theme.of(context).dividerColor
                                : Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(8)))
                  ])))
      ]),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final d in [start, end])
          Text(DateFormat('MM.dd').format(d),
              style: const TextStyle(fontSize: 11))
      ])
    ]);
  }
}
