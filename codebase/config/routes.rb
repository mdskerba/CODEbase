Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # The directory is the product. It is the root (P0-4).
  root "directory#index"

  # --- Authentication (P0-1) --------------------------------------------------
  get "sign-in", to: "sessions#new", as: :sign_in
  delete "sign-out", to: "sessions#destroy", as: :sign_out

  # OmniAuth's request phase is POST-only, enforced by
  # omniauth-rails_csrf_protection. A GET here would let any page on the
  # internet start a sign-in for a visitor.
  post "auth/google_oauth2", as: :google_sign_in
  match "auth/google_oauth2/callback", to: "sessions#google_callback", via: [ :get, :post ]
  get "auth/failure", to: "sessions#failure"

  # The consent gate. A first-time sign-in lands here with a verified credential
  # and nothing written to the database yet (P0-9 AC 1).
  get "onboarding/consent", to: "onboarding/consents#show", as: :onboarding_consent
  post "onboarding/consent", to: "onboarding/consents#create"

  # Magic link: request by email, redeem by token.
  post "sign-in/link", to: "magic_links#create", as: :magic_links
  get "sign-in/link/:token", to: "magic_links#show", as: :magic_link

  # --- Profiles (P0-2, P0-5) --------------------------------------------------
  get "onboarding", to: "onboarding#show", as: :onboarding
  patch "onboarding", to: "onboarding#update"
  post "onboarding/skip", to: "onboarding#skip", as: :onboarding_skip
  post "onboarding/finish", to: "onboarding#finish", as: :onboarding_finish

  get "profile/edit", to: "people#edit", as: :edit_profile
  patch "profile", to: "people#update", as: :profile
  resources :people, only: %i[show] do
    # --- Contact relay (P0-6) -------------------------------------------------
    post "contact", to: "contact_requests#create"
    post "block", to: "contact_requests#block"
  end

  # Unauthenticated on purpose: the person clicking may be an alumnus who can
  # no longer sign in, which is when they most need it to work (P0-6 AC 5).
  get "relay/unsubscribe/:token", to: "relay_unsubscribes#show", as: :relay_unsubscribe
  post "relay/unsubscribe/:token", to: "relay_unsubscribes#create"

  # --- Retention (P0-7, P0-8) -------------------------------------------------
  post "freshness/confirm", to: "freshness#confirm", as: :confirm_freshness
  post "freshness/dismiss", to: "freshness#dismiss", as: :dismiss_freshness
  post "freshness/dismiss-graduation", to: "freshness#dismiss_graduation", as: :dismiss_graduation_prompt

  get "digest/unsubscribe/:token", to: "digest_unsubscribes#show", as: :digest_unsubscribe
  post "digest/unsubscribe/:token", to: "digest_unsubscribes#create"

  # --- Privacy and moderation (P0-9, P0-10) -----------------------------------
  namespace :settings do
    get "privacy", to: "privacy#show", as: :privacy
    patch "privacy", to: "privacy#update"

    get "data/export", to: "data#export", as: :data_export
    get "data/export.html", to: "data#export_readable", as: :data_export_readable
    post "data/delete", to: "data#confirm_deletion", as: :request_deletion
  end

  # Reached only from the emailed confirmation link. Irreversible.
  delete "account/delete/:token", to: "settings/data#destroy", as: :confirm_account_deletion

  resources :reports, only: %i[create]

  # --- Selected P1 ------------------------------------------------------------
  resources :saved_searches, only: %i[index create update destroy]
  get "map", to: "map#index", as: :map

  namespace :admin do
    resources :reports, only: %i[index] do
      post :resolve, on: :member
    end
    post "people/:person_id/suspend", to: "reports#suspend", as: :suspend_person
    post "people/:person_id/unsuspend", to: "reports#unsuspend", as: :unsuspend_person

    resources :audit, only: %i[index]

    resources :investors, only: %i[index] do
      member do
        post :publish
        post :decline
        post :merge
      end
    end

    post "investor_ratings/:id/hide", to: "investors#hide_rating", as: :hide_investor_rating
    post "investor_ratings/:id/unhide", to: "investors#unhide_rating", as: :unhide_investor_rating

    # Curated collections. Admin-only on purpose: a member-created list would be
    # a second thing to moderate for nothing the sector facets do not already
    # give, and the value of a list is entirely in it having been chosen.
    resources :investor_lists, only: %i[create update destroy] do
      member do
        post :add_investor
        delete :remove_investor
      end
    end
  end

  # --- Projects (P0-3) --------------------------------------------------------
  resources :projects do
    resources :memberships, only: %i[create], controller: "project_memberships"
  end

  # --- Investors -------------------------------------------------------------
  # Firms only. The rating of a natural person is refused by the schema, not
  # here — see CreateInvestorsAndRatings.
  resources :investors, except: %i[destroy] do
    resources :ratings, only: %i[create update destroy], controller: "investor_ratings"
  end

  # Confirming or declining a credit on someone else's project (story 17).
  post "memberships/:id/confirm", to: "project_memberships#confirm", as: :confirm_membership
  post "memberships/:id/decline", to: "project_memberships#decline", as: :decline_membership

  # Development-only surfaces. A request spec asserts these do not exist
  # outside development.
  if Rails.env.development?
    mount LetterOpenerWeb::Engine, at: "/dev/mails"
    post "dev/sign-in/:person_id", to: "dev/sessions#create", as: :dev_sign_in
    get "dev/sign-in", to: "dev/sessions#new", as: :dev_sign_in_chooser
  end
end
