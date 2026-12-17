import 'package:flutter/services.dart';
import '../domain/models.dart';

class BodyMetricsProfile {
  final double? heightCm;
  final double? weightKg;
  final String? sex;

  const BodyMetricsProfile({this.heightCm, this.weightKg, this.sex});
}

class HealthService {
  static const _channel = MethodChannel('com.nutriprecision/healthkit');

  Future<bool> requestPermissions() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermissions') ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> pushConsumptionLog(ConsumptionLog log) async {
    final m = log.macros;
    await _channel.invokeMethod('writeNutrition', {
      'timestamp_ms': log.consumedAt.millisecondsSinceEpoch.toDouble(),
      'label': log.label,
      'kcal': m.kcal,
      'proteins': m.proteins,
      'carbs': m.carbs,
      'sugars': m.sugars,
      'fats': m.fats,
      'saturated_fats': m.saturatedFats,
      'fibers': m.fibers,
      'sodium_g': m.salt / 2.5,
    });
  }

  Future<BodyMetricsProfile> readBodyMetrics() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('readBodyMetrics') ?? {};
      return BodyMetricsProfile(
        heightCm: map['height_cm'] != null ? ((map['height_cm']) as num).toDouble() : null,
        weightKg: map['weight_kg'] != null ? ((map['weight_kg']) as num).toDouble() : null,
        sex: map['sex'] as String?,
      );
    } on PlatformException {
      return const BodyMetricsProfile();
    }
  }

  Future<void> writeBodyMetrics({double? heightCm, double? weightKg}) async {
    await _channel.invokeMethod('writeBodyMetrics', {
      if (heightCm != null) 'height_cm': heightCm,
      if (weightKg != null) 'weight_kg': weightKg,
    });
  }
}
