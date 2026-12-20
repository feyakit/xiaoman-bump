import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'medicine.dart';

/// Only opaque timestamps and a fixed caption go to the OS notification queue.
class Reminders {
  static final plugin = FlutterLocalNotificationsPlugin();
  static final status = ValueNotifier<String>('尚未开启系统通知');
  static final open = ValueNotifier<int>(0);
  static bool get supported => Platform.isAndroid || Platform.isIOS;
  static AndroidFlutterLocalNotificationsPlugin? get android =>
      plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  static IOSFlutterLocalNotificationsPlugin? get ios =>
      plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
  static Future<void>? _start;
  static Future<void> _queue = Future.value();

  static Future<void> test() async {
    if (!supported) return;
    try {
      await (_start ??= initialize());
      await android?.requestNotificationsPermission();
      await ios?.requestPermissions(alert: true, sound: true);
      await plugin.show(
          101,
          '小满孕记',
          '测试通知已送达',
          const NotificationDetails(
              android: AndroidNotificationDetails('dose_v1', '用药提醒',
                  importance: Importance.high,
                  priority: Priority.high,
                  icon: 'ic_dose'),
              iOS: DarwinNotificationDetails(
                  presentAlert: true, presentSound: true)));
    } catch (_) {
      status.value = '测试失败，请检查通知权限';
    }
  }

  static NotificationResponse? action;
  static void receive(NotificationResponse response) {
    action = response;
    open.value++;
  }

  static Future<void> initialize() async {
    if (!supported) return;
    await plugin.initialize(
        InitializationSettings(
            android: const AndroidInitializationSettings('ic_dose'),
            iOS: DarwinInitializationSettings(
                notificationCategories: [
                  DarwinNotificationCategory('dose', actions: [
                    for (final e in const {
                      'taken': '登记已服',
                      'delay': '延后 10 分钟',
                      'skip': '跳过'
                    }.entries)
                      DarwinNotificationAction.plain(e.key, e.value,
                          options: {DarwinNotificationActionOption.foreground})
                  ])
                ],
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false)),
        onDidReceiveNotificationResponse: receive);
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true &&
        launch?.notificationResponse != null) {
      receive(launch!.notificationResponse!);
    }
  }

  static final visitStatus = ValueNotifier<String>('');
  static Future<void> visits(Iterable<DateTime> dates, {bool request = false}) {
    if (!supported) return Future.value();
    final times = dates
        .expand((d) => [
              d.subtract(const Duration(days: 1)),
              d.subtract(const Duration(hours: 1))
            ])
        .where((d) => d.isAfter(DateTime.now()))
        .toSet()
        .toList()
      ..sort();
    _queue = _queue.then((_) async {
      await (_start ??= initialize());
      if (request) {
        await android?.requestNotificationsPermission();
        await ios?.requestPermissions(alert: true, sound: true);
      }
      final enabled = await android?.areNotificationsEnabled() ??
          (await ios?.checkPermissions())?.isEnabled ??
          false;
      final exact = await android?.canScheduleExactNotifications() ?? true;
      for (int i = 0; i < 4; i++) {
        final id = 210 + i;
        await plugin.cancel(id);
        if (!enabled ||
            i >= times.length ||
            !times[i].isAfter(DateTime.now())) {
          continue;
        }
        await plugin.zonedSchedule(
            id,
            '小满孕记',
            '有即将到来的预约，请查看日程',
            tz.TZDateTime.from(times[i], tz.UTC),
            const NotificationDetails(
                android: AndroidNotificationDetails('visit_v1', '预约提醒',
                    icon: 'ic_dose', importance: Importance.high),
                iOS: DarwinNotificationDetails()),
            androidScheduleMode: exact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'visit');
      }
      visitStatus.value = times.isEmpty
          ? '没有待发的预约提醒'
          : !enabled
              ? '预约已保存，未获通知权限'
              : '预约已排程 ${times.take(4).length} 条${exact ? "" : "，系统可能延迟"}';
    }).catchError((Object e) {
      visitStatus.value = '预约提醒未生效，请检查权限';
    });
    return _queue;
  }

  static Future<void> sync(PillBox box,
      {bool request = false, bool exact = false}) {
    if (!supported) return Future.value();
    _queue = _queue.then((_) async {
      await (_start ??= initialize());
      if (request) {
        await android?.requestNotificationsPermission();
        await ios?.requestPermissions(alert: true, sound: true, badge: false);
      }
      if (exact) await android?.requestExactAlarmsPermission();
      final enabled = await android?.areNotificationsEnabled() ??
          (await ios?.checkPermissions())?.isEnabled ??
          false;
      final accurate = await android?.canScheduleExactNotifications() ?? true;
      final now = DateTime.now();
      final dates = box.notifications(now);
      final targets = {
        for (final d in dates) d.millisecondsSinceEpoch ~/ 60000: d
      };
      final pending = await plugin.pendingNotificationRequests();
      final existing = <int>{};
      for (final n
          in pending.where((n) => n.payload?.startsWith('dose:') ?? false)) {
        final d = targets[n.id];
        if (request ||
            !enabled ||
            d == null ||
            n.payload != 'dose:v5:$accurate:${d.millisecondsSinceEpoch}') {
          await plugin.cancel(n.id);
        } else {
          existing.add(n.id);
        }
      }
      if (!enabled) {
        status.value = '通知未开启，计划仅在应用内显示。请允许系统通知。';
        return;
      }
      for (final entry in targets.entries) {
        if (existing.contains(entry.key) ||
            !entry.value.isAfter(DateTime.now())) {
          continue;
        }
        await plugin.zonedSchedule(
            entry.key,
            '小满孕记',
            '你有待确认的计划，轻触查看今日安排。',
            tz.TZDateTime.from(entry.value, tz.UTC),
            const NotificationDetails(
                android: AndroidNotificationDetails('dose_v1', '用药提醒',
                    importance: Importance.high,
                    priority: Priority.high,
                    actions: [
                      AndroidNotificationAction('taken', '登记已服',
                          showsUserInterface: true),
                      AndroidNotificationAction('delay', '延后 10 分钟',
                          showsUserInterface: true),
                      AndroidNotificationAction('skip', '跳过',
                          showsUserInterface: true)
                    ],
                    visibility: NotificationVisibility.private,
                    icon: 'ic_dose'),
                iOS: DarwinNotificationDetails(
                    categoryIdentifier: 'dose',
                    presentAlert: true,
                    presentSound: true)),
            androidScheduleMode: accurate
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'dose:v5:$accurate:${entry.value.millisecondsSinceEpoch}');
      }
      if (dates.isEmpty) {
        status.value = '通知已开启，暂无待发提醒';
        return;
      }
      final d = dates.last;
      status.value =
          '${accurate ? '已排程' : '非精确提醒，系统可能延迟'} · ${targets.length} 条，至 ${d.month}/${d.day} ${clockText(d.hour * 60 + d.minute)}。';
    }).catchError((Object e) {
      _start = null;
      status.value = '部分提醒可能未生效，请检查通知权限后重新排程。';
    });
    return _queue;
  }
}
