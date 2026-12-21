Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[ new create ]
  resources :invitations, only: %i[ index create destroy ]
  resource :settings, only: :show
  resources :cards, only: %i[ index edit update destroy ]
  resource :quick_import, only: %i[ new create ]
  resource :backup, only: %i[ show create ]
  resources :study_sessions, only: %i[ create show ] do
    resources :reviews, only: :create
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "home#show"
end
