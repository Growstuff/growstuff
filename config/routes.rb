# frozen_string_literal: true

Rails.application.routes.draw do
  get '/api-docs/v1/swagger.json', to: 'api/docs#show', defaults: { format: :json }
  mount Rswag::Ui::Engine => '/api-docs'
  get '/robots.txt' => 'robots#robots'
  get '/dont-crawl-me' => proc { [403, { 'Content-Type' => 'text/plain' }, ['Forbidden']] }

  resources :garden_types
  resources :plant_parts
  resources :domesticated_animals, except: :index do
    resources :weights, only: %i(create destroy), controller: 'domesticated_animals/weights'
    resources :eggs, only: %i(create destroy), controller: 'domesticated_animals/eggs'
  end
  resource :animal_prompt_dismissal, only: :create, controller: 'domesticated_animals/prompt_dismissals'

  devise_for :members, controllers: {
    confirmations:      "confirmations",
    registrations:      "registrations",
    passwords:          "passwords",
    sessions:           "sessions",
    omniauth_callbacks: "omniauth_callbacks"
  }
  devise_scope :member do
    get '/members/unsubscribe/:message' => 'members#unsubscribe', as: 'unsubscribe_member'
    post '/members/regenerate_api_token' => 'registrations#regenerate_api_token', as: 'regenerate_api_token'
    delete '/members/destroy_api_token' => 'registrations#destroy_api_token', as: 'destroy_api_token'
  end
  match '/members/:id/finish_signup' => 'members#finish_signup', via: %i(get patch), as: :finish_signup

  resources :authentications, only: %i(create destroy) do
    get :connected, on: :collection
  end

  # Connecting apps with OAuth. See config/initializers/doorkeeper.rb.
  use_doorkeeper do
    controllers authorizations: 'oauth/authorizations', authorized_applications: 'oauth/authorized_applications'
    skip_controllers :applications, :token_info
  end

  get Atproto::ClientConfig::METADATA_PATH => 'oauth_client_metadata#show', as: :oauth_client_metadata

  get "home/index"
  get '/community-gardens', to: 'home#community_gardens'
  get '/releases', to: 'home#releases', as: :releases
  patch '/my/location', to: 'member_locations#update', as: :member_location
  delete '/my/location', to: 'member_locations#destroy'
  patch '/my/name', to: 'member_names#update', as: :member_name
  patch '/my/email', to: 'member_emails#update', as: :member_email
  post '/my/email/decline', to: 'member_emails#decline', as: :decline_member_email
  post '/my/email/resend', to: 'member_emails#resend', as: :resend_member_email
  get '/suggestions', to: 'suggestions#index', as: :suggestions
  get '/suggestions/seasons/:season', to: 'suggestions#season', as: :suggestions_season, defaults: { format: :json }
  patch '/my/suggestions', to: 'suggestions#update', as: :my_suggestions
  post '/my/dismissed_crops', to: 'crop_dismissals#create', as: :crop_dismissals
  post '/my/suggested_jobs', to: 'suggested_jobs#create', as: :suggested_jobs
  delete '/my/dismissed_crops', to: 'crop_dismissals#destroy_all'
  get '/my/neighbours', to: 'neighbours#show', as: :neighbours
  get '/my/neighbours/feed', to: 'neighbours#feed', as: :neighbours_feed
  post '/my/dismissed_members', to: 'member_dismissals#create', as: :member_dismissals
  root to: 'home#index'

  concern :has_photos do
    resources :photos, only: :index
  end

  # Before the gardens resource, so "nursery" isn't taken for a garden's slug.
  # Opening and closing your own garden stall.
  resource :stall, only: :update do
    resource :opening, only: %i(create destroy), module: :stalls
    resources :seeds, only: %i(new create destroy), module: :stalls
  end

  # A friend claiming a packet on someone's stall, or changing their mind.
  resources :stall_seeds, only: [] do
    resource :claim, only: %i(create destroy), module: :stalls
  end

  resource :nursery, only: %i(show create) do
    get :panel
    resource :decline, only: :create, module: :nurseries
  end

  resources :gardens, concerns: :has_photos, param: :slug do
    get 'timeline' => 'charts/gardens#timeline', constraints: { format: 'json' }
    post 'make_nursery' => 'gardens#make_nursery', on: :member
    post 'stop_nursery' => 'gardens#stop_nursery', on: :member

    resources :garden_collaborators
    resource :location, only: %i(update destroy), controller: 'garden_locations'
  end

  # What the record harvest and save seeds dialogs offer to choose from.
  get 'planting_picker' => 'planting_pickers#show', as: :planting_picker

  resources :plantings, concerns: :has_photos, param: :slug do
    resources :harvests
    resources :seeds
    resource :origin, only: :update, module: :plantings
    resources :observations, only: %i(create update destroy), module: :plantings
    collection do
      get 'crop/:crop' => 'plantings#index', as: 'plantings_by_crop'
    end
    member do
      post :transplant
    end
  end

  resources :seeds, concerns: :has_photos, param: :slug do
    get :barcode_match, on: :collection
    post :import_product_photo, on: :member
    get :product_photos, on: :member
    resource :crop_change, only: %i(show update), module: :seeds
    resource :suggestions, only: %i(create update destroy), module: :seeds
    get :suggestions, on: :collection, to: 'seeds/suggestions#index'
    get 'plantings' => 'plantings#index'
    get 'crop/:crop' => 'seeds#index', as: 'seeds_by_crop', on: :collection
  end

  resources :harvests, concerns: :has_photos, param: :slug do
    get 'crop/:crop' => 'harvests#index', as: 'harvests_by_crop', on: :collection
  end

  resources :posts do
    get 'author/:author' => 'posts#index', as: 'by_author', on: :collection
    post :preview, on: :collection
    get :link_suggestions, on: :collection
  end

  resources :scientific_names do
    collection do
      get :gbif_suggest
    end
  end
  resources :alternate_names
  resources :plant_parts
  resources :photos do
    post :refresh, on: :member
  end

  resources :photo_associations, only: %i(update destroy)

  resources :crops, param: :slug, concerns: :has_photos do
    get 'harvests' => 'harvests#index'
    get 'plantings' => 'plantings#index'
    get 'seeds' => 'seeds#index'

    get 'places' => 'places#index'
    resources :jobs, only: :create, controller: 'crop_jobs'
    resources :photos, only: %i(new create), controller: 'crop_photos'
    get 'members' => 'members#index'

    # Charts json
    get 'sunniness' => 'charts/crops#sunniness', constraints: { format: 'json' }
    get 'planted_from' => 'charts/crops#planted_from', constraints: { format: 'json' }
    get 'harvested_for' => 'charts/crops#harvested_for', constraints: { format: 'json' }
    post :gbif
    get :sowing_info, on: :member
    get :history, on: :member

    collection do
      get 'requested'
      get 'wrangle'
      get 'hierarchy'
      get 'search'
      get 'data_improvement'
    end
  end

  namespace :admin do
    resources :crops, only: [] do
      get :recently_edited, on: :collection
    end
    resource :crop_merge, only: %i(show create), path: 'crops/merge'
    resources :versions, only: [] do
      post :revert, on: :member, as: :revert
    end
  end

  resources :comments
  # Observations have no page of their own, so a link to one goes to where it is shown.
  get '/observations/:id', as: :observation, to: redirect { |params, _request|
    observation = Observation.find(params[:id])
    planting = observation.planting || raise(ActiveRecord::RecordNotFound)
    Rails.application.routes.url_helpers.planting_path(planting, anchor: "observation-#{observation.id}")
  }
  get '/updates/:id', as: :day_update, to: redirect { |params, _request|
    Rails.application.routes.url_helpers.member_path(DayUpdate.find(params[:id]).owner)
  }
  resources :forums

  resources :follows, only: %i(create destroy)
  resources :blocks, only: %i(create destroy)

  post 'likes' => 'likes#create'
  delete 'likes' => 'likes#destroy'

  # The timeline became the friends and neighbours page.
  get '/timeline', to: redirect('/my/neighbours')

  resources :members, param: :slug do
    # The next days of a profile's activity, for "Show earlier days".
    get 'feed', to: 'member_feeds#show'
    resource :stall, only: :show
    resources :domesticated_animals, only: :index
    # Before the gardens resource, so "inactive" isn't taken for a garden's slug.
    get 'gardens/inactive' => 'gardens#inactive', as: :inactive_gardens
    # param: :slug to match the top-level gardens resource, so the controller's
    # load_and_authorize_resource (id_param: :slug) finds the garden here too.
    resources :gardens, param: :slug do
      member do
        get 'layout', to: 'gardens#layout'
        # Same URL, saving the whole arrangement at once. See GardensController#update_layout.
        patch 'layout', to: 'gardens#update_layout', as: :update_layout
      end
    end
    resources :seeds
    resources :plantings
    resources :harvests
    resources :posts
    resources :jobs, except: :show

    resources :follows
    get 'followers' => 'follows#followers'
    resources :blocks, only: %i(create destroy)
  end

  resources :messages, only: %i(new create)
  resources :notifications, only: %i(index show) do
    collection do
      post :read_all
      get :menu
    end
  end
  get 'jobs/suggestions' => 'job_suggestions#index', as: :job_suggestions
  resources :job_ideas, only: %i(index create) do
    post :hide, on: :collection
  end
  resources :jobs, param: :slug, except: :show
  # Jobs have no page of their own either. After the routes above, so as not to catch /jobs/new.
  get '/jobs/:slug', to: redirect { |params, _request|
    Rails.application.routes.url_helpers.member_jobs_path(Job.friendly.find(params[:slug]).owner)
  }
  resources :conversations, only: %i(index show update)

  resources :places, only: %i(index show), param: :place do
    get 'search', on: :collection
    get 'suggest', on: :collection
  end

  get 'auth/:provider/callback' => 'authentications#create'
  get 'members/auth/:provider/callback' => 'authentications#create'

  scope :admin do
    get '/' => 'admin#index', as: 'admin'
  end

  namespace :admin do
    resources :members, param: :slug do
      post :bulk_ban, on: :collection
      post :restore, on: :member
    end
    resources :roles
    resources :features, only: %i(index update) do
      post :add_member, on: :member
      delete :remove_member, on: :member
    end
    resources :reminder_stats, only: :index
    get 'climate/members' => 'climate_coverage#members', as: :climate_members
    get 'climate/gardens' => 'climate_coverage#gardens', as: :climate_gardens
    resources :job_templates, only: :index
    get 'ecocrop', to: 'ecocrop_data#index', as: :ecocrop_data
    get 'ecocrop/search', to: 'ecocrop_data#search', as: :search_ecocrop_data
    post 'ecocrop/:id/link', to: 'ecocrop_data#link', as: :link_ecocrop_data
    delete 'ecocrop/:id/link', to: 'ecocrop_data#unlink'
    post 'ecocrop/:id/crop', to: 'ecocrop_data#create_crop', as: :create_crop_ecocrop_data
    resources :crops, param: :slug do
      resources :crop_companions
      resources :crop_job_templates, path: 'job_templates', except: :show
    end
  end

  # What can be done to each is declared by its resource, which is also where the API docs read it from.
  scope path: ApplicationResource.endpoint_namespace, module: 'api/v1', as: :api_v1, defaults: { format: :jsonapi } do
    get 'crops/search', to: 'crops#search'
    [CropResource, GardenResource, HarvestResource, JobResource,
     MemberResource, PhotoResource, PlantingResource, SeedResource].each do |resource|
      resources resource.type, only: resource.endpoint[:actions]
    end
  end

  # The MCP endpoint, for members' AI assistants. See app/mcp/growstuff_mcp.rb and docs/plans/mcp-server.md.
  mount ->(env) { GrowstuffMcp::Endpoint.call(env) }, at: '/mcp'
  get '/.well-known/oauth-protected-resource/mcp' => 'mcp_metadata#show', as: :mcp_metadata

  get '/.well-known/acme-challenge/:id' => 'pages#letsencrypt'

  get '/about' => 'pages#about', as: :about
  get '/policy' => 'pages#policies', as: :policies
  get '/policy/tos' => 'pages#tos', as: :policy_tos
  get '/policy/privacy' => 'pages#privacy', as: :policy_privacy
  get '/policy/api' => 'pages#data_use', as: :policy_data_use
  get '/policy/community' => 'pages#community_guidelines', as: :policy_community
  get '/policy/copyright' => 'pages#copyright', as: :policy_copyright
  get '/support' => 'pages#support', as: :support
  get '/about/contact' => 'pages#contact', as: :contact
end
