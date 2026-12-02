Rails.application.routes.draw do
  root "dashboard#show"
  resource :dashboard, only: :show, controller: "dashboard"

  resource :session, only: %i[new create destroy]
  resource :registration, only: %i[new create]
  resources :passwords, param: :token, only: %i[new create edit update]

  resources :policies do
    resources :installments, only: [] do
      member do
        patch :toggle_paid
      end
    end
    resources :policy_notes, only: %i[create destroy]
  end

  resource :radar, only: :show, controller: "radar"
  resource :protection_gap, only: :show, controller: "protection_gaps"

  resource :whatsapp_message, only: [], controller: "whatsapp_messages" do
    get :preview
    post :log_sent
  end

  resource :settings, only: %i[show update], controller: "settings"

  namespace :portability do
    get :export_csv, to: "exports#csv"
    get :export_json, to: "exports#backup_json"
    post :import_json, to: "imports#create"
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
