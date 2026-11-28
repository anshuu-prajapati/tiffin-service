import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import 'api_client.dart';

/// Holds the signed-in user and JWT; persists the token across launches.
class Session extends ChangeNotifier {
  Session._() {
    api.onUnauthorized = logout;
  }
  static final instance = Session._();
  static const _key = 'auth_token';

  AppUser? user;
  bool ready = false;

  bool get isAdmin => user?.isAdmin ?? false;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_key);
    if (token != null) {
      api.token = token;
      try {
        user = AppUser.fromJson(await api.get('/auth/me') as Map<String, dynamic>);
      } catch (_) {
        api.token = null;
        user = null;
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> login(String email, String password) =>
      _signIn(api.post('/auth/login', {'email': email, 'password': password}));

  Future<void> register(String name, String email, String password, String? phone) =>
      _signIn(api.post('/auth/register', {
        'full_name': name,
        'email': email,
        'password': password,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      }));

  Future<void> _signIn(Future<dynamic> request) async {
    final data = await request as Map<String, dynamic>;
    final token = data['access_token'] as String;
    api.token = token;
    user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null;
    user = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

final session = Session.instance;
