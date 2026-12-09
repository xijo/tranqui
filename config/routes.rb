Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[ new create ]
  resources :invitations, only: %i[ index create destroy ]
  resource :settings, only: :show

  get "up" => "rails/health#show", as: :rails_health_check

  root "home#show"
end
