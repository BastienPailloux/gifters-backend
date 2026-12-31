# 🎁 Gifters Backend API

[![Ruby](https://img.shields.io/badge/Ruby-3.4.13-red)](https://www.ruby-lang.org/)
[![Rails](https://img.shields.io/badge/Rails-8.0.3-red)](https://rubyonrails.org/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15.x-blue)](https://www.postgresql.org/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![CI Status](https://github.com/BastienPailloux/gifters-backend/actions/workflows/ci.yml/badge.svg)](https://github.com/BastienPailloux/gifters-backend/actions/workflows/ci.yml)
[![Maintainability](https://img.shields.io/badge/Maintainability-A-brightgreen)](https://codeclimate.com)
[![Test Coverage](https://img.shields.io/badge/Coverage-88.46%25-brightgreen)](https://codecov.io)

> The backend API for Gifters, an open-source application that helps you manage your gift ideas and events with friends and family.
> The project is still on going, not all functionnalities are implemented or are susceptible of changes

## ✨ Features

- 🔐 Secure user authentication system with JWT
- 👥 Group and membership management - DONE
- 🎁 Gift ideas and wishlists management - DONE
- 👶 Managed accounts (children/dependents) - ONGOING
- 🔗 Share a wish list by link, reservable without an account - DONE (web UI, GIF-14)
- 📅 Events and reminders - NOT YET STARTED
- 🔍 Search and filtering capabilities - NOT YET STARTED
- 📊 RESTful API with comprehensive documentation
- 🧪 Extensive test coverage with RSpec
- 🚀 CI/CD pipeline with GitHub Actions

## 🚀 Getting Started

### Prerequisites

- Ruby 3.4.x
- PostgreSQL 15.x+
- Bundler
- (Optional) Docker & Docker Compose for containerized setup

### Installation

#### Standard Setup

1. Clone the repository:
   ```bash
   git clone https://github.com/BastienPailloux/gifters-backend.git
   cd gifters-backend
   ```

2. Install dependencies:
   ```bash
   bundle install
   ```

3. Set up environment variables:
   ```bash
   cp .env.example .env
   ```
   Edit the `.env` file to include your database credentials and other required configuration.

4. Setup the database:
   ```bash
   bin/rails db:create db:migrate db:seed
   ```

### Development

Start the Rails server:

```bash
bin/rails server   # API only
# or
bin/dev            # Rails server + Tailwind CSS watcher (HTML UI)
```

The API will be available at http://localhost:3000/api/v1.

The new Rails + Hotwire UI (redesign "Ruban") is hidden behind the `NEW_UI`
switch, disabled by default. Set `NEW_UI=true` to serve the HTML pages
(`GET /` then renders `pages#home` instead of the JSON welcome message).

With `NEW_UI`, the web screens sign in with a Devise **session cookie**
(scope `:user`): `/connexion`, `/inscription`, `/mot-de-passe/nouveau`,
`DELETE /deconnexion`. The "remember me" cookie is always set (1 year,
sliding) so the Hotwire Native apps stay signed in. The JSON API keeps its
stateless JWT and never reads the session.

### Design system "Ruban"

- **Tokens** (Tailwind `@theme`, `app/assets/tailwind/application.css`): colors
  `ruban`, `beurre`, `encre`, `sapin`, `papier`, `kraft` (+ shades), fonts
  `font-display` (Bricolage Grotesque) and `font-sans` (Inter), radius
  `rounded-ruban` (16 px). Shadow utilities are disabled (no drop shadows).
- **Fonts** are self-hosted in `app/assets/fonts/` (SIL OFL), no Google Fonts call.
- **Contrast**: `lib/ruban/palette.rb` mirrors the colors and lists the allowed
  text/background pairs (≥ 4.5:1, WCAG AA); `spec/lib/ruban/palette_spec.rb`
  checks the ratios and that the Ruby palette matches the CSS tokens.
  Never put Ruban text on Kraft (use `ruban-fonce`) nor muted text on Beurre.
- **Components** (`app/components/ruban/`, ViewComponent), from atoms to molecules:
  `Icon`, `Pill`, `Thumbnail`, `Input` (`shape: :pill` for a message field),
  `ProgressBar`, `Avatar`, `Button` (one `:primary` per screen, `:ink` next to a
  field) → `StatusPill`, `SecretBand`, `AvatarStack`, `Countdown`,
  `SegmentedControl`, `ProductLinkField`, `GiftCard` (status via the
  `with_status` slot), `GroupGift` (pot of a shared gift), `Discussion`
  (live messages of a gift, with `Comment` and `CommentForm`), `SecretSanta`
  (Secret Santa draw of an occasion: "Tu offres à Marc · budget 40 €"),
  `Activity` (one line of the "Dans tes cercles" feed: "Claire a ajouté
  3 souhaits pour Noël · il y a 2 h").
- **Styleguide**: http://localhost:3000/styleguide (development and test only).

### Languages (FR / EN)

The HTML UI is in French or English. The locale of a request is, in order:
the user's `locale`, the `locale` cookie, the `Accept-Language` header, French
(`LocalePreference`, `Localization` concern). The language switcher
(`Ruban::LocaleSwitcherComponent`, `PATCH /langue`) stores the choice in the
cookie, and in `users.locale` when signed in. The JSON API keeps its default
locale. Dates: `DatesHelper` (« Jeudi 24 décembre », « il y a 2 h », « J-7 »),
plurals and month names from `rails-i18n`.

French is the base locale: check the translation keys with

```bash
bundle exec i18n-tasks missing   # also run in CI and in spec/i18n_spec.rb
bundle exec i18n-tasks unused
```

### Testing

Run the test suite (system specs in `spec/system` use headless Chrome via Cuprite,
and need the Tailwind CSS build):

```bash
bin/rails tailwindcss:build
bin/rails spec
# or
bundle exec rspec

# Run tests with coverage report
COVERAGE=true bundle exec rspec
```

### API Documentation

NOT YET IMPLEMENTED
We will use Swagger for API documentation. After starting the server, you can access the documentation at:

```
http://localhost:3000/api-docs
```

## 🧩 Project Structure

```
backend-gifters/
├── app/                        # Application code
│   ├── assets/                 # Propshaft assets (tailwind/ source, builds/ output)
│   ├── components/             # ViewComponents of the HTML UI
│   ├── javascript/             # Importmap JS: Turbo + Stimulus controllers
│   ├── controllers/            # HTML controllers (ApplicationController) + API controllers
│   │   └── api/v1/            # API v1 endpoints
│   │       ├── groups_controller.rb
│   │       ├── children_controller.rb
│   │       └── ...
│   ├── models/                # Models
│   │   ├── concerns/          # Reusable model concerns
│   │   │   └── childrenable.rb
│   │   ├── user.rb
│   │   ├── group.rb
│   │   └── ...
│   ├── policies/              # Pundit authorization policies
│   │   ├── concerns/          # Reusable policy concerns
│   │   │   └── child_authorization.rb
│   │   ├── application_policy.rb
│   │   ├── group_policy.rb
│   │   ├── gift_idea_policy.rb
│   │   └── ...
│   ├── services/              # Service objects
│   ├── serializers/           # ActiveModel Serializers
│   └── views/                 # Jbuilder views
│       └── api/v1/groups/    # Group JSON templates
│           ├── _group.json.jbuilder    # Reusable partial
│           ├── index.json.jbuilder     # List/Hierarchical view
│           ├── show.json.jbuilder      # Detail view
│           ├── create.json.jbuilder    # Create response
│           └── update.json.jbuilder    # Update response
├── config/                    # Configuration files
├── db/                        # Database migrations and seeds
│   └── migrate/              # Migration files
│       ├── *_add_parent_and_account_type_to_users.rb
│       └── *_allow_nil_email_in_user.rb
├── lib/                       # Library code
├── spec/                      # RSpec tests (638+ examples)
│   ├── models/               # Model tests
│   │   ├── concerns/         # Concern tests
│   │   │   └── childrenable_spec.rb
│   │   └── user_spec.rb
│   ├── policies/             # Policy tests
│   │   ├── group_policy_spec.rb
│   │   ├── gift_idea_policy_spec.rb
│   │   └── ...
│   ├── requests/             # Request/Integration tests
│   │   └── api/v1/
│   │       ├── groups_spec.rb
│   │       └── children_spec.rb
│   └── views/                # View/Jbuilder tests
│       └── api/v1/groups/
│           ├── _group.json.jbuilder_spec.rb
│           ├── index.json.jbuilder_spec.rb
│           └── ...
└── .env.example              # Example environment variables
```

## 📝 Database Schema

Here's a simplified overview of our database schema:

```
users                # User accounts
  ├── parent_id      # Reference to parent user (for managed accounts)
  ├── account_type   # 'standard', 'managed' or 'guest' (link visitor)
  ├── groups         # Groups that users belong to
  ├── memberships    # User membership in groups
  ├── gift_ideas     # Gift ideas created by users
  ├── events         # Events created by users
  ├── invitations    # Invitations to join a Group
  ├── list_share_links # Revocable links to the wish list (GIF-14)
  └── children       # Child (managed) accounts
```

## 🛠️ Technologies

### Core Stack
- **Ruby 3.4.13**: Programming language
- **Rails 8.0.3**: Web framework
- **PostgreSQL 15.x**: Database
- **Puma**: Web server

### Authentication & Security
- **JWT (JSON Web Tokens)**: Stateless authentication
- **Session cookie** (Devise, `NEW_UI` only): web sign in for the Rails + Hotwire screens
- **OmniAuth** (`NEW_UI` only): sign in with Google and Apple (`identities` table), env vars `WEB_ORIGIN` (web UI origin for OmniAuth callbacks and email links), `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `APPLE_CLIENT_ID`, `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY`
- **Magic link** (`NEW_UI` only): single use sign in link by email, valid 15 minutes
- **Email confirmation** (Devise `:confirmable`, emails sent with `NEW_UI` only): never blocks sign in, required before Google / Apple are linked automatically to an existing account
- **Devise**: User authentication framework
- **Devise-JWT**: JWT integration for Devise
- **Pundit**: Authorization framework for fine-grained access control

### HTML UI (Hotwire)
- **Turbo + Stimulus** via **importmap**, assets served by **Propshaft**
- **Tailwind CSS v4** via tailwindcss-rails
- **ViewComponent**: reusable, testable view components

### Background jobs & real time
- **Solid Queue**: Active Job backend (production), run by the `worker` process (`bin/jobs`)
- **Solid Cable**: Action Cable / Turbo Streams adapter (production)
- Both store their data in the primary PostgreSQL database
- **Reminders and notifications by email** (`NEW_UI` only): daily recurring jobs in `config/recurring.yml` (`OccasionRemindersJob` for occasions in 30 and 7 days, `NewWishesDigestJob` for the daily digest of new wishes), discussion notifications grouped 10 minutes after a message; idempotent (`notifications` table, one key per person), one click unsubscribe, three switches per user at `/profil/rappels`

### API & Views
- **Jbuilder**: JSON template engine for API responses
- **ActiveModel::Serializers**: JSON serialization
- **CORS**: Cross-Origin Resource Sharing support

### Testing & Quality
- **RSpec**: Testing framework
- **FactoryBot**: Test data generation
- **SimpleCov**: Code coverage analysis
- **Shoulda Matchers**: RSpec matchers for common use cases
- **Pundit Matchers**: RSpec matchers for testing authorization policies
- **Capybara + Cuprite**: system specs in headless Chrome

### Development Tools
- **RuboCop**: Ruby code analyzer and formatter
- **Brakeman**: Security vulnerability scanner
- **Bundle Audit**: Gem vulnerability checker
- **i18n-tasks**: missing and unused translation keys

## 🔄 CI/CD

### ✅ Intégration Continue (CI)

Le workflow `.github/workflows/ci.yml` tourne sur chaque PR et chaque push vers `develop` / `master`. Tous les contrôles sont **bloquants** :

- **`test`** : RuboCop (offenses historiques listées dans `.rubocop_todo.yml`), build Tailwind, puis RSpec avec SimpleCov (system specs comprises, Chrome headless), sur Postgres
- **`security`** : Brakeman (faux positifs justifiés dans `config/brakeman.ignore`) et bundle-audit

### 🚀 Release & déploiement

- `develop` = intégration, `master` = production, merge uniquement par PR avec CI verte.
- Commits conventionnels obligatoires (`feat:`, `fix:`, `chore:`…) : ils pilotent la version (`version.txt`) et le `CHANGELOG.md`.
- Livrer : PR `develop → master`, puis merger la PR `chore(master): release X.Y.Z` ouverte par release-please (`.github/workflows/release.yml`) → tag `vX.Y.Z` + GitHub Release + déploiement Scalingo automatique + PR de back-merge `master → develop`.
- Les migrations sont jouées par `postdeploy: bundle exec rails db:migrate` (`Procfile`).
- Le `Procfile` déclare aussi un process `worker` (Solid Queue, `bin/jobs`) : il doit être scalé à 1 container sur Scalingo, sinon les jobs (dont les mails `deliver_later`) ne sont pas exécutés.
- Utiliser *merge commit* (pas de squash) pour la PR `develop → master` et la PR de back-merge.
- Déploiement par archive via `.github/workflows/deploy.yml` ; redéployer un tag à la main : Actions → *Deploy* → *Run workflow*.
- Hotfix : `hotfix/*` depuis `master` → PR vers `master`.
- Secrets requis : `RAILS_MASTER_KEY`, `RELEASE_PLEASE_TOKEN`, `SCALINGO_API_TOKEN`.

### 🔧 Maintenance automatisée

- **Dependabot** : Mises à jour automatiques des dépendances via des pull requests

## 🔒 Security

- **Authentication**: JWT tokens pour tous les endpoints protégés
- **Authorization**: Pundit policies pour contrôle d'accès fin-grain
- **CORS**: Protection contre les requêtes cross-origin non autorisées
- **Rate limiting**: Protection contre les abus
- **SQL injection**: Protection via ActiveRecord
- **XSS**: Protection automatique Rails
- **Regular updates**: Mises à jour de sécurité via Dependabot

## 🤝 Contributing

We welcome contributions to Gifters Backend! Please follow these steps:

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/your-feature-name`
3. Commit your changes: `git commit -m 'Add some feature'`
4. Push to the branch: `git push origin feature/your-feature-name`
5. Open a Pull Request

Please make sure to update tests as appropriate and follow our code style.

### Development Guidelines

- Follow Ruby and Rails best practices
- Write tests for all new features (models, controllers, views)
- Follow the existing coding style
- Document new API endpoints
- Update API documentation when changing endpoints
- Use Jbuilder views for JSON responses (separation of concerns)
- Extract reusable logic into concerns
- Ensure test coverage remains above 85%

## 🏗️ Architecture & Design Patterns

### Concerns
We use Rails Concerns to encapsulate reusable logic:
- Self-referencing associations
- Scopes and helper methods
- Can be included in any model needing parent-child functionality

### Jbuilder Views
API responses are rendered using Jbuilder templates:
- **Separation of concerns**: Presentation logic separate from controllers
- **Reusable partials**: DRY principle with shared templates
- **Hierarchical data**: Easy nested JSON structures
- **Performance**: Optimized eager loading

### Testing Strategy
- **Model tests**: Validations, associations, methods
- **Policy tests**: Authorization rules avec `pundit-matchers`
- **Controller tests**: Request specs for API endpoints
- **View tests**: Jbuilder template rendering
- **Integration tests**: End-to-end user flows

### Performance Optimizations
- **Eager loading**: `.includes()` to prevent N+1 queries
- **Scopes**: Database-level filtering
- **Policy scopes**: Nombre fixe de requêtes (pas de N+1)
- **Authorization caching**: Queries optimisées pour relations parent-enfant
- **Partial caching**: Future implementation for frequently accessed data

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgements

- [Ruby on Rails](https://rubyonrails.org/)
- [PostgreSQL](https://www.postgresql.org/)
- [RSpec](https://rspec.info/)

## 📞 Contact

For any questions or suggestions, please open an issue on GitHub or contact the maintainers directly.
