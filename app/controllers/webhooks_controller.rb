# ─── REAL-WORLD SHARDING USE CASES ──────────────────────────────────────────
#
#  1. PAYMENT WEBHOOKS (Stripe / Paddle)
#     Shard key = customer_id  → all events for a customer land on the same DB.
#     Benefit: querying a customer's full payment history hits ONE shard.
#
#  2. MULTI-TENANT SAAS
#     Shard key = tenant_id / organisation_id.
#     Benefit: tenant data isolation, can delete/export one shard for GDPR.
#
#  3. IOT / SENSOR DATA
#     Shard key = device_id.
#     Benefit: time-series data per device stays co-located.
#
#  4. GITHUB / GITLAB WEBHOOKS
#     Shard key = repository_id.
#     Benefit: all CI events for a repo are on one shard → fast pipeline queries.
#
#  5. E-COMMERCE (Shopify / WooCommerce)
#     Shard key = shop_id.
#     Benefit: shop owner analytics never touch other shops' partitions.
#
# ─────────────────────────────────────────────────────────────────────────────

class WebhooksController < ApplicationController
  # Skip Rails CSRF — webhooks come from external services.
  skip_before_action :verify_authenticity_token

  before_action :extract_shard_key
  before_action :verify_signature, only: [ :receive ]

  # ── POST /webhooks/:source
  # Receives an inbound webhook, routes it to the correct shard.
  #
  # Expected JSON body (example):
  #   {
  #     "id":         "evt_123",
  #     "source_id":  "cus_abc",       ← shard key (customer / tenant / device)
  #     "event_type": "payment.succeeded",
  #     "data": { ... }
  #   }
  #
  def receive
    result = ShardRouter.with_shard(@shard_key) do
      WebhookEvent.create!(
        source_id:   @shard_key,
        source_type: params[:source],          # e.g. "stripe"
        event_type:  webhook_params[:event_type],
        payload:     webhook_params[:data].to_unsafe_h,
        status:      :pending,
        shard_key:   @shard_key
      )
    end

    render json: {
      status:   "accepted",
      event_id: result.id,
      shard:    ShardRouter.info(@shard_key)
    }, status: :accepted

  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.message }, status: :unprocessable_entity
  rescue StandardError => e
    Rails.logger.error("[WebhooksController] #{e.class}: #{e.message}")
    render json: { error: "internal_error" }, status: :internal_server_error
  end

  # ── GET /webhooks/:source/events
  # Retrieve events for a specific source_id from the correct shard.
  #
  # Query params:
  #   source_id  – required, the entity whose events you want
  #   status     – optional filter: pending | processed | failed
  #   limit      – optional, default 50
  #
  def events
    events = ShardRouter.with_shard(@shard_key) do
      scope = WebhookEvent
                .where(source_id: @shard_key, source_type: params[:source])
                .order(created_at: :desc)
                .limit(params.fetch(:limit, 50).to_i.clamp(1, 500))

      scope = scope.where(status: params[:status]) if params[:status].present?
      scope.to_a  # materialise inside the shard connection block
    end

    render json: {
      shard:  ShardRouter.info(@shard_key),
      count:  events.size,
      events: events.map { |e| serialize_event(e) }
    }
  end

  # ── GET /webhooks/admin/stats
  # Fan-out read: query ALL shards and aggregate stats.
  # Useful for admin dashboards.
  #
  def stats
    results = ShardRouter.all_shards.map do |shard|
      ActiveRecord::Base.connected_to(shard: shard, role: :writing) do
        {
          shard:       shard,
          total:       WebhookEvent.count,
          pending:     WebhookEvent.pending.count,
          processed:   WebhookEvent.processed.count,
          failed:      WebhookEvent.failed.count,
          latest:      WebhookEvent.order(created_at: :desc).pick(:created_at)
        }
      end
    end

    render json: {
      shards:      results,
      grand_total: results.sum { |r| r[:total] }
    }
  end

  # ── POST /webhooks/admin/reprocess
  # Reprocess all failed events across all shards.
  #
  def reprocess_failed
    reprocessed = 0

    ShardRouter.all_shards.each do |shard|
      ActiveRecord::Base.connected_to(shard: shard, role: :writing) do
        WebhookEvent.failed.find_each do |event|
          WebhookProcessorJob.perform_later(event.id, shard.to_s)
          event.update!(status: :pending)
          reprocessed += 1
        end
      end
    end

    render json: { reprocessed: reprocessed }
  end

  private

  # ── Extract the shard key from the request.
  # Priority: JSON body source_id → query param → header X-Entity-Id
  def extract_shard_key
    @shard_key = (
      request_body_json["source_id"] ||
      params[:source_id]             ||
      request.headers["X-Entity-Id"]
    ).to_s

    if @shard_key.blank?
      render json: { error: "Missing shard key (source_id)" }, status: :bad_request
    end
  end

  # ── Simple HMAC signature check (adapt per provider).
  # Stripe uses X-Stripe-Signature, GitHub uses X-Hub-Signature-256, etc.
  def verify_signature
    secret    = ENV.fetch("WEBHOOK_SECRET_#{params[:source].to_s.upcase}", nil)
    return true if secret.nil?   # no secret configured → skip

    signature = request.headers["X-Webhook-Signature"]
    expected  = OpenSSL::HMAC.hexdigest("SHA256", secret, request.raw_post)

    unless ActiveSupport::SecurityUtils.secure_compare(signature.to_s, expected)
      render json: { error: "Invalid signature" }, status: :unauthorized
    end
  end

  def webhook_params
    params.require(:webhook).permit(:event_type, data: {})
  rescue ActionController::ParameterMissing
    # Allow flat JSON body without :webhook namespace
    params.permit(:event_type, data: {})
  end

  def request_body_json
    @request_body_json ||= begin
      JSON.parse(request.raw_post)
    rescue JSON::ParserError, TypeError
      {}
    end
  end

  def serialize_event(event)
    {
      id:           event.id,
      source_id:    event.source_id,
      source_type:  event.source_type,
      event_type:   event.event_type,
      status:       event.status,
      created_at:   event.created_at,
      processed_at: event.processed_at
    }
  end
end
