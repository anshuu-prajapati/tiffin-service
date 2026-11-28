import '../core/api_client.dart';
import '../models/menu_item.dart';
import '../models/plan.dart';

List<Map<String, dynamic>> _list(dynamic data) => (data as List).cast<Map<String, dynamic>>();

class TiffinService {
  static Future<List<TiffinPlan>> plans({String? search, bool includeInactive = false}) async {
    final data = await api.get('/tiffin/plans', query: {
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (includeInactive) 'include_inactive': 'true',
    });
    return _list(data).map(TiffinPlan.fromJson).toList();
  }

  static Future<TiffinPlan> plan(int id) async =>
      TiffinPlan.fromJson(await api.get('/tiffin/plans/$id') as Map<String, dynamic>);

  static Future<TiffinPlan> createPlan(Map<String, dynamic> body) async =>
      TiffinPlan.fromJson(await api.post('/tiffin/plans', body) as Map<String, dynamic>);

  static Future<TiffinPlan> updatePlan(int id, Map<String, dynamic> body) async =>
      TiffinPlan.fromJson(await api.patch('/tiffin/plans/$id', body) as Map<String, dynamic>);

  static Future<TiffinPlan> deactivatePlan(int id) async =>
      TiffinPlan.fromJson(await api.patch('/tiffin/plans/$id/deactivate') as Map<String, dynamic>);

  static Future<TiffinPlan> activatePlan(int id) => updatePlan(id, {'is_active': true});

  static Future<List<MenuItem>> menu(int planId) async =>
      _list(await api.get('/tiffin/plans/$planId/menu')).map(MenuItem.fromJson).toList();

  static Future<MenuItem> createMenuItem(Map<String, dynamic> body) async =>
      MenuItem.fromJson(await api.post('/tiffin/menu', body) as Map<String, dynamic>);

  static Future<MenuItem> updateMenuItem(int id, Map<String, dynamic> body) async =>
      MenuItem.fromJson(await api.patch('/tiffin/menu/$id', body) as Map<String, dynamic>);

  static Future<void> deleteMenuItem(int id) => api.delete('/tiffin/menu/$id');
}
