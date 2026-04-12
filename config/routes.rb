Rails.application.routes.draw do
  devise_for :users

  resources :rooms, only: [ :create, :show ] do
    member do
      get :lobby
      get :waiting
      post :accept_participant
      post :reject_participant
      post :start_recording
      post :stop_recording
      post :end_room
    end
    resources :recordings, only: [ :index, :show ] do
      collection do
        get :all
      end
      member do
        get :download
        get :stream
        post :retry_transcription
      end
    end
  end

  get "join", to: "rooms#join", as: :join_room
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  namespace :admin do
    resources :rooms, only: [ :index ]
  end

  get "my-rooms", to: "home#my_rooms", as: :my_rooms

  # Defines the root path route ("/")
  root "home#index"
end
