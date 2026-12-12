Rails.application.routes.draw do
  devise_for :users, controllers: {
    sessions: 'users/sessions',
    registrations: 'users/registrations',
    confirmations: 'users/confirmations'

  }

  # Routes pour la configuration du mot de passe
  namespace :users do
    resource :password_setup, only: [:show, :update]
  end

  namespace :admin do
    resources :users do
      member do
        patch :suspend
        patch :reactivate
        patch :resend_welcome_email
      end
    end

    # Routes pour la gestion des enquêtes (super admin uniquement)
    resources :surveys do
      member do
        patch :publish
        patch :unpublish
        get :preview
        post :duplicate
        get :results
        get :export_results
        patch :reorder
      end

      resources :survey_sections, except: [:index, :show] do
        resources :questions, except: [:index, :show] do
          resources :question_options, except: [:index, :show]
        end
      end
    end
  end

  # Formulaire de contact public
  get 'contact', to: 'contacts#new', as: :contact
  post 'contact', to: 'contacts#create'
  get 'contact/merci', to: 'contacts#sent', as: :contact_sent

  # Pages légales publiques
  get 'mentions-legales', to: 'legal_pages#mentions_legales', as: :mentions_legales
  get 'confidentialite', to: 'legal_pages#confidentialite', as: :confidentialite
  get 'cgu', to: 'legal_pages#cgu', as: :cgu
  get 'sources-des-donnees', to: 'legal_pages#sources', as: :sources_donnees
  get 'accessibilite', to: 'legal_pages#accessibilite', as: :accessibilite

  # Plan du site pour les moteurs de recherche (déclaré dans public/robots.txt)
  get 'sitemap.xml', to: 'sitemaps#show', as: :sitemap, defaults: { format: :xml }

  # Route pour la page de compte suspendu
  get 'suspended_account', to: 'suspended_accounts#show'

  # Routes pour les enquêtes utilisateurs (communes/EPCI)
  resources :user_surveys do
    collection do
      get :available
      get :compare
    end
    member do
      get :results
      get :export_results
      patch :close
      post :duplicate
    end
  end

  # Routes publiques pour répondre aux enquêtes via token
  get 'survey/:token', to: 'public_surveys#show', as: :public_survey
  post 'survey/:token/submit', to: 'public_surveys#submit_section', as: :submit_section_public_survey
  get 'survey/:token/thank-you', to: 'public_surveys#thank_you', as: :thank_you_public_survey

  # Routes publiques pour répondre aux enquêtes (pour plus tard)
  resources :surveys, only: [:show] do
    member do
      get :participate
      post :submit_response
    end
    resources :survey_responses, only: [:create, :update]
  end

  # Route pour l'autocomplétion des territoires
  get 'territories/autocomplete', to: 'territories#autocomplete'
  # Route pour l'autocomplétion des EPCI
  get 'epcis/autocomplete', to: 'epcis#autocomplete'

  # Routes pour les dashboards
  get 'home_dashboard', to: 'home_dashboard#index'
  get 'dashboard', to: 'dashboard#index'
  get 'epci_dashboard', to: 'epci_dashboard#index'

  # Routes pour le chargement asynchrone des sections du dashboard
  scope 'dashboard' do
    get 'load_synthese', to: 'dashboard#load_synthese'
    get 'load_families', to: 'dashboard#load_families'
    get 'load_households', to: 'dashboard#load_households'
    get 'load_housing', to: 'dashboard#load_housing'
    get 'load_caf_benefits', to: 'dashboard#load_caf_benefits'
    get 'load_revenues_poverty', to: 'dashboard#load_revenues_poverty'
    get 'load_schools', to: 'dashboard#load_schools'
    get 'load_immigration', to: 'dashboard#load_immigration'
    get 'load_local_economy', to: 'dashboard#load_local_economy'
    get 'load_equipment', to: 'dashboard#load_equipment'
    get 'load_health', to: 'dashboard#load_health'
    get 'load_local_life', to: 'dashboard#load_local_life'
    get 'load_seniors', to: 'dashboard#load_seniors'
    get 'load_youth', to: 'dashboard#load_youth'
    get 'load_disability', to: 'dashboard#load_disability'
    get 'load_fragility', to: 'dashboard#load_fragility'
    get 'load_diplomas', to: 'dashboard#load_diplomas'
    get 'load_children_comparison', to: 'dashboard#load_children_comparison'
    get 'load_schooling', to: 'dashboard#load_schooling'
    get 'load_childcare', to: 'dashboard#load_childcare'
    get 'load_employment', to: 'dashboard#load_employment'
    get 'load_family_employment', to: 'dashboard#load_family_employment'
    get 'load_delinquency', to: 'dashboard#load_delinquency'
    get 'clear_cache', to: 'dashboard#clear_cache'
  end

  # Redirection conditionnelle selon le type d'utilisateur
  authenticated :user do
    root to: "application#dashboard_router", as: :authenticated_root
  end


  # Route par défaut
  root "home#index"
end
