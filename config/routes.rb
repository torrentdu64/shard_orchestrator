Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
  resources :tenants, only: [ :create, :show ]

  # ── Webhook endpoints ──────────────────────────────────────────────────────
  #
  # POST   /webhooks/stripe          ← receive Stripe events
  # POST   /webhooks/github          ← receive GitHub events
  # POST   /webhooks/shopify         ← receive Shopify events
  # POST   /webhooks/iot             ← receive IoT device events
  #
  # GET    /webhooks/stripe/events?source_id=cus_abc123   ← fetch events
  #
  # GET    /webhooks/admin/stats               ← stats across all shards
  # POST   /webhooks/admin/reprocess_failed    ← requeue failed events
  #
  scope :webhooks do
    # Admin routes (defined BEFORE /:source to avoid conflict)
    get  "admin/stats",            to: "webhooks#stats",             as: :webhook_stats
    post "admin/reprocess_failed", to: "webhooks#reprocess_failed",  as: :webhook_reprocess

    # Per-source routes
    get  "/:source/events", to: "webhooks#events",  as: :webhook_events
    post "/:source",        to: "webhooks#receive", as: :webhook_receive
  end
end
