# app/controllers/webhooks_controller.rb

class WebhooksController < ApplicationController
  before_action :extract_shard_key

  # POST /webhooks/:source
  def receive
    event = with_current_tenant do
      WebhookEvent.create!(
        source_id:   @shard_key,
        source_type: params[:source],
        event_type:  request_body_json["type"] || request_body_json["event_type"],
        payload:     request_body_json["data"] || request_body_json,
        status:      :pending,
        shard_key:   @shard_key
      )
    end

    render json: {
      status:   "accepted",
      event_id: event.id,
      tenant:   current_tenant,
      shard:    @shard_key
    }, status: :accepted

  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.message }, status: :unprocessable_entity
  rescue StandardError => e
    Rails.logger.error("[WebhooksController] #{e.class}: #{e.message}")
    render json: { error: "internal_error" }, status: :internal_server_error
  end

  # GET /webhooks/:source/events
  def events
    events = with_current_tenant do
      scope = WebhookEvent
                .where(source_type: params[:source])
                .order(created_at: :desc)
                .limit(params.fetch(:limit, 50).to_i.clamp(1, 500))

      scope = scope.where(source_id: @shard_key) if @shard_key.present?
      scope = scope.where(status: params[:status]) if params[:status].present?
      scope.to_a
    end

    render json: {
      tenant: current_tenant,
      count:  events.size,
      events: events.map { |e| serialize_event(e) }
    }
  end

  # GET /webhooks/admin/stats
  def stats
    results = TenantRegistry.ready.map do |tenant|
      ApplicationRecord.with_tenant(tenant.slug) do
        {
          tenant:    tenant.slug,
          total:     WebhookEvent.count,
          pending:   WebhookEvent.pending.count,
          processed: WebhookEvent.processed.count,
          failed:    WebhookEvent.failed.count
        }
      end
    end

    render json: {
      tenants:     results,
      grand_total: results.sum { |r| r[:total] }
    }
  end

  # POST /webhooks/admin/reprocess_failed
  def reprocess_failed
    reprocessed = 0

    TenantRegistry.ready.each do |tenant|
      ApplicationRecord.with_tenant(tenant.slug) do
        WebhookEvent.failed.find_each do |event|
          event.update!(status: :pending)
          reprocessed += 1
        end
      end
    end

    render json: { reprocessed: reprocessed }
  end

  private

  def extract_shard_key
    @shard_key = (
      request_body_json["source_id"] ||
      params[:source_id]             ||
      request.headers["X-Entity-Id"]
    ).to_s
    # shard_key is optional for listing events — only required for receive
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
      payload:      event.payload,
      created_at:   event.created_at,
      processed_at: event.processed_at
    }
  end
end
