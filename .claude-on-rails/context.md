# ClaudeOnRails Context

This project uses ClaudeOnRails with a swarm of specialized agents for Rails development.

## Project Information
- **Rails Version**: 8.1.4.1
- **Ruby Version**: 3.4.13
- **Project Type**: Full-stack (API JSON `/api/v1` + vues HTML Hotwire derrière `NEW_UI`)
- **Test Framework**: RSpec

## Swarm Configuration

The claude-swarm.yml file defines specialized agents for different aspects of Rails development:
- Each agent has specific expertise and works in designated directories
- Agents collaborate to implement features across all layers
- The architect agent coordinates the team

## Key Models

- `User` — `account_type: standard | managed`, lié via `parent_id` pour les comptes enfants
- `GiftIdea` — statuts `available → reserved → bought` (+ `shared` « À plusieurs », GIF-10), avec `created_by`, `buyer`, `recipients` (via `GiftRecipient`) ; l'API `/api/v1` garde les anciens noms (`proposed/buying/bought`) via `GiftIdea::LegacyStatus` jusqu'à la bascule React (GIF-30)
  - Champs : `desire_level` (meh/want/really_want), `group_gift_allowed`, `note`, `merchant` (déduit du lien), `price_is_approximate`, `kind` (object/experience)
  - `wish?` (créateur ∈ destinataires ou parent d'un destinataire) vs `secret_idea?` ; concerns `GiftIdea::Visibility` et `GiftIdea::Reservation` (`reserve!`, `cancel_reservation!`, `mark_bought!`, sans toucher `updated_at`)
  - Visibilité : le destinataire voit les souhaits qui le concernent (`wish_for?`), toujours « disponible », sans acheteur ni action d'achat ; les idées secrètes lui restent invisibles ; un co-destinataire ne voit pas le souhait d'un autre destinataire ; `bought` visible du créateur et de l'acheteur seulement
  - Exception : le parent d'un destinataire géré (enfant) voit le vrai statut et l'acheteur des souhaits de son enfant (`hidden_status_for?` = être soi-même destinataire)
  - Le destinataire ne peut pas changer les destinataires de son souhait (PUT `recipient_ids` différent → 422, quel que soit le statut) ; l'acheteur (ou son parent) ne peut ni modifier ni supprimer un souhait (403), seulement une idée secrète
  - Transitions atomiques : `update_all` conditionnel sur le statut de départ (une réservation concurrente perdue lève `InvalidTransition`), seuls `status` / `buyer_id` écrits ; après déploiement, `bin/rails gift_ideas:normalize_legacy_statuses` (voir `docs/gift_ideas_status_migration.md`)
  - `eligible_buyers` (API) est conservé jusqu'à GIF-31
- `Group` / `Membership` / `Invitation`
- `Occasion` — `kind: christmas | birthday | wedding | other`, `group`, `date`, `title` (nul pour un anniversaire auto), `celebrated_user` (anniversaire ou mariage seulement), `budget`, participants via `OccasionParticipant` (aucun = tout le cercle) ; `GiftIdea#occasion` optionnel (nul = « Toujours »)
  - Anniversaires auto (`Occasion::Birthdays`) : prochain anniversaire par cercle du membre, créé à l'adhésion, au changement de `birthday` et chaque jour (`BirthdayOccasionsJob`) ; 29/02 → 28/02 en année commune ; supprimé si le membre quitte le cercle (il sort aussi des `OccasionParticipant`) ; chaque synchro verrouille la ligne `users` (`FOR NO KEY UPDATE`) et rapproche l'existant (déplace / fusionne les doublons et leurs cadeaux)
  - `Occasion::GiftProgress.new(occasion, viewer)` : statuts `found | reserved_by_you | nothing_yet | hidden` ; le spectateur est exclu du décompte « X sur Y »
  - `Occasion.upcoming_for(user)` / `next_for` : cercles de l'utilisateur et de ses enfants gérés (même règle que `OccasionPolicy::Scope`)
  - `OccasionPolicy` : voir = membre, créer / modifier / supprimer = admin (anniversaire auto non supprimable)

## Chat IA & MCP — non livrés

Le serveur MCP, le chat IA (conversations, proxy SSE vers agent-gifters), pgvector et les embeddings Mistral ont été retirés de `develop` car non finalisés. Le code est conservé sur la branche `feat/mcp-chat` ; il sera réintégré par PR une fois prêt.

## UI HTML (Hotwire) — refonte « Ruban »

- `ApplicationController` (ActionController::Base, CSRF, session, flash) pour les vues HTML ; l'API garde `Api::V1::BaseController` (ActionController::API, JWT). L'API est **stateless** : seul le header `Authorization: Bearer` authentifie, décodé par devise-jwt (`Warden::JWTAuth::UserDecoder`, scope `api_v1_user` : signature, expiration et révocation `JwtDenylist` au logout). La session n'est jamais lue (pas de CSRF côté API) ; le login API ne l'écrit pas (`store: false`). En spec, `auth_headers(user)` émet un vrai token devise-jwt.
- Auth web par **session cookie** (Devise scope `:user`, routes derrière `NEW_UI`) : `/connexion`, `/deconnexion` (DELETE), `/inscription`, `/mot-de-passe/nouveau`, `/mot-de-passe/modifier` ; contrôleurs `Users::SessionsController` / `PasswordsController` / `RegistrationsController` (layout `auth`), page protégée provisoire `/tableau-de-bord` (`DashboardsController`, GIF-19). Le `devise_for` web est déclaré **avant** celui de l'API dans `config/routes.rb` : `Devise::Mapping.find_scope!(user)` doit renvoyer `:user` (cookie remember, URL stockée, déconnexion). Toujours « se souvenir de moi » (concern `RememberedByDefault`, cookie `remember_user_token` 1 an glissant) pour Hotwire Native. Après connexion : URL demandée (`stored_location_for`) sinon tableau de bord. Comptes `managed` refusés (`active_for_authentication?`, message `devise.failure.account_managed`). Traductions `config/locales/devise.{fr,en}.yml`, `users.{fr,en}.yml`, messages d'erreur via `rails-i18n`. Avec `NEW_UI`, l'e-mail de reset pointe vers Rails (`DeviseMailer#reset_password_url_for`), sinon vers le React.
- **i18n FR / EN** (GIF-7) : concern `Localization` dans `ApplicationController`, locale de la requête = `users.locale` → cookie `locale` → `Accept-Language` → `fr` (`lib/locale_preference.rb`). Les contrôleurs Devise de l'API (`Api::V1::Sessions/Registrations/PasswordsController`, qui héritent d'`ApplicationController`) font `skip_around_action :switch_locale` : l'API garde `I18n.default_locale` (`:en`) et ses messages. Sur les écrans Devise web, on ne lit pas `current_user` (Warden lancerait les stratégies de connexion avant Devise). Sélecteur `Ruban::LocaleSwitcherComponent` (un bouton submit par langue, noms dans leur propre langue) → `PATCH /langue` (`LocalesController`, cookie permanent + `users.locale` si connecté), posé en pied des layouts `application` et `auth` en attendant l'écran profil (GIF-25). `/styleguide` reste en français. Dates : `DatesHelper#long_date` (« Jeudi 24 décembre »), `#time_ago` (« il y a 2 h », « hier »), `#days_left` (« J-7 ») ; formats dans `config/locales/dates.{fr,en}.yml`, espaces insécables entre nombre et unité. **i18n-tasks** (`config/i18n-tasks.yml`, base `fr`) : `spec/i18n_spec.rb` + étape CI `missing`/`unused` ; n'ajouter que des clés utilisées par le code (les textes d'un écran arrivent avec son ticket), clés dynamiques dans `ignore_unused`. System specs : Chrome envoie `Accept-Language: fr-FR` (`spec/support/system.rb`).
- **Connexion Google / Apple / lien magique** (GIF-6, derrière `NEW_UI`) :
  - OmniAuth via Devise `:omniauthable` (`omniauth-google-oauth2`, `omniauth-apple`, `omniauth-rails_csrf_protection`), mapping web uniquement (l'API `devise_for` a `skip: :omniauth_callbacks`). Démarrage `POST /auth/:provider` (boutons `button_to`, `data-turbo=false`), retour `/auth/:provider/callback` → `Users::OmniauthCallbacksController`, logique dans `Users::OmniauthAuthenticator` (dry-monads) : identité connue → connexion ; e-mail **vérifié** d'un compte standard **confirmé** → liaison (compte jamais confirmé → refus `:email_taken`, protège du pré-détournement) ; e-mail inconnu **et vérifié** → création (`User.new_without_password`, mot de passe aléatoire, `password_set: false`) ; e-mail inconnu non vérifié → refus `:email_unverified` ; e-mail non vérifié déjà pris (ou profil géré) → refus `:email_taken` ; connecté → liaison au compte courant **seulement si son adresse est confirmée** (`:unconfirmed` sinon, le profil propose de renvoyer le lien de confirmation ; refus aussi si le compte fournisseur est lié ailleurs ou si un autre compte du même fournisseur est déjà lié).
  - Table `identities` (provider, uid, email ; uniques `[provider, uid]` et `[user_id, provider]`). `User#password?` (colonne `password_set`, passe à `true` à tout changement de mot de passe), `User#can_unlink?` (on ne délie pas le dernier moyen de connexion).
  - `lib/omniauth_gate.rb` (middleware devant les stratégies OmniAuth) : 404 sur `/auth/*` si `NEW_UI` est off ; Apple revient en **POST cross-site** (`form_post`) sans le cookie de session SameSite=Lax → la 1re requête renvoie une page qui re-poste les mêmes champs depuis notre origine (`_bounced=1`).
  - Lien magique : `MagicLinkToken` (digest SHA-256 seul en base, 15 min, usage unique par `UPDATE … WHERE used_at IS NULL` atomique), `Users::MagicLinksController` : `/lien-magique` (formulaire, réponse identique et en même temps que le compte existe ou non : recherche et envoi dans `MagicLinkRequestJob`, `rate_limit` 5 / 15 min par conteneur), `GET /lien-magique/:token` = page avec bouton (les scanners d'e-mails préchargent les GET), `POST` = consommation + connexion « remember ». `MagicLinkMailer` (fr / en selon `user.locale`). Purge quotidienne des tokens expirés depuis plus d'un jour (`MagicLinkTokensCleanupJob`, `config/recurring.yml`).
  - Profil, section « Connexion » provisoire (GIF-25) : `/profil/connexion` (`Users::ConnectionsController`) — lier / délier Google et Apple, ajouter un mot de passe (sans mot de passe actuel si `password_set` est faux) ou le changer (`update_with_password`, puis nouveau cookie remember car il est salé par le mot de passe).
  - Variables d'env : `WEB_ORIGIN` (prod, ex. `https://gifters.fr`, `lib/web_origin.rb` : origine unique des URLs de retour OmniAuth et des liens des e-mails — lien magique, confirmation, reset — sinon l'en-tête Host et l'hôte du mailer `APPLICATION_HOST`, celui de l'API) ; `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` (URI de redirection `https://<hôte>/auth/google_oauth2/callback`) ; `APPLE_CLIENT_ID` (Services ID), `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` (.p8, `\n` échappés) — Return URL `https://<hôte>/auth/apple/callback`.
  - Hotwire Native (GIF-26) : Google refuse l'OAuth dans une WebView, il faudra ouvrir `/auth/*` dans `ASWebAuthenticationSession` / Custom Tabs et rapatrier la session ; Sign in with Apple est obligatoire sur iOS dès qu'un fournisseur social est proposé (GIF-27).
  - Confirmation d'e-mail (Devise `:confirmable`, colonnes `confirmation_token` / `confirmed_at` / `confirmation_sent_at`, pas de rétro-remplissage : les comptes existants sont non confirmés) : `allow_unconfirmed_access_for = nil` (connexion jamais bloquée, web comme API), `reconfirmable = false` mais tout changement d'e-mail remet `confirmed_at` à nil, e-mail envoyé seulement si `NEW_UI` (`User#send_confirmation_notification?`), profils gérés exclus. Confirmé aussi par : lien magique consommé (`User#confirm_by_magic_link!` : si le compte n'était pas confirmé et avait un mot de passe, ce mot de passe est **retiré** — il a pu être posé par quelqu'un d'autre — ce qui coupe aussi ses sessions et cookies remember), réinitialisation du mot de passe (`User#reset_password`), création via fournisseur (`skip_confirmation!`). Tout passage de non confirmé à confirmé (`after_update`, quel que soit le chemin) délie les identités Google / Apple : liées avant la confirmation (ex. avant un changement d'e-mail vers l'adresse d'un autre), elles peuvent appartenir au créateur du compte. Un changement d'e-mail invalide le token de confirmation et les liens magiques en attente. Logique regroupée dans le concern `SignInMethods` (inclus après `devise` dans `User`). Routes web `/confirmation`, `/confirmation/nouveau` (`Users::ConfirmationsController`, renvoi à réponse neutre) ; l'API `devise_for` a `skip: %i[omniauth_callbacks confirmations]`. Factory `:user` confirmée par défaut, trait `:unconfirmed`.
  - Specs : `spec/support/omniauth.rb` (`OmniAuth.config.test_mode`, `mock_omniauth`, `mock_omniauth_failure`).
- Interrupteur `NEW_UI` (`lib/new_ui.rb`, désactivé par défaut) : contrainte de route, `GET /` sert `pages#home` quand actif, sinon le JSON historique.
- Assets : Propshaft + importmap (Turbo, Stimulus) + tailwindcss-rails (Tailwind v4, source `app/assets/tailwind/application.css`, build dans `app/assets/builds/`). Dev : `bin/dev` (serveur + watch Tailwind).
- Composants : ViewComponent dans `app/components/` (base `ApplicationComponent`), specs `type: :component` (`locale: :fr` pour rendre en français).
- Design system « Ruban » (`app/components/ruban/`) : composer à partir des atomes (`Icon`, `Pill`, `Thumbnail`, `Input`, `ProgressBar`, `Avatar`, `Button`) plutôt que de dupliquer des classes ; molécules `StatusPill`, `SecretBand`, `AvatarStack`, `Countdown`, `SegmentedControl`, `ProductLinkField`, `GiftCard` (statut par slot `with_status`). Tokens Tailwind dans `app/assets/tailwind/application.css` (couleurs `ruban`, `beurre`, `encre`, `sapin`, `papier`, `kraft`…, `font-display`, `rounded-ruban`, `bg-hachures-secret`, pas d'ombres), miroir Ruby + règles de contraste dans `lib/ruban/palette.rb`. Polices auto-hébergées dans `app/assets/fonts/`. Page `/styleguide` en dev/test uniquement (`StyleguideConstraint`). Un seul bouton `:primary` (rouge) par écran. Montants : `t("ruban.amount")` / `ApplicationComponent#amount`, espaces insécables (un montant ne se coupe jamais). Ids des champs déterministes : passer `id:` si un même champ apparaît deux fois sur la page.
- Fuseau : le serveur reste en **UTC** (pas de `config.time_zone`, jobs et crons Solid Queue en UTC). Le fuseau de l'utilisateur est appliqué par le navigateur : `Ruban::CountdownComponent.new(on:)` envoie la date ISO et le contrôleur Stimulus `countdown` calcule les jours depuis la date locale (le chiffre serveur n'est que provisoire). Afficher toute date/heure dépendant du fuseau de la même façon, côté client.
- System specs : `spec/system/`, Chrome headless via Cuprite. Lancer `bin/rails tailwindcss:build` avant `rspec` si le CSS a changé.
- Jobs : Solid Queue (prod), Cable : Solid Cable (prod), tables dans la base Postgres principale. Process `worker` (`bin/jobs`) dans le `Procfile`.

## CI & Release

- CI `.github/workflows/ci.yml` bloquante : jobs `test` (RuboCop + i18n-tasks + RSpec) et `security` (Brakeman + bundle-audit). Nouvelles offenses RuboCop interdites (historique dans `.rubocop_todo.yml`).
- Release via release-please sur `master` (`version.txt`, `CHANGELOG.md`, tags `vX.Y.Z`), déploiement Scalingo automatique par archive (`deploy.yml`), migrations via `postdeploy` du `Procfile`.
- Commits conventionnels obligatoires.

## Development Guidelines

When working on this project:
- Follow Rails conventions and best practices
- Write tests for all new functionality (TDD: red → green → refactor)
- Use strong parameters in controllers
- Keep models focused with single responsibilities
- Extract complex business logic to service objects
- Ensure proper database indexing for foreign keys and queries
- `# frozen_string_literal: true` est présent sur tous les fichiers — utiliser `String.new` pour les buffers mutables