import '../core/api_client.dart';
import '../core/format.dart';
import '../models/delivery.dart';
import '../models/subscription.dart';

class SubscriptionService {
  static Subscription _one(dynamic d) => Subscription.fromJson(d as Map<String, dynamic>);
  static List<Delivery> _deliveries(dynamic d) =>
      (d as List).map((e) => Delivery.fromJson(e as Map<String, dynamic>)).toList();

  static Future<List<Subscription>> list({String? status}) async {
    final data = await api.get('/subscriptions/', query: {if (status != null) 'status': status});
    return (data as List).map(_one).toList();
  }

  static Future<Subscription> get(int id) async => _one(await api.get('/subscriptions/$id'));

  static Future<Subscription> create({
    required int planId,
    required DateTime startDate,
    required String address,
    String? instructions,
  }) async =>
      _one(await api.post('/subscriptions/', {
        'plan_id': planId,
        'start_date': apiDate(startDate),
        'delivery_address': address,
        if (instructions != null && instructions.isNotEmpty) 'delivery_instructions': instructions,
      }));

  static Future<Subscription> confirm(int id) async =>
      _one(await api.patch('/subscriptions/$id/confirm'));

  static Future<Subscription> cancel(int id, {String? reason}) async => _one(await api.patch(
      '/subscriptions/$id/cancel', {if (reason != null && reason.isNotEmpty) 'reason': reason}));

  static Future<Subscription> pause(int id) async => _one(await api.patch('/subscriptions/$id/pause'));

  static Future<Subscription> resume(int id) async =>
      _one(await api.patch('/subscriptions/$id/resume'));

  static Future<Subscription> renew(int id) async => _one(await api.post('/subscriptions/$id/renew'));

  static Future<List<Delivery>> deliveries(int id) async =>
      _deliveries(await api.get('/subscriptions/$id/deliveries'));

  static Future<List<Delivery>> schedule(
    int id, {
    required DateTime from,
    DateTime? until,
    required String slot,
    String? notes,
  }) async =>
      _deliveries(await api.post('/subscriptions/$id/deliveries', {
        'delivery_date': apiDate(from),
        if (until != null) 'until_date': apiDate(until),
        'meal_slot': slot,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      }));

  static Future<Delivery> updateDelivery(int subId, int deliveryId, String status) async =>
      Delivery.fromJson(await api.patch('/subscriptions/$subId/deliveries/$deliveryId',
          {'status': status}) as Map<String, dynamic>);
}
