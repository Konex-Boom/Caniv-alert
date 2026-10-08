# Corrections Caniv’Alert

Les mots de passe sont vérifiés uniquement par Supabase Auth. Les profils SQLite
ne contiennent plus de mots de passe ; la migration v2 efface les anciennes valeurs.
Une session déjà ouverte peut consulter ses données hors ligne. Une nouvelle
connexion ou inscription nécessite Internet. Le compte administrateur de démo
n’est plus créé. Les inscriptions utilisent désormais l’UUID retourné par Auth.

Les téléchargements ne remplacent plus les modifications locales en attente.
Les envois passent par une seule file ; une confirmation ne marque comme envoyée
que la version réellement transmise. Les photos capturées sont conservées sous
forme d’octets dans SQLite, puis compressées et envoyées avec un nom stable.
Les échecs photo et les synchronisations partielles restent visibles.

## Mise en service du backend

1. Sur une base existante, exécuter `supabase_security.sql` dans l’éditeur SQL
   du projet Caniv’Alert. Pour une nouvelle base, exécuter `supabase_schema.sql`,
   qui contient également les règles sécurisées. Ces scripts ne suppriment pas les données.
2. Attribuer aux véritables administrateurs `app_metadata.role = "admin"` via
   une opération Supabase Auth privilégiée (serveur ou tableau de bord). Ne pas
   utiliser `user_metadata` ou le rôle de la table locale. Les utilisateurs
   doivent ensuite se reconnecter pour récupérer leurs nouveaux droits.
3. Dans Authentication > URL Configuration, autoriser
   `canivalert://reset-callback/` et l’URL exacte du site Web. Configurer le Site URL
   et le service email. Le lien de récupération ouvre l’écran de nouveau mot de passe.
4. Déployer `supabase/functions/caniv-assistant/index.ts` avec la vérification JWT
   activée. Renseigner `OPENROUTER_API_KEY` dans les secrets de cette fonction,
   jamais dans l’APK ni dans `--dart-define`. `OPENROUTER_MODEL` est facultatif.
   La fonction vérifie aussi la session auprès d’Auth et applique un quota de
   dix requêtes par utilisateur et par heure via PostgreSQL.
5. Exécuter les tests SQL dans une base de test Supabase :
   `supabase test db`. Examiner les advisors Supabase après application des règles.

Le bucket photo reste public pour conserver l’affichage des images sur la carte.
Les nouveaux téléversements et remplacements nécessitent une session et sont
limités au dossier de l’utilisateur. Les profils et interventions sont protégés.
La carte des signalements est partagée entre les utilisateurs connectés.

## Données héritées

Après une connexion Auth réussie, les signalements SQLite liés à un ancien
identifiant `usr_…` sont rattachés à l’UUID du compte ayant la même adresse email.
Un signalement **déjà présent sur le serveur** avec un ancien `user_id` nécessite
une réconciliation administrative après vérification de son propriétaire ; le
client ne peut pas changer arbitrairement la propriété distante. Les photos
anciennes dont le fichier temporaire a disparu ne peuvent pas être récupérées
automatiquement. Les nouvelles captures n’utilisent plus ces chemins temporaires.

Les comptes exclusivement locaux doivent créer un compte Supabase avant de
se connecter. Ne pas effacer leurs données locales avant cette migration.

## Validation

`flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, puis
`flutter build web --release`. Le workflow GitHub Actions peut être lancé manuellement pour ces contrôles.
Tester aussi sur deux appareils : création hors ligne, reconnexion, photo visible
sur le second appareil, changement de statut et récupération de mot de passe.
Les scripts de sécurité et la fonction doivent être déployés avant distribution.
