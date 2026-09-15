# Caniv'Alert 🚯💧

**Application mobile citoyenne de signalement de caniveaux obstrués avec fonctionnement hors ligne.**

Projet réalisé dans le cadre de la **Licence 3 Informatique Générale**.

---

## 📱 Technologies Utilisées

| Technologie | Rôle |
|---|---|
| **Flutter (Dart 3)** | Framework mobile cross-platform |
| **SQLite (`sqflite`)** | Base de données locale (offline-first) |
| **Supabase (`supabase_flutter`)** | Backend distant, authentification, base PostgreSQL, Realtime |
| **OpenStreetMap (`flutter_map`, `latlong2`)** | Cartographie (exigée par le sujet) |
| **`geolocator`** | Localisation GPS en temps réel |
| **`image_picker`** | Prise de photo & sélection galerie |
| **Provider (`provider`)** | Gestion d'état |
| **`shared_preferences`** | Session persistante (rester connecté H24) |
| **`connectivity_plus`** | Détection de l'état du réseau |
| **`google_sign_in`** | Connexion via compte Google |
| **`intl`** | Formatage de dates et chaînes |

---

## 🗂️ Structure Complète du Projet

```
caniv'alert/
├── .gitignore                      # Fichiers Git ignorés (build, .dart_tool, .idea, etc.)
├── .metadata                       # Métadonnées du projet Flutter (ne pas éditer)
├── .flutter-plugins-dependencies   # Dépendances plugins générées par flutter pub get (auto)
├── analysis_options.yaml           # Règles de lint Dart (flutter_lints)
├── pubspec.yaml                    # Déclaration du projet Flutter + dépendances
├── pubspec.lock                    # Versions verrouillées des dépendances (auto)
├── README.md                       # Ce fichier
├── supabase_schema.sql             # Script SQL : tables, RLS, politiques de Supabase
│
├── lib/                            # ⭐ CODE SOURCE PRINCIPAL DE L'APPLICATION
│   ├── main.dart                   # Point d'entrée : MaterialApp, thème, routage, injection providers
│   │
│   ├── database/
│   │   ├── .gitkeep                # Gardien de dossier (vide)
│   │   └── db_helper.dart          # Base SQLite : ouverture, création des tables, compte admin de secours
│   │
│   ├── models/
│   │   ├── .gitkeep
│   │   ├── user_model.dart         # Modèle Utilisateur (id, email, password, role, nom)
│   │   ├── report_model.dart       # Modèle Signalement (photo, GPS, niveau, statut, is_synced)
│   │   └── intervention_model.dart # Modèle Intervention administrative (id_rapport, detail, statut)
│   │
│   ├── providers/
│   │   ├── .gitkeep
│   │   ├── auth_provider.dart      # Session utilisateur : login, inscription, Google, logout H24
│   │   └── report_provider.dart    # Signalements, interventions, stats, sync auto, filtres
│   │
│   ├── repositories/
│   │   ├── .gitkeep
│   │   ├── auth_repository.dart    # Authentification (SQLite local + Supabase distant)
│   │   ├── report_repository.dart  # CRUD signalements offline-first
│   │   └── intervention_repository.dart # CRUD interventions administratives
│   │
│   ├── screens/
│   │   ├── splash_screen.dart               # Écran 1 : Splash + restauration de session (redirection par rôle)
│   │   ├── auth/
│   │   │   ├── login_screen.dart            # Écran 2 : Connexion (+ connexion Google + "Effacer les données locales")
│   │   │   └── register_screen.dart         # Écran 3 : Inscription (rôle citoyen uniquement, sans choix)
│   │   ├── citizen/
│   │   │   ├── citizen_home_screen.dart     # Écran 4 : Accueil citoyen (signalements autour de moi)
│   │   │   ├── new_report_screen.dart       # Écran 5 : Nouveau signalement (photo + GPS auto + formulaire)
│   │   │   ├── my_reports_screen.dart       # Écran 7 : Liste des signalements du citoyen
│   │   │   └── chat_assistant_screen.dart   # Assistant IA contextuel (OpenRouter) + actions rapides
│   │   ├── admin/
│   │   │   ├── admin_dashboard_screen.dart  # Écran 9 : Dashboard, stats, tri "À côté de moi", alerte Realtime
│   │   │   └── manage_report_screen.dart    # Écran 10 : Vérification, intervention, rejet, résolution
│   │   └── shared/
│   │       ├── map_screen.dart              # Écran 6 : Carte OpenStreetMap (GPS temps réel, marqueurs)
│   │       └── report_detail_screen.dart    # Écran 8 : Détails complets d'un signalement
│   │
│   ├── services/
│   │   ├── .gitkeep
│   │   ├── camera_service.dart     # Prise de photo (caméra) et sélection depuis la galerie
│   │   ├── location_service.dart   # GPS : dernière position, flux temps réel, distance (haversine)
│   │   ├── supabase_service.dart   # Communication Supabase : auth, reports, photos, Realtime
│   │   ├── sync_service.dart       # Sync automatique bidirectionnelle (offline → en ligne)
│   │   ├── openrouter_service.dart # Assistant IA : appel direct à l'API OpenRouter (modèles gratuits)
│   │
│   ├── utils/
│   │   ├── constants.dart          # Couleurs, statuts, niveaux d'obstruction, clés Supabase
│   │   └── theme.dart              # Thème Material 3 de l'application
│   │
│   └── widgets/
│       ├── .gitkeep
│       ├── obstruction_badge.dart  # Badge niveau d'obstruction (Faible, Moyen, Élevé)
│       ├── report_card.dart        # Carte d'affichage d'un signalement (dont distance "Près de vous")
│       ├── status_badge.dart       # Badge statut coloré
│       └── sync_badge.dart         # Indicateur "Synchronisé" / "À synchroniser"
│
├── android/                        # 🟢 CIBLE ANDROID (plateforme de build principale)
│   ├── .gitignore
│   ├── build.gradle.kts            # Build Gradle Android (plugins, versions)
│   ├── settings.gradle.kts         # Config Gradle, inclut "app", SDK Flutter
│   ├── gradle.properties           # Propriétés JVM / Gradle
│   ├── gradlew / gradlew.bat       # Lanceurs Gradle (Windows/Unix)
│   ├── local.properties            # Chemin du SDK Flutter (machine locale, ne pas versionner)
│   ├── gradle/
│   │   └── wrapper/
│   │       ├── gradle-wrapper.jar          # Wrapper Gradle
│   │       └── gradle-wrapper.properties   # Version Gradle utilisée
│   └── app/
│       ├── build.gradle.kts        # Build du module app (applicationId, signatures, minSdk)
│       └── src/
│           ├── main/
│           │   ├── AndroidManifest.xml     # Permissions (INTERNET, LOCALISATION, CAMÉRA), labels
│           │   ├── kotlin/com/example/caniv_alert/MainActivity.kt  # Activité Flutter
│           │   ├── java/io/flutter/plugins/GeneratedPluginRegistrant.java  # Enregistrement plugins (auto)
│           │   └── res/                    # Ressources : icônes, styles, strings.xml
│           ├── debug/AndroidManifest.xml   # Manifest debug (INTERNET pour hot reload)
│           └── profile/AndroidManifest.xml # Manifest profile
│
├── ios/                            # 🍎 CIBLE IOS (non testée sur Windows, présente par défaut)
│   ├── .gitignore
│   ├── Flutter/                    # Configs Flutter iOS (Debug/Release.xcconfig, AppFrameworkInfo)
│   ├── Runner/                     # AppDelegate.swift, SceneDelegate, Info.plist, assets (icônes)
│   ├── Runner.xcodeproj/           # Projet Xcode (pbxproj, schémas)
│   ├── Runner.xcworkspace/         # Workspace Xcode
│   └── RunnerTests/                # Tests unitaires iOS
│
├── web/                           # 🌐 CIBLE WEB (support ajouté, test possible via Chrome)
│   ├── index.html                 # Page d'accueil web
│   ├── manifest.json               # Manifest PWA (nom, icônes)
│   ├── favicon.png                 # Icône de site
│   ├── sqflite_sw.dart              # Service worker SQLite web (architecture WASM)
│   ├── sqflite_sw.js                # Service worker compilé
│   ├── sqflite_sw.dart.js.map
│   └── icons/                      # Icônes PWA (192, 512, maskable)
│
├── linux/                         # 🐧 CIBLE LINUX (générée par défaut, non utilisée)
│   ├── .gitignore
│   ├── CMakeLists.txt              # Build CMake Linux
│   ├── flutter/                    # Enregistrement plugins Linux
│   └── runner/                     # main.cc, my_application.cc (point d'entrée C++)
│
├── macos/                         # 🖥️ CIBLE MACOS (générée par défaut, non utilisée)
│   ├── .gitignore
│   ├── Flutter/                    # Configs Flutter macOS + registre de plugins
│   ├── Runner/                     # AppDelegate, MainFlutterWindow, entitlements, icônes
│   ├── Runner.xcodeproj/
│   ├── Runner.xcworkspace/
│   └── RunnerTests/
│
├── windows/                       # 🪟 CIBLE WINDOWS (générée par défaut, non utilisée)
│   ├── .gitignore
│   ├── CMakeLists.txt              # Build CMake Windows
│   ├── flutter/                    # Enregistrement plugins Windows
│   └── runner/                     # main.cpp, flutter_window.cpp, win32_window.cpp
│
└── test/
    └── widget_test.dart            # Test widget par défaut (⚠️ flutter test bloqué : apostrophe dans le nom du dossier)
```

---

## ⚡ Fonctionnement Hors Ligne (Offline-First)

1. Un signalement créé sans Internet est **instantanément enregistré dans SQLite** avec `is_synced = 0`.
2. L'application affiche le badge **« À synchroniser »**.
3. Le citoyen continue d'utiliser l'application normalement (consultation, carte).
4. Dès que le réseau revient, `SyncService` détecte la connexion et **synchronise automatiquement** vers Supabase.
5. Le badge passe à **« Synchronisé »**.
6. Une **synchronisation manuelle** est aussi possible via l'icône de l'AppBar.

---

## 📡 Mises à Jour en Temps Réel (Quotidien Admin)

- **Realtime Supabase** : alerte instantanée (`SnackBar` rouge avec bouton "VOIR") dès qu'un citoyen crée un signalement *(exige l'activation de la table `reports` dans Dashboard → Database → Replication)*.
- **Polling de secours** : le tableau de bord admin recharge automatiquement les signalements **toutes les 10 secondes**, même sans Realtime activé.

---

## 📍 Fonctionnalités Clés

- **Carte OpenStreetMap** avec marqueurs colorés par niveau d'obstruction et légende.
- **GPS temps réel** : point bleu + cercle de précision, bouton "Ma position", centrage automatique.
- **"À côté de moi"** : tri des signalements par distance depuis ma position (vert < 2 km).
- **Connexion Google** (OAuth configuré) + compte admin de secours (`admin@canivalert.ci`) après effacement local.
- **Session persistante** : l'utilisateur reste connecté après fermeture/relance de l'app (H24).

---

## 🔐 Comptes de Démonstration

Aucun compte n'est créé automatiquement (les comptes démo ont été **retirés**). Les utilisateurs s'inscrivent (`Inscription`) ou utilisent la connexion Google.

**Compte administrateur de secours** : après avoir appuyé sur « Effacer les données locales » (écran Connexion), le compte **admin@canivalert.ci** / **admin123** est recréé automatiquement pour ne jamais perdre l'accès à l'Espace Administrateur. Bien changer ce mot de passe en production.

---

## 🌐 Configuration Supabase

1. Créer un projet sur [supabase.com](https://supabase.com).
2. Exécuter `supabase_schema.sql` dans l'éditeur SQL Supabase.
3. Récupérer **URL** et **Clé anon** (*Settings → API*).
4. Les renseigner dans `lib/utils/constants.dart` :
   ```dart
   static const String supabaseUrl = 'https://votre-projet.supabase.co';
   static const String supabaseAnonKey = 'votre_cle_anon_ici';
   ```
5. *(Realtime)* Activer la table `reports` : **Database → Replication**.

---

## 🔑 Permissions Android (déjà dans le manifest)

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />   <!-- Notifications Android 13+ -->
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

---

## 🛠️ Commandes Utiles

```bash
flutter pub get                  # Installer les dépendances
flutter analyze                  # Vérifier le code (lint)
flutter build apk --debug        # Générer l'APK (build/app/outputs/flutter-apk/app-debug.apk)
flutter run -d <device>          # Lancer sur un appareil
flutter run -d chrome            # Lancer sur le web
```

> ⚠️ `flutter test` est bloqué par l'absence de gestion de l'apostrophe dans le nom du dossier `caniv'alert` (limitation de l'outillage Flutter sur Windows). Sans impact sur le build ou l'installation de l'APK.