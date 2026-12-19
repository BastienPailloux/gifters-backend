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
- Auth web par **session cookie** (Devise scope `:user`, routes derrière `NEW_UI`) : `/connexion`, `/deconnexion` (DELETE), `/inscription`, `/mot-de-passe/nouveau`, `/mot-de-passe/modifier` ; contrôleurs `Users::SessionsController` / `PasswordsController` / `RegistrationsController` (layout `auth`), page protégée provisoire `/tableau-de-bord` (`DashboardsController`, GIF-19). Le `devise_for` web est déclaré **avant** celui de l'API dans `config/routes.rb` : `Devise::Mapping.find_scope!(user)` doit renvoyer `:user` (cookie remember, URL stockée, déconnexion). Toujours « se souvenir de moi » (concern `RememberedByDefault`, cookie `remember_user_token` 1 an glissant) pour Hotwire Native. Après connexion : URL demandée (`stored_location_for`) sinon tableau de bord. Comptes `managed` refusés (`active_for_authentication?`, message `devise.failure.account_managed`). Écrans en français (concern `FrenchLocale`, pas dans `ApplicationController` car les contrôleurs Devise de l'API en héritent), traductions `config/locales/devise.fr.yml`, `users.fr.yml`, messages d'erreur via `rails-i18n`. Avec `NEW_UI`, l'e-mail de reset pointe vers Rails (`DeviseMailer#reset_password_url_for`), sinon vers le React.
- Interrupteur `NEW_UI` (`lib/new_ui.rb`, désactivé par défaut) : contrainte de route, `GET /` sert `pages#home` quand actif, sinon le JSON historique.
- Assets : Propshaft + importmap (Turbo, Stimulus) + tailwindcss-rails (Tailwind v4, source `app/assets/tailwind/application.css`, build dans `app/assets/builds/`). Dev : `bin/dev` (serveur + watch Tailwind).
- Composants : ViewComponent dans `app/components/` (base `ApplicationComponent`), specs `type: :component` (`locale: :fr` pour rendre en français).
- Design system « Ruban » (`app/components/ruban/`) : composer à partir des atomes (`Icon`, `Pill`, `Thumbnail`, `Input`, `ProgressBar`, `Avatar`, `Button`) plutôt que de dupliquer des classes ; molécules `StatusPill`, `SecretBand`, `AvatarStack`, `Countdown`, `SegmentedControl`, `ProductLinkField`, `GiftCard` (statut par slot `with_status`). Tokens Tailwind dans `app/assets/tailwind/application.css` (couleurs `ruban`, `beurre`, `encre`, `sapin`, `papier`, `kraft`…, `font-display`, `rounded-ruban`, `bg-hachures-secret`, pas d'ombres), miroir Ruby + règles de contraste dans `lib/ruban/palette.rb`. Polices auto-hébergées dans `app/assets/fonts/`. Page `/styleguide` en dev/test uniquement (`StyleguideConstraint`). Un seul bouton `:primary` (rouge) par écran. Montants : `t("ruban.amount")` / `ApplicationComponent#amount`, espaces insécables (un montant ne se coupe jamais). Ids des champs déterministes : passer `id:` si un même champ apparaît deux fois sur la page.
- Fuseau : le serveur reste en **UTC** (pas de `config.time_zone`, jobs et crons Solid Queue en UTC). Le fuseau de l'utilisateur est appliqué par le navigateur : `Ruban::CountdownComponent.new(on:)` envoie la date ISO et le contrôleur Stimulus `countdown` calcule les jours depuis la date locale (le chiffre serveur n'est que provisoire). Afficher toute date/heure dépendant du fuseau de la même façon, côté client.
- System specs : `spec/system/`, Chrome headless via Cuprite. Lancer `bin/rails tailwindcss:build` avant `rspec` si le CSS a changé.
- Jobs : Solid Queue (prod), Cable : Solid Cable (prod), tables dans la base Postgres principale. Process `worker` (`bin/jobs`) dans le `Procfile`.

## CI & Release

- CI `.github/workflows/ci.yml` bloquante : jobs `test` (RuboCop + RSpec) et `security` (Brakeman + bundle-audit). Nouvelles offenses RuboCop interdites (historique dans `.rubocop_todo.yml`).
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