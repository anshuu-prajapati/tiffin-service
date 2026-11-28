import '../core/format.dart';

class Subscription {
  Subscription({
    required this.id,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.deliveryAddress,
    this.deliveryInstructions,
    required this.totalAmount,
    this.pausedOn,
    this.cancelReason,
    this.renewedFromId,
    required this.planId,
    required this.planName,
    required this.mealType,
    required this.mealsPerDay,
    required this.pricePerDay,
    required this.customerName,
    required this.customerEmail,
  });

  final int id;
  final String status;
  final DateTime startDate;
  final DateTime endDate;
  final String deliveryAddress;
  final String? deliveryInstructions;
  final double totalAmount;
  final DateTime? pausedOn;
  final String? cancelReason;
  final int? renewedFromId;
  final int planId;
  final String planName;
  final String mealType;
  final int mealsPerDay;
  final double pricePerDay;
  final String customerName;
  final String customerEmail;

  int get totalDays => endDate.difference(startDate).inDays + 1;

  factory Subscription.fromJson(Map<String, dynamic> j) {
    final plan = j['plan'] as Map<String, dynamic>;
    final user = j['user'] as Map<String, dynamic>;
    return Subscription(
      id: j['id'] as int,
      status: j['status'] as String,
      startDate: DateTime.parse(j['start_date'] as String),
      endDate: DateTime.parse(j['end_date'] as String),
      deliveryAddress: j['delivery_address'] as String,
      deliveryInstructions: j['delivery_instructions'] as String?,
      totalAmount: toDouble(j['total_amount']),
      pausedOn: parseDate(j['paused_on']),
      cancelReason: j['cancel_reason'] as String?,
      renewedFromId: j['renewed_from_id'] as int?,
      planId: plan['id'] as int,
      planName: plan['name'] as String,
      mealType: plan['meal_type'] as String,
      mealsPerDay: plan['meals_per_day'] as int,
      pricePerDay: toDouble(plan['price_per_day']),
      customerName: user['full_name'] as String,
      customerEmail: user['email'] as String,
    );
  }
}
