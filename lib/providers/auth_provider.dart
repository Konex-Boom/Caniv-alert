import 'package:flutter/material.dart';

import '../database/db_helper.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';

/// Fournisseur d'état pour la gestion de session utilisateur et l'authentification
class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepository = AuthRepository();

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isCitizen => _currentUser?.isCitizen ?? true;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clearCachedIdentity() {
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Connexion
  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authRepository.login(
        email: email,
        password: password,
      );
      if (user == null) {
        throw Exception("Utilisateur introuvable.");
      }
      _currentUser = user;
      await _authRepository.saveSession(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll("Exception: ", "");
      notifyListeners();
      return false;
    }
  }

  /// Inscription
  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authRepository.register(
        name: name,
        email: email,
        password: password,
        role: role,
      );
      _currentUser = user;
      await _authRepository.saveSession(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll("Exception: ", "");
      notifyListeners();
      return false;
    }
  }

  /// Déconnexion
  Future<void> logout() async {
    _currentUser = null;
    _errorMessage = null;
    await _authRepository.clearSession();
    notifyListeners();
  }

  /// Restaure automatiquement la session enregistrée (rester connecté H24)
  Future<bool> restoreSession() async {
    try {
      final user = await _authRepository.restoreSession();
      if (user != null) {
        _currentUser = user;
        notifyListeners();
        return true;
      }
    } catch (e) {
      // Session corrompue ou base inaccessible si jamais : on ignore
    }
    return false;
  }

  /// Connexion via Google
  Future<bool> loginWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authRepository.loginWithGoogle();
      _currentUser = user;
      await _authRepository.saveSession(user.id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll("Exception: ", "");
      notifyListeners();
      return false;
    }
  }

  /// Efface la session en cours et toutes les données locales (SQLite),
  /// Les comptes distants restent accessibles après une nouvelle connexion.
  Future<void> clearAllLocalData() async {
    await logout();
    await DBHelper.instance.deleteAllLocalData();
  }
}
