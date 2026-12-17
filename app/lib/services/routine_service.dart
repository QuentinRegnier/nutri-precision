import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class MealRoutine {
  final String id; // 'morning' | 'lunch' | 'dinner'
  final String slotLabel;
  final int hour;
  final int minute;

  /// Rappel automatique de saisie (indépendant d'une routine de plat).
  final bool reminderEnabled;

  /// Routine habituelle (facultative : produit ou recette associé).
  final bool routineEnabled;
  final String? productId;
  final String? recipeId;
  final String label;
  final String imageUrl;
  final double weightGrams;
  final double servings;

  const MealRoutine({
    required this.id,
    required this.slotLabel,
    required this.hour,
    required this.minute,
    this.reminderEnabled = true,
    this.routineEnabled = false,
    this.productId,
    this.recipeId,
    this.label = '',
    this.imageUrl = '',
    this.weightGrams = 100,
    this.servings = 1,
  });

  bool get isRecipe => recipeId != null && recipeId!.isNotEmpty;
  bool get hasPreset => isRecipe || (productId != null && productId!.isNotEmpty);
  bool get enabled => routineEnabled;

  MealRoutine copyWith({
    int? hour,
    int? minute,
    bool? reminderEnabled,
    bool? routineEnabled,
    String? productId,
    String? recipeId,
    bool clearPreset = false,
    String? label,
    String? imageUrl,
    double? weightGrams,
    double? servings,
  }) =>
      MealRoutine(
        id: id,
        slotLabel: slotLabel,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
        routineEnabled: routineEnabled ?? this.routineEnabled,
        productId: clearPreset ? null : (productId ?? this.productId),
        recipeId: clearPreset ? null : (recipeId ?? this.recipeId),
        label: clearPreset ? '' : (label ?? this.label),
        imageUrl: clearPreset ? '' : (imageUrl ?? this.imageUrl),
        weightGrams: weightGrams ?? this.weightGrams,
        servings: servings ?? this.servings,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'slot_label': slotLabel,
        'hour': hour,
        'minute': minute,
        'reminder_enabled': reminderEnabled,
        'routine_enabled': routineEnabled,
        'product_id': productId,
        'recipe_id': recipeId,
        'label': label,
        'image_url': imageUrl,
        'weight_grams': weightGrams,
        'servings': servings,
      };

  factory MealRoutine.fromJson(Map<String, dynamic> j) => MealRoutine(
        id: (j['id'] ?? 'morning') as String,
        slotLabel: (j['slot_label'] ?? 'Matin') as String,
        hour: ((j['hour'] ?? 8) as num).toInt(),
        minute: ((j['minute'] ?? 0) as num).toInt(),
        reminderEnabled: (j['reminder_enabled'] ?? true) as bool,
        routineEnabled: (j['routine_enabled'] ?? j['enabled'] ?? false) as bool,
        productId: j['product_id'] as String?,
        recipeId: j['recipe_id'] as String?,
        label: (j['label'] ?? '') as String,
        imageUrl: (j['image_url'] ?? '') as String,
        weightGrams: ((j['weight_grams'] ?? 100) as num).toDouble(),
        servings: ((j['servings'] ?? 1) as num).toDouble(),
      );
}

class RoutineService {
  static const _prefsKey = 'meal_routines_v2';
  static const _globalReminderKey = 'meal_reminders_global_enabled';

  final FlutterLocalNotificationsPlugin _notifs = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _defaults = [
    MealRoutine(id: 'morning', slotLabel: 'Matin', hour: 8, minute: 0, reminderEnabled: true),
    MealRoutine(id: 'lunch', slotLabel: 'Midi', hour: 12, minute: 30, reminderEnabled: true),
    MealRoutine(id: 'dinner', slotLabel: 'Soir', hour: 20, minute: 0, reminderEnabled: true),
  ];

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    const settings = InitializationSettings(
      iOS: DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      ),
    );
    await _notifs.initialize(settings);
    _initialized = true;
  }

  Future<bool> loadGlobalRemindersEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_globalReminderKey) ?? true;
  }

  Future<void> saveGlobalRemindersEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_globalReminderKey, enabled);
    final list = await loadRoutines();
    await saveAndScheduleRoutines(list, globalReminders: enabled);
  }

  Future<List<MealRoutine>> loadRoutines() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return List.of(_defaults);
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .map((e) => MealRoutine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return List.of(_defaults);
    }
  }

  Future<void> saveAndScheduleRoutines(
    List<MealRoutine> routines, {
    bool? globalReminders,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(routines.map((r) => r.toJson()).toList()),
    );
    final allRemindersOn = globalReminders ?? (prefs.getBool(_globalReminderKey) ?? true);
    if (globalReminders != null) {
      await prefs.setBool(_globalReminderKey, globalReminders);
    }

    await _notifs.cancelAll();
    if (!allRemindersOn) return;

    for (int i = 0; i < routines.length; i++) {
      final r = routines[i];
      if (!r.reminderEnabled) continue;

      final now = DateTime.now();
      var scheduledLocal = DateTime(now.year, now.month, now.day, r.hour, r.minute);
      if (scheduledLocal.isBefore(now)) {
        scheduledLocal = scheduledLocal.add(const Duration(days: 1));
      }
      final tzDate = tz.TZDateTime.from(scheduledLocal, tz.local);

      final title = (r.routineEnabled && r.hasPreset)
          ? 'Routine ${r.slotLabel}'
          : 'Rappel ${r.slotLabel}';
      final body = (r.routineEnabled && r.hasPreset)
          ? 'As-tu mangé : ${r.label} ?'
          : 'Pense à enregistrer ton repas (${r.slotLabel.toLowerCase()}).';

      await _notifs.zonedSchedule(
        100 + i,
        title,
        body,
        tzDate,
        const NotificationDetails(
          iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }
    String _dismissedKey(String routineId) {
    final now = DateTime.now();
    final day =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return 'routine_dismissed_${routineId}_$day';
  }

  Future<bool> isDismissedToday(String routineId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_dismissedKey(routineId)) ?? false;
  }

  Future<void> markDismissedToday(String routineId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dismissedKey(routineId), true);
  }
}
