Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[ new create ]
  resource :approval, only: :show
  namespace :admin do
    root "users#index"
    resources :users, only: [] do
      resource :block, only: %i[ create destroy ]
      resource :approval, only: %i[ create destroy ]
    end
    resources :invitations, only: %i[ create destroy ]
  end
  resource :settings, only: %i[ show update ]
  resources :cards, only: %i[ index edit update destroy ]
  resources :lessons do
    patch :move, on: :member
    resource :share, only: %i[ create destroy ], module: :lessons
    resource :exclusions, only: :destroy, module: :lessons
    resource :listing, only: %i[ create destroy ], module: :lessons
  end
  get "l" => "shared_lessons#index", as: :shared_lessons
  get "l/:share_token" => "shared_lessons#show", as: :shared_lesson
  post "l/:share_token/subscription" => "shared_lessons#subscribe", as: :shared_lesson_subscription
  resource :progress, only: :show, controller: "progress"
  resource :quick_import, only: %i[ new create ]
  resource :backup, only: %i[ show create ]
  resources :api_tokens, only: %i[ create destroy ]
  resource :push_subscription, only: %i[ create destroy ] do
    post :off
  end
  resources :study_sessions, only: %i[ create show ] do
    resources :reviews, only: :create
  end

  post "mcp" => "mcp#create"
  post "mcp/t/:token" => "mcp#create", as: :mcp_secret
  match "mcp(/t/:token)" => "mcp#method_not_allowed", via: %i[ get put patch delete ]

  get "up" => "rails/health#show", as: :rails_health_check
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "home#show"
end
