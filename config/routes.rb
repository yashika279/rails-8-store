Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Called by the platform console to set up a tenant's store (token-protected)
  post "internal/tenants/:slug/provision", to: "internal/provisionings#create", as: :internal_tenant_provision
  resources :products, only: %i[ index show ] do
    resources :subscribers, only: [ :create ]
  end
  resource :unsubscribe, only: [ :show ]

  resources :registrations, only: [ :new, :create ]

  root "products#index"

  # The store owner's admin area (admins of this store only)
  namespace :admin do
    root "dashboard#show"
    resource :settings, only: %i[ show update ] do
      post :test_email
    end
    resources :staff_members, path: "staff", only: %i[ index destroy ]
    resources :staff_invitations, only: %i[ create destroy ] do
      post :resend, on: :member
    end
    resources :products, except: :show
    resources :customers, only: %i[ index show update ] do
      member do
        post :block
        post :unblock
        post :password_reset
      end
    end
    resources :orders, only: %i[ index show update ] do
      patch :status, on: :member
    end
  end
  get "/search", to: "products#search"

  resources :staff_invitations, path: "invitations", param: :token, only: :show do
    post :accept, on: :member
  end

  resource :profile, only: [ :show, :edit, :update ]

  resource :cart, only: [ :show ]
  resources :cart_items, only: [ :create, :update, :destroy ]
  resources :wishlists, only: [ :create, :index, :destroy ] do
    member do
      post :move_to_cart
    end
  end

  resources :addresses do
    member do
      patch :make_default
    end
  end

  resources :orders, only: [ :new, :create, :index, :show ]
  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
