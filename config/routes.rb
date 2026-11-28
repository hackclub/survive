Rails.application.routes.draw do
  # Redirect to localhost from 127.0.0.1 to use same IP address with Vite server
  constraints(host: "127.0.0.1") do
    get "(*path)", to: redirect { |params, req| "#{req.protocol}localhost:#{req.port}/#{params[:path]}" }
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  get "up" => "rails/health#show", as: :rails_health_check

  get "signin" => "auth#show", as: :signin
  get "auth/hack_club/callback" => "auth#create", as: :hack_club_callback
  get "auth/failure" => "auth#failure", as: :auth_failure
  delete "auth/signout" => "auth#destroy", as: :signout
  get "auth/hackatime/callback" => "hackatime_identities#create", as: :hackatime_callback
  post "webhooks/ari" => "ari_webhooks#create", as: :ari_webhook

  namespace :admin do
    root to: "overview#index"
    resources :gallery_images, only: %i[index create destroy]
    resources :hike_grants, only: %i[index create] do
      member do
        post :decide
        post "participants/:participant_id/issue" => "hike_grants#issue_participant", as: :issue_participant
      end
    end
    resources :audit_logs, only: :index
    get "stats" => "stats#index", as: :stats
    resources :shop_items
    resources :docs, only: %i[index new create edit update destroy]
    resources :orders, only: :index do
      member do
        post "decide"
        post "refund"
      end
    end
    resources :fulfillment, only: :index do
      member { post "fulfill" }
    end
    resources :coins, only: %i[index show] do
      member { post "adjust" }
    end
    resources :users, only: %i[index update] do
      member do
        post "ban"
        delete "ban" => "users#unban"
      end
    end
    resources :reviews, only: :index do
      member do
        post "withdraw"
        post "ingest"
      end
    end
    resources :final_reviews, only: %i[index show] do
      member do
        post "decide"
        delete "claim" => "final_reviews#unclaim"
      end
    end
  end

  resources :hike_grants, only: %i[index create] do
    member do
      post :add_participants
      patch "location" => "hike_grants#update_location", as: :update_location
      post :join
      delete :leave
      post "participants/:participant_id/approve" => "hike_grants#approve_join", as: :approve_join
      post "participants/:participant_id/decline" => "hike_grants#decline_join", as: :decline_join
      post :contribute
      delete "contribute" => "hike_grants#withdraw", as: :withdraw
    end
  end

  get "dashboard" => "dashboard#index", as: :dashboard
  get "camp" => "dashboard#camp", as: :camp
  get "docs" => "docs#show", as: :docs
  get "account" => "accounts#show", as: :account
  patch "account" => "accounts#update"
  post "account/refresh_from_hca" => "accounts#refresh_from_hca", as: :refresh_account_from_hca
  get "shop" => "shop#index", as: :shop
  get "shop/items/:id" => "shop#show", as: :shop_item
  resources :orders, only: %i[index create]
  resources :projects, only: %i[new create show update] do
    member do
      post "hackatime_projects/:hackatime_project_id/link" => "projects#link_hackatime_project", as: :link_hackatime_project
      post "hackatime_projects/:hackatime_project_id/unlink" => "projects#unlink_hackatime_project", as: :unlink_hackatime_project
    end
  end

  root "landing#index"
end
