Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"

  # New Rails + Hotwire UI, hidden behind the NEW_UI switch (see lib/new_ui.rb).
  constraints(NewUi) do
    root "pages#home", as: :new_ui_root

    # Web authentication by session cookie (Devise scope :user). The API keeps
    # its own stateless JWT scope (:api_v1_user) below. Declared first on
    # purpose: Devise::Mapping.find_scope!(user) returns the first mapping of
    # User, and the remember cookie, stored location and sign out hooks use it.
    scope path_names: { new: 'nouveau', edit: 'modifier' } do
      devise_for :users,
                 path: '',
                 only: %i[sessions passwords omniauth_callbacks confirmations],
                 controllers: { sessions: 'users/sessions', passwords: 'users/passwords',
                                omniauth_callbacks: 'users/omniauth_callbacks',
                                confirmations: 'users/confirmations' },
                 path_names: { sign_in: 'connexion', sign_out: 'deconnexion', password: 'mot-de-passe',
                               confirmation: 'confirmation' }
    end

    devise_scope :user do
      get 'inscription' => 'users/registrations#new', as: :new_user_registration
      post 'inscription' => 'users/registrations#create', as: :user_registration
    end

    # Sign in by a single use link sent by e-mail ("lien magique").
    get 'lien-magique' => 'users/magic_links#new', as: :new_magic_link
    post 'lien-magique' => 'users/magic_links#create', as: :magic_links
    get 'lien-magique/:token' => 'users/magic_links#show', as: :magic_link
    post 'lien-magique/:token' => 'users/magic_links#consume', as: :consume_magic_link

    # Profile, "Connexion" section: linked providers and password.
    scope 'profil/connexion', as: :connections do
      get '' => 'users/connections#show'
      delete 'fournisseurs/:id' => 'users/connections#unlink', as: :identity
      patch 'mot-de-passe' => 'users/connections#update_password', as: :password
    end

    # Profile, "Rappels" section (GIF-16): the three notification switches.
    get 'profil/rappels' => 'users/notification_settings#show', as: :notification_settings
    patch 'profil/rappels' => 'users/notification_settings#update'

    # One click unsubscribe from a type of e-mail (GIF-16), signed token, no session needed.
    # GET shows a button (mail scanners prefetch links); POST is also the RFC 8058 one click target.
    get 'desinscription' => 'unsubscribes#show', as: :unsubscribe
    post 'desinscription' => 'unsubscribes#create'

    get 'tableau-de-bord' => 'dashboards#show', as: :dashboard

    # Invitations v2 (GIF-13) : lien court gifters.fr/i/<code> (page Bienvenue, rejoindre en
    # un clic, demander un nouveau lien s'il a expiré). Universal Links / App Links : GIF-26.
    scope 'i/:code', constraints: { code: /[A-Za-z0-9-]+/ } do
      get '' => 'invitations#show', as: :short_invitation
      post '' => 'invitations#accept', as: :accept_short_invitation
      post 'nouveau-lien' => 'invitations#request_renewal', as: :short_invitation_renewal
    end

    # Liste de souhaits partagée par lien, sans compte (GIF-14).
    get 'l/:token' => 'public_lists#show', as: :public_list
    post 'l/:token/reservations' => 'guest_reservations#create', as: :public_list_reservations
    delete 'l/:token/reservations/:gift_idea_id' => 'guest_reservations#destroy', as: :public_list_reservation
    resource :list_share_link, path: 'partage-de-liste', only: %i[create destroy]

    # Cercle : page provisoire (l'écran complet arrive avec GIF-23) et son lien d'invitation.
    resources :groups, path: 'cercles', only: :show do
      resource :invitation_link, path: 'invitation', only: %i[create destroy], controller: 'group_invitation_links' do
        post :email, path: 'e-mail'
      end
    end

    # Discussion sur un cadeau (GIF-11) : page provisoire, la fiche cadeau (GIF-22) l'intègrera.
    scope 'cadeaux/:gift_idea_id', as: :gift_idea do
      resources :comments, path: 'discussion', only: %i[index create destroy]
    end

    # Language of the interface (cookie, and users.locale when signed in).
    patch 'langue' => 'locales#update', as: :locale
  end

  namespace :api do
    namespace :v1, defaults: { format: :json } do
      devise_for :users,
                 skip: %i[omniauth_callbacks confirmations],
                 controllers: {
                   sessions: 'api/v1/sessions',
                   registrations: 'api/v1/registrations',
                   passwords: 'api/v1/passwords'
                 },
                 path: '',
                 path_names: {
                   sign_in: 'login',
                   sign_out: 'logout',
                   registration: 'signup',
                   password: 'password'
                 }

      resources :users, only: [:index, :show, :update, :destroy] do
        collection do
          get :shared_users
        end
        member do
          patch :update_locale
        end
      end

      resources :children, only: [:index, :show, :create, :update, :destroy]

      resources :groups do
        resources :memberships
        resources :invitations, only: [:index, :create] do
          collection do
            post :send_email
          end
        end
        member do
          delete 'leave'
        end
      end

      resources :gift_ideas do
        member do
          put 'mark_as_buying'
          put 'mark_as_bought'
          put 'cancel_purchase'
          get 'eligible_buyers'
        end
        # Cadeau à plusieurs (GIF-10) : le pot, et la part de l'utilisateur courant
        resource :group_gift, only: %i[create update], controller: 'group_gifts'
        resource :contribution, only: %i[update destroy] do
          post :complete
        end
      end

      # Tirage au sort (GIF-12) : état et cible, réglages (admin), (re)tirage (admin)
      resources :occasions, only: [] do
        resource :secret_santa, only: %i[show update], controller: 'secret_santas' do
          post :draw
        end
      end

      resources :invitations, only: [:show, :destroy], param: :token do
        collection do
          post 'accept'
        end
      end

      # Route pour récupérer les métadonnées d'une URL
      post 'metadata/fetch', to: 'metadata#fetch'

      # Route pour envoyer un message via le formulaire de contact
      post 'contact', to: 'contacts#create'

      # Route pour s'abonner à la newsletter via Brevo
      post 'newsletter/subscribe', to: 'newsletter_subscriptions#create'

      # Route pour se désabonner de la newsletter
      delete 'newsletter/unsubscribe', to: 'newsletter_subscriptions#destroy'

    end
  end

  # Ruban design system: tokens and components, development and test only.
  constraints(StyleguideConstraint) do
    get "styleguide" => "styleguide#show"
  end

  root "home#index"
end
