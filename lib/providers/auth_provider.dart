import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// in AuthProvider

class AuthProvider extends ChangeNotifier {
  String? username;
  bool isLoading = false;
  bool isLoggedIn = false;
  String? error;

  Future<bool> login({required String username, required String password}) =>
      _submit('login', {'username': username, 'password': password});

  Future<bool> register({
    required String username,
    required String email,
    required String password,
  }) =>
      _submit('register', {
        'username': username,
        'email': email,
        'password': password,
      });

  Future<bool> _submit(String path, Map<String, String> body) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final res = await http.post(
        Uri.parse('${Constants.user}$path'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        username = body['username'];
        await (await SharedPreferences.getInstance()).setString('username', username!);
        isLoggedIn = true;
      } else {
        error = (jsonDecode(res.body) as Map)['error']?.toString() ??
            'Failed (${res.statusCode})';
      }
    } catch (_) {
      error = 'Network error';
    }

    isLoading = false;
    notifyListeners();
    return isLoggedIn;
  }
  Future<void> load() async {
    username = (await SharedPreferences.getInstance()).getString('username');
    isLoggedIn = username != null;
    notifyListeners();
  }

  Future<void> logout() async {
    await (await SharedPreferences.getInstance()).remove('username');
    username = null;
    isLoggedIn = false;
    notifyListeners();
  }
}
