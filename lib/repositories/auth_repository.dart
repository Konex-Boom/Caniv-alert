import 'package:shared_preferences/shared_preferences.dart';

import '../database/db_helper.dart';
import '../models/user_model.dart';
import '../services/supabase_service.dart';

/// Supabase authenticates accounts; SQLite only caches verified profiles.
class AuthRepository {
  final DBHelper _dbHelper = DBHelper.instance;
  final SupabaseService _supabaseService = SupabaseService.instance;
  static const String _sessionKey = 'canivalert_auth_user_id';

  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    final user = await _supabaseService.signInWithSupabase(
      email: email.trim().toLowerCase(),
      password: password,
    );
    if (user == null) {
      throw Exception(
        'Connexion impossible. Vérifiez votre connexion Internet et vos identifiants.',
      );
    }
    await _dbHelper.cacheAuthenticatedUser(user);
    return user;
  }

  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final user = await _supabaseService.signUpWithSupabase(
      name: name.trim(),
      email: email.trim().toLowerCase(),
      password: password,
      role: 'citizen',
    );
    if (user == null)
      throw Exception(
        'Une connexion Internet est nécessaire pour créer un compte.',
      );
    if (_supabaseService.client?.auth.currentSession == null) {
      throw Exception(
        'Compte créé. Confirmez votre adresse email puis connectez-vous.',
      );
    }
    await _dbHelper.cacheAuthenticatedUser(user);
    return user;
  }

  Future<UserModel> loginWithGoogle() async {
    final user = await _supabaseService.signInWithGoogle();
    if (user == null) throw Exception('Connexion Google annulée ou échouée.');
    await _dbHelper.cacheAuthenticatedUser(user);
    return user;
  }

  Future<void> saveSession(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, userId);
  }

  Future<UserModel?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final session = _supabaseService.client?.auth.currentSession;
    // Never trust a legacy local user ID or role without an Auth session.
    if (session == null ||
        prefs.getString(_sessionKey) != session.user.id ||
        _supabaseService.passwordRecoveryPending) {
      await prefs.remove(_sessionKey);
      return null;
    }
    final cached = await _dbHelper.getUserById(session.user.id);
    if (cached == null) return null;
    try {
      final profile = await _supabaseService.fetchCurrentProfile();
      if (profile != null) {
        await _dbHelper.cacheAuthenticatedUser(profile);
        return profile;
      }
    } catch (_) {
      // A previously verified session can still access its cached data offline.
    }
    return cached.copyWith(
      role: session.user.appMetadata['role'] == 'admin' ? 'admin' : 'citizen',
    );
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    await _supabaseService.signOut();
  }
}
