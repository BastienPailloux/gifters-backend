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
- `GiftIdea` — statuts `proposed → buying → bought`, avec `created_by`, `buyer`, `recipients` (via `GiftRecipient`)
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
- Interrupteur `NEW_UI` (`lib/new_ui.rb`, désactivé par défaut) : contrainte de route, `GET /` sert `pages#home` quand actif, sinon le JSON historique.
- Assets : Propshaft + importmap (Turbo, Stimulus) + tailwindcss-rails (Tailwind v4, source `app/assets/tailwind/application.css`, build dans `app/assets/builds/`). Dev : `bin/dev` (serveur + watch Tailwind).
- Composants : ViewComponent dans `app/components/` (base `ApplicationComponent`), specs `type: :component` (`locale: :fr` pour rendre en français).
- Design system « Ruban » (`app/components/ruban/`) : composer à partir des atomes (`Icon`, `Pill`, `Thumbnail`, `Input`, `ProgressBar`, `Avatar`, `Button`) plutôt que de dupliquer des classes ; molécules `StatusPill`, `SecretBand`, `AvatarStack`, `Countdown`, `SegmentedControl`, `ProductLinkField`, `GiftCard` (statut par slot `with_status`). Tokens Tailwind dans `app/assets/tailwind/application.css` (couleurs `ruban`, `beurre`, `encre`, `sapin`, `papier`, `kraft`…, `font-display`, `rounded-ruban`, `bg-hachures-secret`, pas d'ombres), miroir Ruby + règles de contraste dans `lib/ruban/palette.rb`. Polices auto-hébergées dans `app/assets/fonts/`. Page `/styleguide` en dev/test uniquement (`StyleguideConstraint`). Un seul bouton `:primary` (rouge) par écran. Montants : `t("ruban.amount")` / `ApplicationComponent#amount`, espaces insécables (un montant ne se coupe jamais). Ids des champs déterministes : passer `id:` si un même champ apparaît deux fois sur la page.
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