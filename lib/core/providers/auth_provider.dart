import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authStateProvider = StateNotifierProvider<AuthNotifier, User?>((ref) {
  return AuthNotifier(ref.read(authServiceProvider));
});

class AuthNotifier extends StateNotifier<User?> {
  final AuthService _authService;

  AuthNotifier(this._authService) : super(null) {
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final user = await _authService.getCurrentUser();
    state = user;
  }

  Future<bool> login(String email, String password, {bool rememberMe = false}) async {
    final user = await _authService.login(email, password, rememberMe: rememberMe);
    if (user != null) {
      state = user;
      return true;
    }
    return false;
  }

  Future<bool> register(String email, String username, String password, {String? fullName}) async {
    try {
      final user = await _authService.register(email, username, password, fullName: fullName);
      if (user != null) {
        state = user;
        return true;
      }
      return false;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    state = null;
  }
}
