import 'dart:async';
import 'dart:io';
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

  /// Flux d'alertes temps réel pour les nouveaux signalements
  Stream<Map<String, dynamic>> get onNewReportInsert {
    final client = _client;
    if (client == null) {
      debugPrint("⚠️ [SupabaseService] Client non initialisé pour le Realtime.");
      return const Stream.empty();
    }

    // Éviter de créer plusieurs channels identiques
    if (_realtimeController != null && !_realtimeController!.isClosed) {
      return _realtimeController!.stream;
    }

    _realtimeController = StreamController<Map<String, dynamic>>.broadcast();
    
    debugPrint("🔌 [SupabaseService] Connexion au canal Realtime 'reports_inserts'...");
    
    final channel = client.channel('reports_inserts_realtime');
    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'reports',
      callback: (payload) {
        debugPrint("🚨 [SupabaseService] Nouveau signalement détecté via Realtime !");
        _realtimeController!.add(payload.newRecord);
      },
    ).subscribe((status, [error]) {
      debugPrint("📡 [SupabaseService] État du canal Realtime : $status");
      if (error != null) debugPrint("❌ [SupabaseService] Erreur canal : $error");
    });

    _realtimeController!.onCancel = () {
      debugPrint("🔌 [SupabaseService] Déconnexion du canal Realtime.");
      channel.unsubscribe();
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
      debugPrint("ℹ️ [SupabaseService] Supabase n'est pas encore initialisé : $e");
      return null;
    }
  }

  /// Initialise la connexion au client Supabase au démarrage de l'application
  Future<void> init() async {
    if (_isInitialized) return;

    if (!isConfigured) {
      debugPrint("ℹ️ [SupabaseService] Informations Supabase non configurées dans constants.dart.");
      debugPrint("👉 L'application fonctionne en mode 100% SQLite local (Offline-First).");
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
      _isInitialized = true;
      debugPrint("✅ [SupabaseService] Connexion au client Supabase initialisée avec succès ($sanitizedUrl) !");
    } catch (e) {
      debugPrint("⚠️ [SupabaseService] Erreur lors de l'initialisation de Supabase : $e");
    }
  }

  /// Applique un délai maximal aux opérations réseau pour éviter que les
  /// Future restent suspendues (loading infini) quand Supabase est lent ou injoignable.
  Future<T> _withTimeout<T>(Future<T> operation, {int timeoutSeconds = 12}) {
    return operation.timeout(
      Duration(seconds: timeoutSeconds),
      onTimeout: () => throw TimeoutException('Supabase : délai d\'attente dépassé ($timeoutSeconds s)'),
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
      debugPrint("⚠️ [SupabaseService] Échec du test de connexion Supabase : $e");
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
        sb.auth.signUp(
          email: email,
          password: password,
          data: {'name': name, 'role': role},
        ),
      );

      final user = res.user;
      if (user != null) {
        final userModel = UserModel(
          id: user.id,
          name: name,
          email: email,
          role: role,
          createdAt: DateTime.now(),
        );

        // Sauvegarde dans la table public.users
        await _withTimeout(sb.from('users').upsert(userModel.toJson()));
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
        sb.auth.signInWithPassword(
          email: email,
          password: password,
        ),
      );

      final user = res.user;
      if (user != null) {
        final data = await _withTimeout(
            sb.from('users').select().eq('id', user.id).maybeSingle());
        if (data != null) {
          return UserModel.fromJson(data);
        }
      }
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur SignIn : $e");
      rethrow;
    }
    return null;
  }

  /// Déconnexion de Supabase Auth
  Future<void> signOut() async {
    final sb = client;
    if (sb == null) return;
    try {
      await _withTimeout(sb.auth.signOut());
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
        final name = user.userMetadata?['full_name'] as String? ?? googleUser.displayName ?? '';
        final email = user.email ?? googleUser.email;

        final userModel = UserModel(
          id: user.id,
          name: name,
          email: email,
          role: 'citizen',
          createdAt: DateTime.now(),
        );

        // Upsert distant dans la table users (non bloquant : la session locale SQLite suffit)
        try {
          await sb.from('users').upsert(userModel.toJson());
        } catch (e) {
          debugPrint(
              "⚠️ [SupabaseService] Upsert distant 'users' ignoré (RLS/facturation) : $e");
        }
        return userModel;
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
    if (sb == null) return false;

    try {
      String photoUrl = report.photo;

      // Upload de la photo vers le bucket si fichier local présent
      if (report.photo.isNotEmpty && !report.photo.startsWith('http')) {
        final uploadedUrl = await uploadPhoto(report.photo, report.id);
        if (uploadedUrl != null) {
          photoUrl = uploadedUrl;
        }
      }

      final payload = report.copyWith(photo: photoUrl).toJson();
      await _withTimeout(sb.from('reports').upsert(payload));
      return true;
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur pushReport : $e");
      return false;
    }
  }

  /// Récupère la liste intégrale des signalements depuis Supabase
  Future<List<ReportModel>> fetchAllReports() async {
    final sb = client;
    if (sb == null) return [];

    try {
      final List<dynamic> response = await _withTimeout(
        sb.from('reports').select().order('created_at', ascending: false),
      );

      return response
          .map((item) => ReportModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur fetchAllReports : $e");
      return [];
    }
  }

  /// Met à jour le statut d'un signalement dans Supabase
  Future<bool> updateReportStatus(String reportId, String status) async {
    final sb = client;
    if (sb == null) return false;

    try {
      await _withTimeout(
        sb.from('reports').update({
          'status': status,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', reportId),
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
      return sb.from('reports').stream(primaryKey: ['id']).order('created_at', ascending: false);
    } catch (e) {
      debugPrint("⚠️ [SupabaseService] Impossible d'ouvrir le flux Realtime : $e");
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
        sb.from('reports').select('id').eq('id', intervention.reportId).maybeSingle(),
      );
      if (parentExists == null) {
        final localReport = await DBHelper.instance.getReportById(intervention.reportId);
        if (localReport != null) {
          debugPrint("📤 [SupabaseService] Signalement parent ${intervention.reportId} absent à distance -> poussé d'abord.");
          await pushReport(localReport);
        }
      }

      await _withTimeout(sb.from('interventions').upsert(intervention.toJson()));
      return true;
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur pushIntervention : $e");
      return false;
    }
  }

  /// Récupère les interventions associées à un signalement
  Future<List<InterventionModel>> fetchInterventions(String reportId) async {
    final sb = client;
    if (sb == null) return [];

    try {
      final List<dynamic> response = await _withTimeout(
        sb.from('interventions')
            .select()
            .eq('report_id', reportId)
            .order('intervention_date', ascending: false),
      );

      return response
          .map((item) => InterventionModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint("❌ [SupabaseService] Erreur fetchInterventions : $e");
      return [];
    }
  }

  // ===========================================================================
  // 4. SUPABASE STORAGE (BUCKET 'caniv-photos')
  // ===========================================================================

  /// Téléverse la photo d'un caniveau vers Supabase Storage
  Future<String?> uploadPhoto(String localFilePath, String reportId) async {
    final sb = client;
    if (sb == null) return null;

    try {
      final originalFile = File(localFilePath);
      if (!await originalFile.exists()) return null;

      // Compression + réduction de la taille avant envoi
      final compressedFile = await _compressPhoto(originalFile);
      final file = compressedFile ?? originalFile;

      const extension = 'jpg';
      final fileName = 'report_${reportId}_${DateTime.now().millisecondsSinceEpoch}.$extension';

      await _withTimeout(
        sb.storage.from('caniv-photos').upload(
          fileName,
          file,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        ),
        timeoutSeconds: 30,
      );
      final publicUrl = sb.storage.from('caniv-photos').getPublicUrl(fileName);
      debugPrint("📸 [SupabaseService] Photo téléversée avec succès : $publicUrl");
      return publicUrl;
    } catch (e) {
      debugPrint("⚠️ [SupabaseService] Erreur uploadPhoto : $e");
      return null;
    }
  }

  /// Compresse et redimensionne une photo : max 800px de large / JPEG qualité 60
  Future<File?> _compressPhoto(File original) async {
    try {
      final bytes = await original.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        debugPrint("⚠️ [SupabaseService] Image non décodable, upload de l'original.");
        return null;
      }

      var image = decoded;
      if (image.width > 800) {
        final ratio = 800 / image.width;
        final newHeight = (image.height * ratio).round();
        image = img.copyResize(image, width: 800, height: newHeight, interpolation: img.Interpolation.linear);
      }

      final encoded = img.encodeJpg(image, quality: 60);
      debugPrint(
        "📦 [SupabaseService] Photo compressée : ${decoded.width}x${decoded.height} "
        "(${bytes.length ~/ 1024} Ko) -> ${image.width}x${image.height} (${encoded.length ~/ 1024} Ko)",
      );

      final dir = original.parent.path;
      final tempFile = File('$dir/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await tempFile.writeAsBytes(encoded, flush: true);
      return tempFile;
    } catch (e) {
      debugPrint("⚠️ [SupabaseService] Erreur compression photo : $e");
      return null;
    }
  }
}
