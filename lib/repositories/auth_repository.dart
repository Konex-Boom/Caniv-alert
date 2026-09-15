import 'package:shared_preferences/shared_preferences.dart';
import '../database/db_helper.dart';
import '../models/user_model.dart';
import '../services/supabase_service.dart';

/// Dépôt de données pour l'authentification et les utilisateurs
class AuthRepository {
  final DBHelper _dbHelper = DBHelper.instance;
  final SupabaseService _supabaseService = SupabaseService.instance;

  static const String _sessionKey = 'canivalert_auth_user_id';

  /// Connexion utilisateur (Fonctionne 100% hors ligne et en ligne)
  Future<UserModel?> login({required String email, required String password}) async {
    final cleanEmail = email.trim().toLowerCase();

    // 1. Vérification dans la base SQLite locale
    final localUser = await _dbHelper.getUserByEmail(cleanEmail);
    if (localUser != null) {
      if (localUser.password == password || localUser.password == null) {
        return localUser;
      } else {
        throw Exception("Mot de passe incorrect.");
      }
    }

    // 2. Si non trouvé localement et que Supabase est connecté, tentative distante
    if (_supabaseService.isConfigured) {
      try {
        final remoteUser = await _supabaseService.signInWithSupabase(
          email: cleanEmail,
          password: password,
        );
        if (remoteUser != null) {
          // Sauvegarder dans SQLite pour les futures connexions hors ligne
          await _dbHelper.insertUser(remoteUser.copyWith(password: password));
          return remoteUser;
        }
      } catch (e) {
        throw Exception("Erreur de connexion: ${e.toString()}");
      }
    }

    throw Exception("Aucun utilisateur trouvé avec cette adresse email.");
  }

  /// Inscription d'un nouvel utilisateur
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // Vérifier si l'utilisateur existe déjà localement
    final existingUser = await _dbHelper.getUserByEmail(cleanEmail);
    if (existingUser != null) {
      throw Exception("Un compte existe déjà avec cette adresse email.");
    }

    final newId = 'usr_${DateTime.now().millisecondsSinceEpoch}';
    final user = UserModel(
      id: newId,
      name: name.trim(),
      email: cleanEmail,
      password: password,
      role: role,
      createdAt: DateTime.now(),
    );

    // 1. Sauvegarde locale dans SQLite (priorité hors-ligne)
    await _dbHelper.insertUser(user);

    // 2. Tentative de sauvegarde dans Supabase si en ligne
    if (_supabaseService.isConfigured) {
      try {
        await _supabaseService.signUpWithSupabase(
          name: name,
          email: cleanEmail,
          password: password,
          role: role,
        );
      } catch (e) {
        // En mode hors-ligne, ce n'est pas bloquant
      }
    }

    return user;
  }

  /// Connexion via Google
  Future<UserModel> loginWithGoogle() async {
    if (!_supabaseService.isConfigured) {
      throw Exception("Supabase non configuré. Connexion Google impossible hors ligne.");
    }

    final remoteUser = await _supabaseService.signInWithGoogle();
    if (remoteUser != null) {
      await _dbHelper.insertUser(remoteUser);
      return remoteUser;
    }

    throw Exception("Connexion Google annulée ou échouée.");
  }

  /// Sauvegarde l'identifiant de l'utilisateur connecté (rester connecté H24)
  Future<void> saveSession(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, userId);
  }

  /// Restaure l'utilisateur connecté depuis la session persistée, si possible.
  Future<UserModel?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString(_sessionKey);
    if (userId == null || userId.isEmpty) return null;

    return await _dbHelper.getUserById(userId);
  }

  /// Efface la session enregistrée (à la déconnexion)
  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }
}
