Rails.application.routes.draw do
  root "dashboard#show"
  resource :dashboard, only: :show, controller: "dashboard"

  resource :session, only: %i[new create destroy]
  resource :registration, only: %i[new create]
  resources :passwords, param: :token, only: %i[new create edit update]

  get "convite/:token", to: "public/client_onboardings#show", as: :public_client_onboarding
  post "convite/:token", to: "public/client_onboardings#submit"

  resources :clients do
    resource :portal_access, only: %i[create update destroy], controller: "client_portal_accesses"
  end

  # Google Calendar import: OAuth connect/callback (the redirect URI registered at Google is
  # /google/callback), "Importar agora" and disconnect.
  post "google/connect", to: "google_calendar#connect", as: :google_calendar_connect
  get "google/callback", to: "google_calendar#callback", as: :google_calendar_callback
  post "google/sync", to: "google_calendar#sync", as: :google_calendar_sync
  delete "google", to: "google_calendar#destroy", as: :google_calendar_disconnect

  # Agenda: tasks in a month calendar or a list; create and edit open in a modal.
  resources :tasks, path: "agenda", except: :show do
    member do
      patch :toggle
    end
  end

  resources :client_registration_links, only: %i[create destroy]

  resources :policies do
    member do
      patch :toggle_shared
    end
    resources :installments, only: [] do
      member do
        patch :toggle_paid
      end
    end
    resources :policy_notes, only: %i[create destroy]
  end

  resource :anniversary_kanban, only: :show, controller: "anniversary_kanban" do
    patch "policies/:policy_id/move", action: :move, as: :move_policy
  end

  resources :deals, except: :show do
    member do
      patch :move
    end
  end

  # Fases do CRM: the list of funnels, one page per funnel, and its stages edited in a modal.
  namespace :crm do
    resources :pipelines, only: %i[index show], param: :key, path: "funis" do
      resources :stages, only: %i[new create edit update destroy], path: "fases", shallow: true do
        member do
          get :confirm_destroy
          patch :reorder
        end
      end
    end
  end

  resource :radar, only: :show, controller: "radar"
  resource :protection_gap, only: :show, controller: "protection_gaps"

  resource :whatsapp_message, only: [], controller: "whatsapp_messages" do
    get :preview
    post :log_sent
  end

  resource :settings, only: %i[show update], controller: "settings"

  # "Meu perfil": the signed-in user's own data and password (staff; portal clients use portal/profile).
  resource :profile, only: %i[show update] do
    patch :password, action: :update_password
  end

  namespace :admin do
    resources :users, except: :show
  end

  namespace :portal do
    root "policies#index"
    resources :policies, only: %i[index show]
    resource :profile, only: :show do
      patch :password, action: :update_password
    end
  end

  namespace :portability do
    get :export_csv, to: "exports#csv"
    get :export_json, to: "exports#backup_json"
    post :import_json, to: "imports#create"
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
