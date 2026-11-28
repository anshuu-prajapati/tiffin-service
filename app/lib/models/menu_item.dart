class MenuItem {
  MenuItem({
    required this.id,
    required this.planId,
    required this.dayOfWeek,
    required this.mealSlot,
    required this.name,
    this.description,
    required this.isVeg,
  });

  final int id;
  final int planId;
  final int dayOfWeek; // 0 = Monday
  final String mealSlot;
  final String name;
  final String? description;
  final bool isVeg;

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'] as int,
        planId: j['plan_id'] as int,
        dayOfWeek: j['day_of_week'] as int,
        mealSlot: j['meal_slot'] as String,
        name: j['name'] as String,
        description: j['description'] as String?,
        isVeg: j['is_veg'] as bool,
      );
}
