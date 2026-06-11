import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/user.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  static const String _rememberMeKey = 'remember_me';
  static const String _emailKey = 'saved_email';
  static const String _passwordKey = 'saved_password';

  Future<User?> login(String email, String password, {bool rememberMe = false}) async {
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.backendBaseUrl}/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final userData = data['user'];
        
        final user = User(
          id: userData['id'],
          email: userData['email'],
          name: userData['username'] ?? userData['full_name'] ?? email.split('@')[0],
        );

        // Save token
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_tokenKey, data['access_token']);
        await prefs.setString(_userKey, jsonEncode(userData));

        // Save credentials if remember me is checked
        if (rememberMe) {
          await prefs.setBool(_rememberMeKey, true);
          await prefs.setString(_emailKey, email);
          await prefs.setString(_passwordKey, password);
        } else {
          await prefs.remove(_rememberMeKey);
          await prefs.remove(_emailKey);
          await prefs.remove(_passwordKey);
        }

        return user;
      } else {
        final message = _parseErrorResponse(response.body, 'Login failed');
        throw Exception(message);
      }
    } catch (e) {
      print('Login error: $e');
      return null;
    }
  }

  Future<User?> register(String email, String username, String password, {String? fullName}) async {
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.backendBaseUrl}/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'username': username,
          'password': password,
          if (fullName != null && fullName.isNotEmpty) 'full_name': fullName,
        }),
      );

      if (response.statusCode == 201) {
        final userData = jsonDecode(response.body);
        
        final user = User(
          id: userData['id'],
          email: userData['email'],
          name: userData['username'] ?? userData['full_name'] ?? email.split('@')[0],
        );

        // Auto-login after registration
        final loginResult = await login(email, password);
        return loginResult;
      } else {
        final message = _parseErrorResponse(response.body, 'Registration failed');
        throw Exception(message);
      }
    } catch (e) {
      print('Registration error: $e');
      rethrow;
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    // Don't remove remember me credentials on logout
  }

  Future<User?> getCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_tokenKey);
      
      if (token == null) return null;

      // Verify token with backend
      final response = await http.get(
        Uri.parse('${AppConfig.backendBaseUrl}/api/auth/me'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final userData = jsonDecode(response.body);
        return User(
          id: userData['id'],
          email: userData['email'],
          name: userData['username'] ?? userData['full_name'] ?? userData['email'].split('@')[0],
        );
      } else {
        // Token invalid, clear it
        await prefs.remove(_tokenKey);
        await prefs.remove(_userKey);
        return null;
      }
    } catch (e) {
      print('Get current user error: $e');
      return null;
    }
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<Map<String, String>?> getRememberedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberMe = prefs.getBool(_rememberMeKey) ?? false;
    
    if (rememberMe) {
      final email = prefs.getString(_emailKey);
      final password = prefs.getString(_passwordKey);
      
      if (email != null && password != null) {
        return {'email': email, 'password': password};
      }
    }
    
    return null;
  }

  Future<bool> isRememberMeEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? false;
  }

  /// Parses error response body - may be JSON {"detail": "..."} or plain text.
  static String _parseErrorResponse(String body, String fallback) {
    if (body.isEmpty) return fallback;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] != null) {
        final d = decoded['detail'];
        if (d is String) return d;
        if (d is List && d.isNotEmpty) return d.first.toString();
      }
    } catch (_) {}
    return body.trim().isNotEmpty ? body.trim() : fallback;
  }
}
