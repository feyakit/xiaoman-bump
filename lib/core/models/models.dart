import 'package:uuid/uuid.dart';

class PregnancyConfig {
  static bool validCode(String value) => RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
      .hasMatch(value);
  final bool isInitialized;
  final String role; // 'mom' | 'dad'
  final String nickname;
  final String babyNickname;
  final DateTime lmpDate;
  final DateTime dueDate;
  final int cycleLengthDays;
  final double? preHeightCm;
  final double? preWeightKg;
  final String inviteCode;
  final bool darkMode;
  final String aiBaseUrl;
  final String aiApiKey;
  final String aiModel;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String hospitalName;
  final String hospitalPhone;
  final String partnerPhone;
  final String bloodType;
  final String allergies;

  static const String defaultAiBaseUrl = String.fromEnvironment(
    'DEFAULT_AI_BASE_URL',
    defaultValue: 'https://api.openai.com/v1',
  );
  static const String defaultAiApiKey = String.fromEnvironment(
    'DEFAULT_AI_API_KEY',
    defaultValue: '',
  );
  static const String defaultAiModel = String.fromEnvironment(
    'DEFAULT_AI_MODEL',
    defaultValue: 'gpt-4o-mini',
  );

  const PregnancyConfig({
    this.isInitialized = false,
    this.role = 'mom',
    this.nickname = '准妈妈',
    this.babyNickname = '小宝贝',
    required this.lmpDate,
    required this.dueDate,
    this.cycleLengthDays = 28,
    this.preHeightCm,
    this.preWeightKg,
    this.inviteCode = '',
    this.darkMode = false,
    this.aiBaseUrl = defaultAiBaseUrl,
    this.aiApiKey = defaultAiApiKey,
    this.aiModel = defaultAiModel,
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.hospitalName = '',
    this.hospitalPhone = '',
    this.partnerPhone = '',
    this.bloodType = '',
    this.allergies = '无',
  });

  factory PregnancyConfig.initial() {
    final now = DateTime.now();
    final lmp = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 120));
    final due = lmp.add(const Duration(days: 280));
    return PregnancyConfig(
        lmpDate: lmp, dueDate: due, inviteCode: const Uuid().v4());
  }

  static const int minCycleLengthDays = 21;
  static const int maxCycleLengthDays = 45;
  static const int defaultCycleLengthDays = 28;

  static int clampCycleLength(int days) =>
      days.clamp(minCycleLengthDays, maxCycleLengthDays);

  static DateTime calcDueDate(DateTime lmp,
      {int cycleLengthDays = defaultCycleLengthDays}) {
    final shift = clampCycleLength(cycleLengthDays) - defaultCycleLengthDays;
    return DateTime(lmp.year, lmp.month, lmp.day + 280 + shift);
  }

  static DateTime calcLmpDate(DateTime due,
      {int cycleLengthDays = defaultCycleLengthDays}) {
    final shift = clampCycleLength(cycleLengthDays) - defaultCycleLengthDays;
    return DateTime(due.year, due.month, due.day - 280 - shift);
  }

  /// 按标准 280 天孕期折算的有效起算日（= 预产期 - 280 天），
  /// 同时兼容非 28 天月经周期校正与 B 超手调预产期。
  DateTime get effectiveLmpDate =>
      DateTime(dueDate.year, dueDate.month, dueDate.day - 280);

  int gestationalDaysAt(DateTime now) {
    final start = DateTime.utc(dueDate.year, dueDate.month, dueDate.day)
        .subtract(const Duration(days: 280));
    final current = DateTime.utc(now.year, now.month, now.day);
    return current.difference(start).inDays.clamp(0, 300);
  }

  int get gestationalDays => gestationalDaysAt(DateTime.now());

  int get currentWeek => gestationalDays ~/ 7;
  int get currentDayRemainder => gestationalDays % 7;

  int get daysRemaining {
    final today = DateTime.now();
    final target = DateTime.utc(dueDate.year, dueDate.month, dueDate.day);
    final current = DateTime.utc(today.year, today.month, today.day);
    return target.difference(current).inDays.clamp(0, 280);
  }

  double get progress => (gestationalDays / 280.0).clamp(0.0, 1.0);

  double? get preBmi {
    if (preHeightCm == null || preWeightKg == null || preHeightCm! <= 0) {
      return null;
    }
    final m = preHeightCm! / 100.0;
    return preWeightKg! / (m * m);
  }

  /// IOM 推荐的整个孕期增重区间 (kg)
  (double, double) get recommendedTotalWeightGain {
    final bmi = preBmi;
    if (bmi == null) return (11.5, 16.0);
    if (bmi < 18.5) return (12.5, 18.0);
    if (bmi < 25.0) return (11.5, 16.0);
    if (bmi < 30.0) return (7.0, 11.5);
    return (5.0, 9.0);
  }

  PregnancyConfig copyWith({
    bool? isInitialized,
    String? role,
    String? nickname,
    String? babyNickname,
    DateTime? lmpDate,
    DateTime? dueDate,
    int? cycleLengthDays,
    double? preHeightCm,
    double? preWeightKg,
    String? inviteCode,
    bool? darkMode,
    String? aiBaseUrl,
    String? aiApiKey,
    String? aiModel,
    String? supabaseUrl,
    String? supabaseAnonKey,
    String? hospitalName,
    String? hospitalPhone,
    String? partnerPhone,
    String? bloodType,
    String? allergies,
  }) {
    return PregnancyConfig(
      isInitialized: isInitialized ?? this.isInitialized,
      role: role ?? this.role,
      nickname: nickname ?? this.nickname,
      babyNickname: babyNickname ?? this.babyNickname,
      lmpDate: lmpDate ?? this.lmpDate,
      dueDate: dueDate ?? this.dueDate,
      cycleLengthDays: cycleLengthDays != null
          ? clampCycleLength(cycleLengthDays)
          : this.cycleLengthDays,
      preHeightCm: preHeightCm ?? this.preHeightCm,
      preWeightKg: preWeightKg ?? this.preWeightKg,
      inviteCode: inviteCode ?? this.inviteCode,
      darkMode: darkMode ?? this.darkMode,
      aiBaseUrl: aiBaseUrl ?? this.aiBaseUrl,
      aiApiKey: aiApiKey ?? this.aiApiKey,
      aiModel: aiModel ?? this.aiModel,
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      hospitalName: hospitalName ?? this.hospitalName,
      hospitalPhone: hospitalPhone ?? this.hospitalPhone,
      partnerPhone: partnerPhone ?? this.partnerPhone,
      bloodType: bloodType ?? this.bloodType,
      allergies: allergies ?? this.allergies,
    );
  }

  Map<String, dynamic> toJson() => {
        'isInitialized': isInitialized,
        'role': role,
        'nickname': nickname,
        'babyNickname': babyNickname,
        'lmpDate': lmpDate.toIso8601String(),
        'dueDate': dueDate.toIso8601String(),
        'cycleLengthDays': cycleLengthDays,
        'preHeightCm': preHeightCm,
        'preWeightKg': preWeightKg,
        'inviteCode': inviteCode,
        'darkMode': darkMode,
        'aiBaseUrl': aiBaseUrl,
        'aiApiKey': aiApiKey,
        'aiModel': aiModel,
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
        'hospitalName': hospitalName,
        'hospitalPhone': hospitalPhone,
        'partnerPhone': partnerPhone,
        'bloodType': bloodType,
        'allergies': allergies,
      };

  factory PregnancyConfig.fromJson(Map<String, dynamic> json) {
    final fallback = PregnancyConfig.initial();
    final savedKey = (json['aiApiKey'] as String? ?? '').trim();
    final useBuildAiDefaults = savedKey.isEmpty && defaultAiApiKey.isNotEmpty;
    return PregnancyConfig(
      isInitialized: json['isInitialized'] as bool? ?? false,
      role: json['role'] as String? ?? 'mom',
      nickname: json['nickname'] as String? ?? '准妈妈',
      babyNickname: json['babyNickname'] as String? ?? '小宝贝',
      lmpDate: json['lmpDate'] != null
          ? DateTime.parse(json['lmpDate'] as String)
          : fallback.lmpDate,
      dueDate: json['dueDate'] != null
          ? DateTime.parse(json['dueDate'] as String)
          : fallback.dueDate,
      cycleLengthDays: clampCycleLength(
          (json['cycleLengthDays'] as num?)?.toInt() ?? defaultCycleLengthDays),
      preHeightCm: (json['preHeightCm'] as num?)?.toDouble(),
      preWeightKg: (json['preWeightKg'] as num?)?.toDouble(),
      inviteCode: validCode(json['inviteCode'] as String? ?? '')
          ? json['inviteCode'] as String
          : fallback.inviteCode,
      darkMode: json['darkMode'] as bool? ?? false,
      aiBaseUrl: useBuildAiDefaults
          ? defaultAiBaseUrl
          : (json['aiBaseUrl'] as String? ?? defaultAiBaseUrl),
      aiApiKey: useBuildAiDefaults ? defaultAiApiKey : savedKey,
      aiModel: useBuildAiDefaults
          ? defaultAiModel
          : (json['aiModel'] as String? ?? defaultAiModel),
      supabaseUrl: json['supabaseUrl'] as String? ?? '',
      supabaseAnonKey: json['supabaseAnonKey'] as String? ?? '',
      hospitalName: json['hospitalName'] as String? ?? '',
      hospitalPhone: json['hospitalPhone'] as String? ?? '',
      partnerPhone: json['partnerPhone'] as String? ?? '',
      bloodType: json['bloodType'] as String? ?? '',
      allergies: json['allergies'] as String? ?? '无',
    );
  }
}

class KickSession {
  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final int effectiveCount;
  final int totalTaps;
  final List<DateTime> tapTimestamps;

  const KickSession({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.effectiveCount,
    required this.totalTaps,
    required this.tapTimestamps,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'effectiveCount': effectiveCount,
        'totalTaps': totalTaps,
        'tapTimestamps': tapTimestamps.map((e) => e.toIso8601String()).toList(),
      };

  factory KickSession.fromJson(Map<String, dynamic> json) => KickSession(
        id: json['id'] as String,
        startTime: DateTime.parse(json['startTime'] as String),
        endTime: DateTime.parse(json['endTime'] as String),
        effectiveCount: json['effectiveCount'] as int,
        totalTaps: json['totalTaps'] as int,
        tapTimestamps: (json['tapTimestamps'] as List<dynamic>? ?? [])
            .map((e) => DateTime.parse(e as String))
            .toList(),
      );
}

class ContractionLog {
  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSec;
  final int? intervalSec;
  final String intensity; // mild | moderate | strong

  const ContractionLog({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.durationSec,
    this.intervalSec,
    this.intensity = 'moderate',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'durationSec': durationSec,
        'intervalSec': intervalSec,
        'intensity': intensity,
      };

  factory ContractionLog.fromJson(Map<String, dynamic> json) => ContractionLog(
        id: json['id'] as String,
        startTime: DateTime.parse(json['startTime'] as String),
        endTime: DateTime.parse(json['endTime'] as String),
        durationSec: json['durationSec'] as int,
        intervalSec: json['intervalSec'] as int?,
        intensity: json['intensity'] as String? ?? 'moderate',
      );
}

class HealthMetric {
  final String id;
  final String metricType; // weight | blood_sugar | blood_pressure
  final double valuePrimary;
  final double? valueSecondary;
  final String? tag;
  final DateTime recordedAt;
  final String? note;

  const HealthMetric({
    required this.id,
    required this.metricType,
    required this.valuePrimary,
    this.valueSecondary,
    this.tag,
    required this.recordedAt,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'metricType': metricType,
        'valuePrimary': valuePrimary,
        'valueSecondary': valueSecondary,
        'tag': tag,
        'recordedAt': recordedAt.toIso8601String(),
        'note': note,
      };

  factory HealthMetric.fromJson(Map<String, dynamic> json) => HealthMetric(
        id: json['id'] as String,
        metricType: json['metricType'] as String,
        valuePrimary: (json['valuePrimary'] as num).toDouble(),
        valueSecondary: (json['valueSecondary'] as num?)?.toDouble(),
        tag: json['tag'] as String?,
        recordedAt: DateTime.parse(json['recordedAt'] as String),
        note: json['note'] as String?,
      );
}

class CheckupItem {
  final String id;
  final int weekNumber;
  final String? milestoneId;
  final String title;
  final String description;
  final DateTime? scheduledDate;
  final bool isCompleted;
  final List<String> reportImagePaths;
  final String? aiAnalysis;
  final String? analysisSource;
  bool get matchesReport => analysisSource != null && analysisSource == reportImagePaths.lastOrNull;
  final String? note;

  const CheckupItem({
    required this.id,
    required this.weekNumber,
    this.milestoneId,
    required this.title,
    required this.description,
    this.scheduledDate,
    this.isCompleted = false,
    this.reportImagePaths = const [],
    this.aiAnalysis,
    this.analysisSource,
    this.note,
  });

  CheckupItem copyWith({
    int? weekNumber,
    String? title,
    String? description,
    DateTime? scheduledDate,
    bool? isCompleted,
    List<String>? reportImagePaths,
    String? aiAnalysis,
    String? analysisSource,
    String? note,
  }) {
    return CheckupItem(
      id: id,
      milestoneId: milestoneId,
      weekNumber: weekNumber ?? this.weekNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      isCompleted: isCompleted ?? this.isCompleted,
      reportImagePaths: reportImagePaths ?? this.reportImagePaths,
      aiAnalysis: aiAnalysis ?? this.aiAnalysis,
      analysisSource: aiAnalysis == null ? this.analysisSource : analysisSource,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (milestoneId != null) 'milestoneId': milestoneId,
        'weekNumber': weekNumber,
        'title': title,
        'description': description,
        'scheduledDate': scheduledDate?.toIso8601String(),
        'isCompleted': isCompleted,
        'reportImagePaths': reportImagePaths,
        'aiAnalysis': aiAnalysis,
        // Paths change during encrypted backup restore and family sync.
        if (analysisSource != null && reportImagePaths.contains(analysisSource))
          'analysisImageIndex': reportImagePaths.lastIndexOf(analysisSource!),
        'note': note,
      };

  factory CheckupItem.fromJson(Map<String, dynamic> json) => CheckupItem(
        id: json['id'] as String,
        milestoneId: json['milestoneId'] as String?,
        weekNumber: json['weekNumber'] as int,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        scheduledDate: json['scheduledDate'] != null
            ? DateTime.parse(json['scheduledDate'] as String)
            : null,
        isCompleted: json['isCompleted'] as bool? ?? false,
        reportImagePaths: (json['reportImagePaths'] as List<dynamic>? ?? [])
            .map((e) => e as String)
            .toList(),
        aiAnalysis: json['aiAnalysis'] as String?,
        analysisSource: switch (json['analysisImageIndex']) {
          final int i when i >= 0 =>
            (json['reportImagePaths'] as List?)?.elementAtOrNull(i) as String?,
          _ => null,
        },
        note: json['note'] as String?,
      );
}

class ChecklistItem {
  final String id;
  final String category; // mom | baby | docs | dad
  final String title;
  final int quantity;
  final bool isChecked;
  final String? note;

  const ChecklistItem({
    required this.id,
    required this.category,
    required this.title,
    this.quantity = 1,
    this.isChecked = false,
    this.note,
  });

  ChecklistItem copyWith({
    String? category,
    String? title,
    int? quantity,
    bool? isChecked,
    String? note,
  }) {
    return ChecklistItem(
      id: id,
      category: category ?? this.category,
      title: title ?? this.title,
      quantity: quantity ?? this.quantity,
      isChecked: isChecked ?? this.isChecked,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'title': title,
        'quantity': quantity,
        'isChecked': isChecked,
        'note': note,
      };

  factory ChecklistItem.fromJson(Map<String, dynamic> json) => ChecklistItem(
        id: json['id'] as String,
        category: json['category'] as String,
        title: json['title'] as String,
        quantity: json['quantity'] as int? ?? 1,
        isChecked: json['isChecked'] as bool? ?? false,
        note: json['note'] as String?,
      );
}

class DiaryEntry {
  final String id;
  final int weekNumber;
  final String authorRole;
  final String content;
  final List<String> imagePaths;
  final DateTime createdAt;

  const DiaryEntry({
    required this.id,
    required this.weekNumber,
    required this.authorRole,
    required this.content,
    this.imagePaths = const [],
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'weekNumber': weekNumber,
        'authorRole': authorRole,
        'content': content,
        'imagePaths': imagePaths,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'] as String,
        weekNumber: json['weekNumber'] as int,
        authorRole: json['authorRole'] as String? ?? 'mom',
        content: json['content'] as String,
        imagePaths: (json['imagePaths'] as List<dynamic>? ?? [])
            .map((e) => e as String)
            .toList(),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class ChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;

  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String? ?? const Uuid().v4(),
        isUser: json['isUser'] as bool? ?? false,
        text: json['text'] as String? ?? '',
        timestamp: json['timestamp'] != null
            ? DateTime.parse(json['timestamp'] as String)
            : DateTime.now(),
      );
}
