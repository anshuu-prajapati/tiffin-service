import '../core/format.dart';

const deliveryStatuses = ['scheduled', 'out_for_delivery', 'delivered', 'missed', 'skipped', 'cancelled'];

class Delivery {
  Delivery({
    required this.id,
    required this.subscriptionId,
    required this.deliveryDate,
    required this.mealSlot,
    required this.status,
    this.notes,
    this.deliveredAt,
  });

  final int id;
  final int subscriptionId;
  final DateTime deliveryDate;
  final String mealSlot;
  final String status;
  final String? notes;
  final DateTime? deliveredAt;

  factory Delivery.fromJson(Map<String, dynamic> j) => Delivery(
        id: j['id'] as int,
        subscriptionId: j['subscription_id'] as int,
        deliveryDate: DateTime.parse(j['delivery_date'] as String),
        mealSlot: j['meal_slot'] as String,
        status: j['status'] as String,
        notes: j['notes'] as String?,
        deliveredAt: parseDate(j['delivered_at'])?.toLocal(),
      );
}
