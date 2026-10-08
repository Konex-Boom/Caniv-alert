import 'dart:async';
import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/db_helper.dart';
import '../models/report_model.dart';
import '../models/intervention_model.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';

/// ============================================================================
/// SERVICE SUPABASE — CANIV'ALERT
/// ============================================================================
/// Gère la communication réseau avec le Backend Supabase (PostgreSQL & Storage).
/// Fournit l'accès direct au SupabaseClient, l'authentification, les requêtes CRUD,
/// l'upload des photos et les flux temps réel (Realtime Streams).
class SupabaseService {
  // Singleton pattern
  SupabaseService._internal();
  static final SupabaseService instance = SupabaseService._internal();

  /// Accès direct pratique au client Supabase
  static SupabaseClient? get supabase => instance.client;

  SupabaseClient? _client;
  bool _isInitialized = false;
  bool passwordRecoveryPending = false;

  /// Flux d'alertes temps réel pour les nouveaux signalements
  Stream<Map<String, dynamic>> get onNewReportInsert {
    final client = _client;
    if (client == null) {
      debugPrint(
        "⚠️ [SupabaseService] Client non initialisé pour le Realtime.",
      );
      return const Stream.empty();
    }

    // Éviter de créer plusieurs channels identiques
    if (_realtimeController != null && !_realtimeController!.isClosed) {
      return _realtimeController!.stream;
    }

    final controller = StreamController<Map<String, dynamic>>.broadcast();
    _realtimeController = controller;

    debugPrint(
      "🔌 [SupabaseService] Connexion au canal Realtime 'reports_inserts'...",
    );

    final channel = client.channel('reports_inserts_realtime');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'reports',
          callback: (payload) {
            debugPrint(
              "🚨 [SupabaseService] Nouveau signalement détecté via Realtime !",
            );
            if (!controller.isClosed) controller.add(payload.newRecord);
          },
        )
        .subscribe((status, [error]) {
          debugPrint("📡 [SupabaseService] État du canal Realtime : $status");
          if (error != null)
            debugPrint("❌ [SupabaseService] Erreur canal : $error");
        });

    controller.onCancel = () {
      debugPrint("🔌 [SupabaseService] Déconnexion du canal Realtime.");
      channel.unsubscribe();
      controller.close();
      if (identical(_realtimeController, controller))
        _realtimeController = null;
    };

    return _realtimeController!.stream;
  }

  StreamController<Map<String, dynamic>>? _realtimeController;

  /// Vérifie si l'URL et la clé anonyme de Supabase ont été renseignées
  bool get isConfigured =>
      AppConstants.supabaseUrl != 'VOTRE_SUPABASE_URL_ICI' &&
      AppConstants.supabaseAnonKey != 'VOTRE_SUPABASE_ANON_KEY_ICI' &&
      AppConstants.supabaseUrl.trim().isNotEmpty &&
      AppConstants.supabaseAnonKey.trim().isNotEmpty;

  /// Renvoie l'instance active du client Supabase ou null si non initialisé/non configuré
  SupabaseClient? get client {
    if (!isConfigured) return null;
    try {
      _client ??= Supabase.instance.client;
      return _client;
    } catch (e) {
      debugPrint(
        "ℹ️ [SupabaseService] Supabase n'est pas encore initialisé : $e",
      );
      return null;
    }
  }

  /// Initialise la connexion au client Supabase au démarrage de l'application
  Future<void> init() async {
    if (_isInitialized) return;

    if (!isConfigured) {
      debugPrint(
        "ℹ️ [SupabaseService] Informations Supabase non configurées dans constants.dart.",
      );
      debugPrint(
        "👉 L'application fonctionne en mode 100% SQLite local (Offline-First).",
      );
      return;
    }

    try {
      String sanitizedUrl = AppConstants.supabaseUrl.trim();
      if (sanitizedUrl.endsWith('/rest/v1/')) {
        sanitizedUrl = sanitizedUrl.substring(0, sanitizedUrl.length - 9);
      } else if (sanitizedUrl.endsWith('/rest/v1')) {
        sanitizedUrl = sanitizedUrl.substring(0, sanitizedUrl.length - 8);
      }
      if (sanitizedUrl.endsWith('/')) {
        sanitizedUrl = sanitizedUrl.substring(0, sanitizedUrl.length - 1);
      }

      await _withTimeout(
        Supabase.initialize(
          url: sanitizedUrl,
          publishableKey: AppConstants.supabaseAnonKey.trim(),
          debug: kDebugMode,
        ),
        timeoutSeconds: 15,
      );
      _client = Supabase.instance.client;
      _client!.auth.onAuthStateChange.listen((event) {
        if (event.event == AuthChangeEvent.passwordRecovery)
          passwordRecoveryPending = true;
      });
      _isInitialized = true;
      debugPrint(
        "✅ [SupabaseService] Connexion au client Supabase initialisée avec succès ($sanitizedUrl) !",
      );
    } catch (e) {
      debugPrint(
        "⚠️ [SupabaseService] Erreur lors de l'initialisation de Supabase : $e",
      );
    }
  }

  /// Applique un délai maximal aux opérations réseau pour éviter que les
  /// Future restent suspendues (loading infini) quand Supabase est lent ou injoignable.
  Future<T> _withTimeout<T>(Future<T> operation, {int timeoutSeconds = 12}) {
    return operation.timeout(
      Duration(seconds: timeoutSeconds),
      onTimeout: () => throw TimeoutException(
        'Supabase : délai d\'attente dépassé ($timeoutSeconds s)',
      ),
    );
  }

  /// Vérifie si le serveur distant Supabase répond correctement
  Future<bool> checkConnection() async {
    final sb = client;
    if (sb == null) return false;

    try {
      // Test d'un ping léger sur la table reports
      await _withTimeout(sb.from('reports').select('id').limit(1));
      return true;
    } catch (e) {
      debugPrint(
        "⚠️ [SupabaseService] Échec du test de connexion Supabase : $e",
      );
      return false;
    }
  }

  // ===========================================================================
  // 1. AUTHENTIFICATION DISTANTE (SUPABASE AUTH)
  // ===========================================================================

  /// Inscription d'un nouvel utilisateur sur Supabase Auth + insertion dans 'users'
  Future<UserModel?> signUpWithSupabase({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final sb = client;
    if (sb == null) return null;

    try {
      final AuthResponse res = await _withTimeout(
        sb.auth.signUp(email: email, password: password, data: {'name': name}),
      );

      final user = res.user;
      if (user != null) {
        final userModel = UserModel(
          id: user.id,
          name: name,
          email: email,
          role: 'citizen',
          createdAt: DateTime.now(),
        );

        // Sauvegarde dans la table public.users
        if (res.session != null) {
          return await fetchCurrentProfile();
        }
        return userModel;
      }
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur SignUp : $e");
      rethrow;
    }
    return null;
  }

  /// Connexion d'un utilisateur existant avec Supabase Auth
  Future<UserModel?> signInWithSupabase({
    required String email,
    required String password,
  }) async {
    final sb = client;
    if (sb == null) return null;

    try {
      final AuthResponse res = await _withTimeout(
        sb.auth.signInWithPassword(email: email, password: password),
      );

      final user = res.user;
      if (user != null) {
        return await fetchCurrentProfile();
      }
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur SignIn : $e");
      rethrow;
    }
    return null;
  }

  Future<UserModel?> fetchCurrentProfile() async {
    final sb = client;
    final user = sb?.auth.currentUser;
    if (sb == null || user == null) return null;
    final data = await _withTimeout(
      sb.from('users').select().eq('id', user.id).maybeSingle(),
    );
    final role = user.appMetadata['role'] == 'admin' ? 'admin' : 'citizen';
    if (data != null) {
      return UserModel.fromJson(data)
          .copyWith(id: user.id, email: user.email ?? '', role: role);
    }
    final profile = UserModel(
      id: user.id,
      name:
          user.userMetadata?['name']?.toString() ??
          user.userMetadata?['full_name']?.toString() ??
          '',
      email: user.email ?? '',
      role: role,
      createdAt: DateTime.now(),
    );
    await _withTimeout(sb.from('users').insert(profile.toJson()));
    return profile;
  }

  Future<void> resetPassword(String email) async {
    final sb = client;
    if (sb == null) throw Exception('Connexion Internet requise.');
    await _withTimeout(
      sb.auth.resetPasswordForEmail(
        email,
        redirectTo: kIsWeb ? Uri.base.origin : 'canivalert://reset-callback/',
      ),
    );
  }

  /// Déconnexion de Supabase Auth
  Future<void> signOut() async {
    final sb = client;
    if (sb == null) return;
    try {
      await _withTimeout(sb.auth.signOut(scope: SignOutScope.local));
    } catch (e) {
      debugPrint("⚠️ [SupabaseService] Erreur SignOut : $e");
    }
  }

  /// Connexion via Google (OAuth) — Supabase + Google Sign-In
  Future<UserModel?> signInWithGoogle() async {
    final sb = client;
    if (sb == null) return null;

    try {
      final googleSignIn = GoogleSignIn(scopes: ['email']);
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;
      if (accessToken == null || idToken == null) return null;

      final AuthResponse res = await _withTimeout(
        sb.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
          accessToken: accessToken,
        ),
      );

      final user = res.user;
      if (user != null) {
        return await fetchCurrentProfile();
      }
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur signInWithGoogle : $e");
      rethrow;
    }
    return null;
  }

  // ===========================================================================
  // 2. SYNCHRONISATION DES SIGNALEMENTS (REPORTS)
  // ===========================================================================

  /// Envoie ou met à jour un signalement vers la table distante 'reports'
  Future<bool> pushReport(ReportModel report) async {
    final sb = client;
    final currentUser = sb?.auth.currentUser;
    if (sb == null || currentUser == null) return false;
    try {
      final existing = await _withTimeout(
        sb.from('reports').select('id').eq('id', report.id).maybeSingle(),
      );
      if (existing != null) {
        // Existing reports are immutable for citizens. Admins change only status.
        if (currentUser.appMetadata['role'] == 'admin') {
          final changed = await updateReportStatus(report.id, report.status);
          if (!changed) return false;
        } else if (currentUser.id != report.userId) {
          return false;
        }
        await DBHelper.instance.acknowledgeReport(report);
        return true;
      }
      if (currentUser.id != report.userId) return false;
      String photoUrl = report.photo;
      if (photoUrl.isNotEmpty && !photoUrl.startsWith('http')) {
        final uploadedUrl = await uploadPhoto(photoUrl, report.id);
        if (uploadedUrl == null) return false;
        photoUrl = uploadedUrl;
      }
      await _withTimeout(
        sb
            .from('reports')
            .insert(
              report.copyWith(photo: photoUrl, status: 'pending').toJson(),
            ),
      );
      await DBHelper.instance.acknowledgeReport(report, photoUrl: photoUrl);
      return true;
    } catch (e) {
      debugPrint('Report upload failed: $e');
      return false;
    }
  }

  /// Récupère la liste intégrale des signalements depuis Supabase
  Future<List<ReportModel>> fetchAllReports() async {
    final sb = client;
    if (sb == null) throw StateError('Supabase indisponible.');

    try {
      final List<dynamic> response = await _withTimeout(
        sb.from('reports').select().order('created_at', ascending: false),
      );

      return response
          .map((item) => ReportModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur fetchAllReports : $e");
      rethrow;
    }
  }

  /// Met à jour le statut d'un signalement dans Supabase
  Future<bool> updateReportStatus(String reportId, String status) async {
    final sb = client;
    if (sb == null) return false;

    try {
      await _withTimeout(
        sb
            .from('reports')
            .update({
              'status': status,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', reportId)
            .select('id')
            .single(),
      );
      return true;
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur updateReportStatus : $e");
      return false;
    }
  }

  /// Flux en temps réel (Realtime Stream) pour écouter les modifications de signalements
  Stream<List<Map<String, dynamic>>>? streamReports() {
    final sb = client;
    if (sb == null) return null;

    try {
      return sb
          .from('reports')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false);
    } catch (e) {
      debugPrint(
        "⚠️ [SupabaseService] Impossible d'ouvrir le flux Realtime : $e",
      );
      return null;
    }
  }

  // ===========================================================================
  // 3. SYNCHRONISATION DES INTERVENTIONS
  // ===========================================================================

  /// Envoie une intervention vers la table distante 'interventions'
  Future<bool> pushIntervention(InterventionModel intervention) async {
    final sb = client;
    if (sb == null) return false;

    try {
      // Vérifier que le signalement parent existe côté Supabase (FK 23503 sinon).
      // Les signalements locaux jamais poussés (ex: données de démo) doivent
      // d'abord être créés sur le cloud pour que l'intervention soit acceptée.
      final parentExists = await _withTimeout(
        sb
            .from('reports')
            .select('id')
            .eq('id', intervention.reportId)
            .maybeSingle(),
      );
      if (parentExists == null) {
        final localReport = await DBHelper.instance.getReportById(
          intervention.reportId,
        );
        if (localReport != null) {
          debugPrint(
            "📤 [SupabaseService] Signalement parent ${intervention.reportId} absent à distance -> poussé d'abord.",
          );
          await pushReport(localReport);
        }
      }

      await _withTimeout(
        sb
            .from('interventions')
            .upsert(intervention.toJson(), ignoreDuplicates: true),
      );
      return true;
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur pushIntervention : $e");
      return false;
    }
  }

  /// Récupère les interventions associées à un signalement
  Future<List<InterventionModel>> fetchInterventions(String reportId) async {
    final sb = client;
    if (sb == null) throw StateError('Supabase indisponible.');

    try {
      final List<dynamic> response = await _withTimeout(
        sb
            .from('interventions')
            .select()
            .eq('report_id', reportId)
            .order('intervention_date', ascending: false),
      );

      return response
          .map(
            (item) => InterventionModel.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur fetchInterventions : $e");
      rethrow;
    }
  }

  // ===========================================================================
  // 4. SUPABASE STORAGE (BUCKET 'caniv-photos')
  // ===========================================================================

  /// Téléverse la photo d'un caniveau vers Supabase Storage
  Future<String?> uploadPhoto(String localFilePath, String reportId) async {
    final sb = client;
    final user = sb?.auth.currentUser;
    if (sb == null || user == null) return null;
    try {
      final bytes = localFilePath.startsWith('data:')
          ? base64Decode(localFilePath.split(',').last)
          : await XFile(localFilePath).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final resized = decoded.width > 800
          ? img.copyResize(decoded, width: 800)
          : decoded;
      final compressed = img.encodeJpg(resized, quality: 60);
      final fileName = '${user.id}/$reportId.jpg';
      await _withTimeout(
        sb.storage
            .from('caniv-photos')
            .uploadBinary(
              fileName,
              compressed,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                upsert: true,
              ),
            ),
        timeoutSeconds: 30,
      );
      return sb.storage.from('caniv-photos').getPublicUrl(fileName);
    } catch (e) {
      debugPrint('Photo upload failed: $e');
      return null;
    }
  }
}
