import 'family_merge.dart';
import '../../features/medicine/medicine.dart';
import '../../features/medicine/reminders.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'journal_store.dart';
import 'package:uuid/uuid.dart';
import '../constants/pregnancy_data.dart';
import '../models/models.dart';
import 'sync_service.dart';

const _uuid = Uuid();

class BumpAppState {
  final Map<String, dynamic> personal;
  final PillBox medicine;
  final bool loaded;
  final bool loadFailed;
  final bool saveFailed;
  final PregnancyConfig config;
  final List<KickSession> kickSessions;
  final List<ContractionLog> contractionLogs;
  final List<HealthMetric> healthMetrics;
  final List<CheckupItem> checkups;
  final List<ChecklistItem> checklist;
  final List<DiaryEntry> diaryEntries;
  final List<ChatMessage> chatMessages;
  final Map<String, bool> todayHabits;
  final List<String> todayMoods;
  final String todayDateKey;

  const BumpAppState({
    this.personal = const {},
    this.medicine = const PillBox(),
    this.loaded = false,
    this.loadFailed = false,
    this.saveFailed = false,
    required this.config,
    this.kickSessions = const [],
    this.contractionLogs = const [],
    this.healthMetrics = const [],
    this.checkups = const [],
    this.checklist = const [],
    this.diaryEntries = const [],
    this.chatMessages = const [],
    this.todayHabits = const {},
    this.todayMoods = const [],
    this.todayDateKey = '',
  });

  /// Most recent overdue uncompleted checkup within the last 21 days so missed
  /// visits aren't silently hidden, while old pre-onboarding items don't spam.
  CheckupItem? get overdueCheckup {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cutoff = today.subtract(const Duration(days: 21));
    final overdue = checkups
        .where((e) =>
            !e.isCompleted &&
            e.scheduledDate != null &&
            e.scheduledDate!.isBefore(today) &&
            !e.scheduledDate!.isBefore(cutoff))
        .toList()
      ..sort((a, b) => b.scheduledDate!.compareTo(a.scheduledDate!));
    return overdue.firstOrNull;
  }

  CheckupItem? get upcoming {
    final today = DateTime.now();
    final pending = checkups
        .where((e) =>
            !e.isCompleted &&
            (e.scheduledDate == null
                ? e.weekNumber >= config.currentWeek
                : !e.scheduledDate!
                    .isBefore(DateTime(today.year, today.month, today.day))))
        .toList()
      ..sort((a, b) => (a.scheduledDate ?? config.dueDate)
          .compareTo(b.scheduledDate ?? config.dueDate));
    return pending.firstOrNull;
  }

  /// Prioritizes a recently overdue uncompleted checkup; otherwise the next upcoming visit.
  CheckupItem? get actionCheckup => overdueCheckup ?? upcoming;

  BumpAppState copyWith({
    Map<String, dynamic>? personal,
    PillBox? medicine,
    bool? loaded,
    bool? saveFailed,
    PregnancyConfig? config,
    List<KickSession>? kickSessions,
    List<ContractionLog>? contractionLogs,
    List<HealthMetric>? healthMetrics,
    List<CheckupItem>? checkups,
    List<ChecklistItem>? checklist,
    List<DiaryEntry>? diaryEntries,
    List<ChatMessage>? chatMessages,
    Map<String, bool>? todayHabits,
    List<String>? todayMoods,
    String? todayDateKey,
  }) {
    return BumpAppState(
      personal: personal ?? this.personal,
      medicine: medicine ?? this.medicine,
      loaded: loaded ?? this.loaded,
      saveFailed: saveFailed ?? this.saveFailed,
      config: config ?? this.config,
      kickSessions: kickSessions ?? this.kickSessions,
      contractionLogs: contractionLogs ?? this.contractionLogs,
      healthMetrics: healthMetrics ?? this.healthMetrics,
      checkups: checkups ?? this.checkups,
      checklist: checklist ?? this.checklist,
      diaryEntries: diaryEntries ?? this.diaryEntries,
      chatMessages: chatMessages ?? this.chatMessages,
      todayHabits: todayHabits ?? this.todayHabits,
      todayMoods: todayMoods ?? this.todayMoods,
      todayDateKey: todayDateKey ?? this.todayDateKey,
    );
  }
}

class BumpAppNotifier extends StateNotifier<BumpAppState> {
  final RecordStore store;
  Future<void> _writes = Future.value();
  late final Future<void> ready;

  final FamilySyncService sync;
  Map<String, dynamic>? _ancestor;
  bool get canMerge => _base > 0 && _ancestor != null;
  int _revision = 0;
  String? _scope;
  Map<String, dynamic>? _undo;
  bool _busy = false;
  bool get canUndo =>
      _undo != null && _scope == FamilySyncService.scope(state.config);
  BumpAppNotifier({required this.store, this.sync = const FamilySyncService()})
      : super(BumpAppState(config: PregnancyConfig.initial())) {
    ready = load();
  }

  static String _dateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> load({bool previous = false}) async {
    try {
      final raw = await store.read(previous: previous);
      if (!mounted) return;
      final todayKey = _dateKey(DateTime.now());

      if (raw == null) {
        final initialConfig = PregnancyConfig.initial();
        state = BumpAppState(
          loaded: true,
          config: initialConfig,
          checkups: _buildDefaultCheckups(initialConfig.effectiveLmpDate),
          checklist: _buildDefaultChecklist(),
          todayHabits: _defaultHabits(),
          todayDateKey: todayKey,
        );
        return;
      }

      final map = jsonDecode(raw) as Map<String, dynamic>;
      final config =
          PregnancyConfig.fromJson(map['config'] as Map<String, dynamic>);
      _ancestor = map['ancestor'] as Map<String, dynamic>?;
      _scope = map['scope'] as String?;
      _revision = map['revision'] as int? ?? 0;
      _undo = map['undo'] as Map<String, dynamic>?;
      final savedDateKey = map['todayDateKey'] as String? ?? '';
      final habits = savedDateKey == todayKey
          ? Map<String, bool>.from(
              map['todayHabits'] as Map? ?? _defaultHabits())
          : _defaultHabits();
      final moods = savedDateKey == todayKey
          ? (map['todayMoods'] as List<dynamic>? ?? [])
              .map((e) => e as String)
              .toList()
          : <String>[];

      state = BumpAppState(
        loaded: true,
        config: config,
        personal: Map<String, dynamic>.from(map['personal'] ?? {}),
        medicine: PillBox.fromJson(map['medicine']),
        kickSessions: (map['kickSessions'] as List<dynamic>? ?? [])
            .map((e) => KickSession.fromJson(e as Map<String, dynamic>))
            .toList(),
        contractionLogs: (map['contractionLogs'] as List<dynamic>? ?? [])
            .map((e) => ContractionLog.fromJson(e as Map<String, dynamic>))
            .toList(),
        healthMetrics: (map['healthMetrics'] as List<dynamic>? ?? [])
            .map((e) => HealthMetric.fromJson(e as Map<String, dynamic>))
            .toList(),
        checkups: (map['checkups'] as List<dynamic>? ?? [])
            .map((e) => CheckupItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        checklist: (map['checklist'] as List<dynamic>? ?? [])
            .map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        diaryEntries: (map['diaryEntries'] as List<dynamic>? ?? [])
            .map((e) => DiaryEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
        chatMessages: (map['chatMessages'] as List<dynamic>? ?? [])
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
        todayHabits: habits,
        todayMoods: moods,
        todayDateKey: todayKey,
      );
      if (store.importing || previous) await _persist();
    } catch (_) {
      if (mounted) {
        state =
            BumpAppState(config: PregnancyConfig.initial(), loadFailed: true);
      }
    }
  }

  Future<void> personal(Map<String, dynamic> patch) async {
    state = state.copyWith(personal: {...state.personal, ...patch});
    await _persist();
  }

  Future<void> addHabit(String name) async {
    if (name.trim().isEmpty) return;
    state =
        state.copyWith(todayHabits: {name.trim(): false, ...state.todayHabits});
    await _persist();
  }

  Future<void> addChatMessage(ChatMessage msg) async {
    final next = [...state.chatMessages, msg];
    final trimmed =
        next.length > 100 ? next.sublist(next.length - 100) : next;
    state = state.copyWith(chatMessages: trimmed);
    await _persist();
  }

  Future<void> clearChatMessages() async {
    state = state.copyWith(chatMessages: const []);
    await _persist();
  }

  Future<void> retrySave() async {
    await _persist();
    await Reminders.sync(state.medicine);
  }

  Future<void> _persist() async {
    if (!state.loaded) throw const SyncFailure('档案尚未载入');
    final payload = {
      'personal': state.personal,
      'medicine': state.medicine.toJson(),
      'ancestor': _ancestor,
      'scope': _scope,
      'revision': _revision,
      'undo': _undo,
      'config': state.config.toJson(),
      'kickSessions': state.kickSessions.map((e) => e.toJson()).toList(),
      'contractionLogs': state.contractionLogs.map((e) => e.toJson()).toList(),
      'healthMetrics': state.healthMetrics.map((e) => e.toJson()).toList(),
      'checkups': state.checkups.map((e) => e.toJson()).toList(),
      'checklist': state.checklist.map((e) => e.toJson()).toList(),
      'diaryEntries': state.diaryEntries.map((e) => e.toJson()).toList(),
      'chatMessages': state.chatMessages.map((e) => e.toJson()).toList(),
      'todayHabits': state.todayHabits,
      'todayMoods': state.todayMoods,
      'todayDateKey': state.todayDateKey,
    };
    final raw = jsonEncode(payload);
    final write = _writes.then((_) => store.save(raw));
    _writes = write.catchError((Object _) {});
    try {
      await write;
      if (mounted && state.saveFailed) {
        state = state.copyWith(saveFailed: false);
      }
    } catch (_) {
      if (mounted) state = state.copyWith(saveFailed: true);
      throw const SyncFailure('本机存储失败，请检查剩余空间');
    }
  }

  void refreshDay() {
    final today = _dateKey(DateTime.now());
    if (state.loaded && state.todayDateKey != today) {
      state = state.copyWith(
          todayDateKey: today, todayHabits: _defaultHabits(), todayMoods: []);
    }
  }

  Future<void> changeDueDate(DateTime due) async {
    final cycle = state.config.cycleLengthDays;
    final lmp = PregnancyConfig.calcLmpDate(due, cycleLengthDays: cycle);
    await updatePregnancyDates(
        lmpDate: lmp, dueDate: due, cycleLengthDays: cycle);
  }

  Future<void> updatePregnancyDates({
    required DateTime lmpDate,
    required DateTime dueDate,
    required int cycleLengthDays,
  }) async {
    final clampedCycle = PregnancyConfig.clampCycleLength(cycleLengthDays);
    final oldBase = state.config.effectiveLmpDate;
    final newConfig = state.config.copyWith(
      lmpDate: lmpDate,
      dueDate: dueDate,
      cycleLengthDays: clampedCycle,
    );
    final newBase = newConfig.effectiveLmpDate;
    state = state.copyWith(
        config: newConfig,
        checkups: [
          for (final item in state.checkups)
            if (item.isCompleted ||
                item.scheduledDate == null ||
                item.scheduledDate !=
                    DateTime(oldBase.year, oldBase.month,
                        oldBase.day + item.weekNumber * 7))
              item
            else
              item.copyWith(
                  scheduledDate: DateTime(newBase.year, newBase.month,
                      newBase.day + item.weekNumber * 7))
        ]);
    await _persist();
  }

  static Map<String, bool> _defaultHabits() => {
        '饮水 1500ml': false,
        '晚间散步 20 分钟': false,
        '记录今日胎动': false,
      };

  static List<CheckupItem> _buildDefaultCheckups(DateTime effectiveLmpDate) {
    return PregnancyData.defaultCheckupTemplates.map((tpl) {
      final week = tpl['week'] as int;
      return CheckupItem(
        id: _uuid.v4(),
        weekNumber: week,
        milestoneId: tpl['milestoneId'] as String?,
        title: tpl['title'] as String,
        description: tpl['desc'] as String,
        scheduledDate: DateTime(effectiveLmpDate.year, effectiveLmpDate.month,
            effectiveLmpDate.day + week * 7),
      );
    }).toList();
  }

  static List<ChecklistItem> _buildDefaultChecklist() {
    return PregnancyData.defaultChecklistTemplates.map((tpl) {
      return ChecklistItem(
        id: _uuid.v4(),
        category: tpl['category'] as String,
        title: tpl['title'] as String,
        quantity: tpl['qty'] as int,
      );
    }).toList();
  }

  Future<void> completeOnboarding(PregnancyConfig newConfig) async {
    final finalized = newConfig.copyWith(isInitialized: true);
    state = state.copyWith(
      config: finalized,
      checkups: _buildDefaultCheckups(finalized.effectiveLmpDate),
      checklist:
          state.checklist.isEmpty ? _buildDefaultChecklist() : state.checklist,
    );
    await _persist();
  }

  Future<void> updateConfig(PregnancyConfig config) async {
    final oldLmp = state.config.effectiveLmpDate;
    final newLmp = config.effectiveLmpDate;
    List<CheckupItem>? syncedCheckups;
    if (oldLmp != newLmp && state.checkups.isNotEmpty) {
      syncedCheckups = state.checkups.map((item) {
        if (item.isCompleted || item.scheduledDate == null) return item;
        final oldExpected = DateTime(
          oldLmp.year,
          oldLmp.month,
          oldLmp.day + item.weekNumber * 7,
        );
        final sameAsDefault = item.scheduledDate!.year == oldExpected.year &&
            item.scheduledDate!.month == oldExpected.month &&
            item.scheduledDate!.day == oldExpected.day;
        if (!sameAsDefault) return item;
        return item.copyWith(
          scheduledDate: DateTime(
            newLmp.year,
            newLmp.month,
            newLmp.day + item.weekNumber * 7,
          ),
        );
      }).toList();
    }
    state = state.copyWith(
      config: config,
      checkups: syncedCheckups,
    );
    await _persist();
    if (syncedCheckups != null) {
      await scheduleVisits();
    }
  }

  Future<void> toggleHabit(String key) async {
    refreshDay();
    final updated = Map<String, bool>.from(state.todayHabits);
    updated[key] = !(updated[key] ?? false);
    state = state.copyWith(
        todayHabits: updated, todayDateKey: _dateKey(DateTime.now()));
    await _persist();
  }

  Future<void> toggleMood(String mood) async {
    refreshDay();
    final updated = List<String>.from(state.todayMoods);
    if (updated.contains(mood)) {
      updated.remove(mood);
    } else {
      updated.add(mood);
    }
    state = state.copyWith(
        todayMoods: updated, todayDateKey: _dateKey(DateTime.now()));
    await _persist();
  }

  List<Map> trash(String label, Map data) => [
        {
          'label': label,
          'date': DateTime.now().toIso8601String().substring(0, 10),
          'data': data
        },
        ...List<Map>.from(state.personal['trash'] ?? [])
      ].take(30).toList();
  Future<void> recover(int index) async {
    final list = List<Map>.from(state.personal['trash'] ?? []);
    if (index >= list.length) return;
    final entry = list.removeAt(index),
        row = Map<String, dynamic>.from(entry['data']);
    final p = {...state.personal, 'trash': list};
    bool fresh(Iterable<dynamic> rows) => !rows.any((v) => v.id == row['id']);
    switch (entry['label']) {
      case '育儿':
        p['baby'] = [row, ...(state.personal['baby'] ?? [])];
        break;
      case '胎动':
        if (fresh(state.kickSessions)) {
          state = state.copyWith(
              kickSessions: [KickSession.fromJson(row), ...state.kickSessions]);
        }
        break;
      case '体征':
        if (fresh(state.healthMetrics)) {
          state = state.copyWith(healthMetrics: [
            HealthMetric.fromJson(row),
            ...state.healthMetrics
          ]);
        }
        break;
      case '清单':
        if (fresh(state.checklist)) {
          state = state.copyWith(
              checklist: [ChecklistItem.fromJson(row), ...state.checklist]);
        }
        break;
      case '日记':
        if (fresh(state.diaryEntries)) {
          state = state.copyWith(
              diaryEntries: [DiaryEntry.fromJson(row), ...state.diaryEntries]);
        }
        break;
    }
    await personal(p);
  }

  bool _autoRunning = false;
  Future<void> resumeFamily() async {
    if (_autoRunning || !canMerge || state.personal['autoFamily'] != true) {
      return;
    }
    _autoRunning = true;
    try {
      var error = await pullFromCloud(merge: true);
      if (error == null &&
          jsonEncode(_ancestor) != jsonEncode(toSyncPayload()) &&
          state.personal['autoFamily'] == true) {
        error = await pushToCloud();
      }
      await personal({
        'syncResult':
            error ?? '上次同步成功 · ${DateTime.now().toString().substring(0, 16)}'
      });
    } catch (_) {
      /* storage failure is surfaced by the global banner */
    } finally {
      _autoRunning = false;
    }
  }

  Future<void> addKickSession(KickSession session) async {
    refreshDay();
    final updated = [session, ...state.kickSessions];
    final habits = Map<String, bool>.from(state.todayHabits);
    habits['记录今日胎动'] = true;
    state = state.copyWith(kickSessions: updated, todayHabits: habits);
    await _persist();
  }

  Future<void> deleteKickSession(String id) async {
    final old = state.kickSessions.where((e) => e.id == id).firstOrNull;
    if (old == null) return;
    state = state.copyWith(
      personal: {...state.personal, 'trash': trash('胎动', old.toJson())},
      kickSessions: state.kickSessions.where((e) => e.id != id).toList(),
    );
    await _persist();
  }

  Future<void> addContractionLog(ContractionLog log) async {
    state = state.copyWith(contractionLogs: [log, ...state.contractionLogs]);
    await _persist();
  }

  Future<void> clearContractionLogs() async {
    state = state.copyWith(contractionLogs: []);
    await _persist();
  }

  Future<void> addHealthMetric(HealthMetric metric) async {
    final updated = [metric, ...state.healthMetrics]
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    state = state.copyWith(healthMetrics: updated);
    try {
      await _persist();
    } catch (_) {
      if (mounted && identical(state.healthMetrics, updated)) {
        state = state.copyWith(healthMetrics: updated.where((m) => m.id != metric.id).toList());
      }
      rethrow;
    }
  }

  Future<void> deleteHealthMetric(String id) async {
    final old = state.healthMetrics.where((e) => e.id == id).firstOrNull;
    if (old == null) return;
    state = state.copyWith(
      personal: {...state.personal, 'trash': trash('体征', old.toJson())},
      healthMetrics: state.healthMetrics.where((e) => e.id != id).toList(),
    );
    await _persist();
  }

  Future<void> addCheckup(CheckupItem item) async {
    final updated = [...state.checkups, item]
      ..sort((a, b) => a.weekNumber.compareTo(b.weekNumber));
    state = state.copyWith(checkups: updated);
    await _persist();
    await scheduleVisits();
  }

  Future<void> scheduleVisits({bool request = false}) => Reminders.visits(
      state.checkups
          .where((e) =>
              !e.isCompleted &&
              e.scheduledDate != null &&
              state.personal['visit:${e.id}']?['提醒'] == '是')
          .map((e) => e.scheduledDate!),
      request: request);
  Future<void> updateCheckup(CheckupItem item) async {
    final updated = state.checkups
        .map((e) => e.id == item.id ? item : e)
        .toList()
      ..sort((a, b) => a.weekNumber.compareTo(b.weekNumber));
    state = state.copyWith(checkups: updated);
    await _persist();
    await scheduleVisits();
  }

  Future<void> toggleChecklistItem(String id) async {
    final updated = state.checklist
        .map((e) => e.id == id ? e.copyWith(isChecked: !e.isChecked) : e)
        .toList();
    state = state.copyWith(checklist: updated);
    await _persist();
  }

  Future<void> addChecklistItem({
    required String category,
    required String title,
    int quantity = 1,
    String? note,
  }) async {
    final item = ChecklistItem(
      id: _uuid.v4(),
      category: category,
      title: title,
      quantity: quantity,
      note: note,
    );
    state = state.copyWith(checklist: [item, ...state.checklist]);
    await _persist();
  }

  Future<void> deleteChecklistItem(String id) async {
    final old = state.checklist.where((e) => e.id == id).firstOrNull;
    if (old == null) return;
    state = state.copyWith(
      personal: {...state.personal, 'trash': trash('清单', old.toJson())},
      checklist: state.checklist.where((e) => e.id != id).toList(),
    );
    await _persist();
  }

  Future<void> addDiaryEntry({
    required String content,
    List<String> imagePaths = const [],
  }) async {
    final entry = DiaryEntry(
      id: _uuid.v4(),
      weekNumber: state.config.currentWeek,
      authorRole: state.config.role,
      content: content,
      imagePaths: imagePaths,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(diaryEntries: [entry, ...state.diaryEntries]);
    await _persist();
  }

  Future<void> deleteDiaryEntry(String id) async {
    final old = state.diaryEntries.where((e) => e.id == id).firstOrNull;
    if (old == null) return;
    state = state.copyWith(
      personal: {...state.personal, 'trash': trash('日记', old.toJson())},
      diaryEntries: state.diaryEntries.where((e) => e.id != id).toList(),
    );
    await _persist();
  }

  String _checksum(BumpAppState value) =>
      sha256.convert(utf8.encode(jsonEncode(_payload(value)))).toString();
  Map<String, dynamic> toSyncPayload() => _payload(state);
  static Map<String, dynamic> _payload(BumpAppState value) => {
        'lmpDate': value.config.lmpDate.toIso8601String(),
        'dueDate': value.config.dueDate.toIso8601String(),
        'cycleLengthDays': value.config.cycleLengthDays,
        'babyNickname': value.config.babyNickname,
        'preHeightCm': value.config.preHeightCm,
        'preWeightKg': value.config.preWeightKg,
        'kickSessions': value.kickSessions.map((e) => e.toJson()).toList(),
        'contractionLogs':
            value.contractionLogs.map((e) => e.toJson()).toList(),
        'healthMetrics': value.healthMetrics.map((e) => e.toJson()).toList(),
        'checkups': value.checkups.map((e) => e.toJson()).toList(),
        'checklist': value.checklist.map((e) => e.toJson()).toList(),
        'diaryEntries': value.diaryEntries.map((e) => e.toJson()).toList(),
      };

  Future<String?> _sync(Future<void> Function() action) async {
    if (_busy) return '同步进行中';
    _busy = true;
    try {
      await action();
      return null;
    } on SyncFailure catch (e) {
      return e.message;
    } catch (_) {
      return '同步未完成，请检查网络、图片及配置后重试';
    } finally {
      _busy = false;
    }
  }

  int get _base =>
      _scope == FamilySyncService.scope(state.config) ? _revision : 0;
  Future<String?> pushToCloud() => _sync(() async {
        final scope = FamilySyncService.scope(state.config);
        final sent = toSyncPayload();
        final next = await sync.push(state.config, sent, _base);
        _ancestor = sent;
        _scope = scope;
        _revision = next;
        _undo = null;
        await _persist();
      });
  Future<String?> pullFromCloud({bool merge = false}) => _sync(() async {
        if (merge && !canMerge) {
          throw const SyncFailure('当前家庭没有共同版本，请先备份后进行首次同步。');
        }
        final before = state;
        final (revision, payload) = await sync.pull(state.config);
        if (!identical(before, state)) {
          throw const SyncFailure('本机记录刚刚发生了变化，已取消拉取');
        }
        final cloud = _decode(payload);
        final incoming = _payload(cloud);
        final next = merge
            ? _decode(mergeFamily(_ancestor!, toSyncPayload(), incoming))
            : cloud;
        _undo = {
          'revision': _base,
          'ancestor': canMerge ? _ancestor : null,
          'data': toSyncPayload(),
          'after': _checksum(next)
        };
        _ancestor = incoming;
        _revision = revision;
        _scope = FamilySyncService.scope(state.config);
        state = next;
        await _persist();
        await scheduleVisits();
      });
  Future<String?> undoPull() => _sync(() async {
        final backup = _undo;
        if (backup == null || !canUndo || backup['after'] != _checksum(state)) {
          throw const SyncFailure('本机记录已变更，无法安全撤销');
        }
        final next = _decode(backup['data'] as Map<String, dynamic>);
        _ancestor = backup['ancestor'] as Map<String, dynamic>?;
        _revision = backup['revision'] as int;
        _undo = null;
        state = next;
        await _persist();
        await scheduleVisits();
      });
  BumpAppState _decode(Map<String, dynamic> payload) {
    for (final field in [
      'kickSessions',
      'contractionLogs',
      'healthMetrics',
      'checkups',
      'checklist',
      'diaryEntries'
    ]) {
      if (payload[field] is! List) throw const SyncFailure('云端记录不完整，未替换本机数据');
    }
    if (payload['lmpDate'] == null || payload['dueDate'] == null) {
      throw const SyncFailure('云端日期不完整');
    }
    final updatedConfig = PregnancyConfig.fromJson({
      ...state.config.toJson(),
      for (final key in [
        'lmpDate',
        'dueDate',
        'cycleLengthDays',
        'preHeightCm',
        'preWeightKg',
        'babyNickname'
      ])
        if (payload.containsKey(key)) key: payload[key],
    });
    return state.copyWith(
      config: updatedConfig,
      kickSessions: (payload['kickSessions'] as List<dynamic>? ?? [])
          .map((e) => KickSession.fromJson(e as Map<String, dynamic>))
          .toList(),
      contractionLogs: (payload['contractionLogs'] as List<dynamic>? ?? [])
          .map((e) => ContractionLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      healthMetrics: (payload['healthMetrics'] as List<dynamic>? ?? [])
          .map((e) => HealthMetric.fromJson(e as Map<String, dynamic>))
          .toList(),
      checkups: (payload['checkups'] as List<dynamic>? ?? [])
          .map((e) => CheckupItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      checklist: (payload['checklist'] as List<dynamic>? ?? [])
          .map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      diaryEntries: (payload['diaryEntries'] as List<dynamic>? ?? [])
          .map((e) => DiaryEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> changeMedicine(PillBox next, {bool request = false}) async {
    if (!state.loaded || identical(next, state.medicine)) return;
    state = state.copyWith(medicine: next);
    await _persist();
    if (mounted && identical(next, state.medicine)) {
      await Reminders.sync(next, request: request);
    }
  }

  Map<String, dynamic> backupData() => {
        'personal': state.personal,
        'medicine': state.medicine.toJson(),
        ...toSyncPayload(),
        'exportedAt': DateTime.now().toIso8601String(),
        'config': state.config.toJson()
          ..remove('inviteCode')
          ..remove('aiApiKey')
          ..remove('supabaseAnonKey')
          ..remove('aiBaseUrl')
          ..remove('supabaseUrl')
          ..remove('aiModel'),
        'todayDateKey': state.todayDateKey,
        'todayHabits': state.todayHabits,
        'todayMoods': state.todayMoods,
      };

  String exportAllAsJson() =>
      const JsonEncoder.withIndent('  ').convert(backupData()
        ..remove('medicine')
        ..remove('personal'));

  Future<String?> restore(Map<String, dynamic> data, BumpAppState expected) =>
      _sync(() async {
        if (!identical(state, expected)) {
          throw const SyncFailure('本机记录有变更，请重新恢复');
        }
        final shared = _decode(data);
        final c = data['config'] as Map<String, dynamic>;
        final cfg = PregnancyConfig.fromJson({
          ...shared.config.toJson(),
          for (final k in [
            'nickname',
            'role',
            'darkMode',
            'hospitalName',
            'hospitalPhone',
            'partnerPhone',
            'bloodType',
            'allergies'
          ])
            if (c.containsKey(k)) k: c[k],
          'isInitialized': true,
        });
        final today = _dateKey(DateTime.now());
        final sameDay = data['todayDateKey'] == today;
        final restored = shared.copyWith(
            personal: {
              ...Map<String, dynamic>.from(data['personal'] ?? state.personal),
              'lock': state.personal['lock'],
              'backupDate': state.personal['backupDate'],
              'autoFamily': false
            },
            medicine: PillBox.fromJson(data['medicine']),
            config: cfg,
            todayDateKey: today,
            todayHabits: sameDay
                ? Map<String, bool>.from(data['todayHabits'])
                : _defaultHabits(),
            todayMoods: sameDay ? List<String>.from(data['todayMoods']) : []);
        final old = (_scope, _revision, _undo, _ancestor);
        _ancestor = null;
        _scope = null;
        _revision = 0;
        _undo = null;
        state = restored;
        try {
          await _persist();
          await Reminders.sync(restored.medicine);
          await scheduleVisits();
        } catch (_) {
          if (identical(state.config, restored.config)) {
            _scope = old.$1;
            _revision = old.$2;
            _undo = old.$3;
            _ancestor = old.$4;
            state = expected;
          }
          rethrow;
        }
      });
}

final storeProvider = Provider<RecordStore>((ref) {
  final store = JournalStore();
  ref.onDispose(store.close);
  return store;
});

final bumpAppProvider = StateNotifierProvider<BumpAppNotifier, BumpAppState>(
  (ref) => BumpAppNotifier(store: ref.watch(storeProvider)),
);
