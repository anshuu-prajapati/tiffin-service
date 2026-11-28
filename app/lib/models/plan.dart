import '../core/format.dart';

class TiffinPlan {
  TiffinPlan({
    required this.id,
    required this.name,
    this.description,
    required this.mealType,
    required this.mealsPerDay,
    required this.pricePerDay,
    required this.durationDays,
    required this.isActive,
  });

  final int id;
  final String name;
  final String? description;
  final String mealType;
  final int mealsPerDay;
  final double pricePerDay;
  final int durationDays;
  final bool isActive;

  double get totalPrice => pricePerDay * durationDays;

  factory TiffinPlan.fromJson(Map<String, dynamic> j) => TiffinPlan(
        id: j['id'] as int,
        name: j['name'] as String,
        description: j['description'] as String?,
        mealType: j['meal_type'] as String,
        mealsPerDay: j['meals_per_day'] as int,
        pricePerDay: toDouble(j['price_per_day']),
        durationDays: j['duration_days'] as int,
        isActive: (j['is_active'] as bool?) ?? true,
      );
}
