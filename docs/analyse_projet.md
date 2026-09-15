# Analyse technique du projet Caniv'Alert

> Version : v1.0 (état initial du projet)
> Rédigé pour documenter l'architecture, les choix techniques et le fonctionnement
> de l'application avant les évolutions futures.

---

## 1. Vue d'ensemble

**Caniv'Alert** est une application mobile de **signalement citoyen des caniveaux
obstrués**, pensée pour la commune de **Toliara, Madagascar** (développée par
Daniel Koné). Objectif : permettre à chaque citoyen de signaler un caniveau bouché
(photo, position GPS, niveau d'obstruction) et aux services techniques de la mairie
de **vérifier, traiter et résoudre** ces signalements, avec un suivi complet.

L'application fonctionne **hors ligne par défaut** (offline-first) : les données
sont toujours d'abord enregistrées localement sur le téléphone, puis synchronisées
avec **Supabase** dès qu'une connexion Internet est disponible.

---

## 2. Stack technique

| Composant | Choix |
|---|---|
| Langage / UI | **Flutter** (Dart) |
| Base de données locale | **SQLite** via sqflite |
| Backend / BDD distante | **Supabase** (PostgreSQL + Auth + Realtime + Storage) |
| Assistance IA | **OpenRouter** (modèle gratuit, clé injectée au build) |
| Cartographie | **flutter_map** (+ geolocator) |
| Gestion d'état | **Provider** |
| Cible principale | Android (iOS, web, desktop : supports par défaut Flutter) |

---

## 3. Architecture

L'application suit une architecture en **couches**, orientée offline-first :

```
Screens (UI)          Écrans citoyen / admin / partagés
       │
Providers              AuthProvider, ReportProvider (état + actions)
       │
Repositories           logique métier + orchestration local/distant
       │
Services               SupabaseService, SyncService, OpenRouterService,
                       LocationService, CameraService
       │
Database               DBHelper (SQLite) : users, reports, interventions
```

**Récapitulatif du code source (`lib/`) :**

- `lib/screens/` — UI : `auth/` (login, register), `citizen/` (accueil, nouveau
  signalement, mes signalements, assistant IA), `admin/` (tableau de bord,
  gestion d'un signalement), `shared/` (carte, détail d'un signalement).
- `lib/providers/` — `AuthProvider`, `ReportProvider`.
- `lib/repositories/` — `AuthRepository`, `ReportRepository`,
  `InterventionRepository`.
- `lib/services/` — Supabase, Sync, OpenRouter, localisation, caméra.
- `lib/models/` — `UserModel`, `ReportModel`, `InterventionModel`.
- `lib/widgets/` — badges de statut/obstruction, cartes de signalement.
- `lib/utils/` — constantes, thème, validateurs.

---

## 4. Modèle de données (Supabase / PostgreSQL)

Trois tables principales (`supabase_schema.sql`) :

- **`users`** — citoyens et administrateurs (id, name, email, password hash,
  role, created_at).
- **`reports`** — signalements (id, user_id, photo, latitude, longitude,
  obstruction_level, observation, status, created_at).
- **`interventions`** — actions des services techniques (id, report_id, admin_id,
  comment, intervention_date, created_at).

**Statuts d'un signalement :** `pending` (En attente) → `verified` (Vérifié) →
`processing` (En traitement) → `resolved` (Résolu), ou `rejected` (Rejeté).

**Sécurité :** les politiques **RLS** (Row Level Security) restreignent l'accès
en écriture aux utilisateurs authentifiés et en lecture à tous (consultation
publique de la carte). Les photos sont hébergées dans le **storage Supabase**.

**Realtime :** la table `reports` est ajoutée à la publication `supabase_realtime`
pour notifier les administrateurs en **quasi-temps réel** des nouveaux signalements
(avec un polling de secours toutes les 10 secondes).

---

## 5. Synchronisation offline-first

1. **Enregistrement local immédiat** : un signalement / une intervention est écrit
   dans SQLite en premier (l'interface ne bloque jamais, même sans réseau).
2. **Push en arrière-plan** : dès que le téléphone est en ligne, l'objet est
   poussé vers Supabase sans bloquer l'interface (assignation d'un `id` stable,
   puis marquage `is_synced`).
3. **Pull distant** : côté citoyen comme côté admin, le chargement des listes
   récupère d'abord les données à jour depuis Supabase pour afficher les
   statuts décidés par les autres appareils (ex. « Résolu »).
4. **File d'attente hors ligne** : tout objet non synchronisé est conservé en
   local et retenté automatiquement au retour du réseau.

---

## 6. Fonctionnalités livrées

**Côté citoyen :**
- Inscription / connexion (local + compte admin par défaut recréé via
  « Effacer les données locales »).
- Nouveau signalement : photo, position GPS, niveau d'obstruction, observation.
- Liste « Mes signalements » avec statut mis à jour depuis le serveur.
- Carte publique des signalements.
- Assistant IA (OpenRouter) pour conseils de terrain / sensibilisation.
- Suivi des interventions de la mairie sur le détail d'un signalement.

**Côté admin :**
- Tableau de bord : statistiques (total, en attente, vérifiés, en traitement,
  résolus, rejetés), filtres, polling 10 s + abonnement Realtime.
- Gestion d'un signalement : Vérifier, **Marquer comme résolu** (avec rapport
  d'intervention facultatif), Rejeter.
- Statuts synchronisés vers Supabase (et donc vers les citoyens).

---

## 7. Points d'attention et améliorations possibles

| Sujet | État | Recommandation |
|---|---|---|
| Clé OpenRouter | Injectée via `--dart-define` (jamais dans le dépôt) | Roter la clé si elle a circulé avant cette pratique |
| Lottie / `water_splash.json` | Dépendance déclarée mais plus utilisée après suppression du splash | Retirer la dépendance et l'asset |
| Notifications push | FCM retiré du projet par décision produit | Éventuel retour via un canal choisi selon le besoin |
| Tests | Très limités (widget test par défaut) | Ajouter des tests unitaires (repositories) et de widget |
| Realtime | Nécessite l'exécution de `supabase_schema.sql` (publication) | Documenter la mise à jour du schéma |
| Env de dev | PC 16 Go sans fichier d'échange → OOM occasionnels au build | Réduire Gradle heap + `org.gradle.workers.max=1` (fait) |
| Compte admin par défaut | `admin@canivalert.ci` / mot de passe local | Désactiver en production ou passer par l'auth Supabase |

---

## 8. Périmètre du dépôt (git)

- **`master`** : version stable de référence.
- **Workflow** : chaque évolution passe par une **branche + pull request**
  (modèle collaboratif), puis fusion dans `master`.
- Le présent document constitue le premier PR d'analyse du projet.