
# Represents an inbound webhook payload (Stripe, GitHub, Shopify, etc.)
# Each event is routed to a shard based on `source_id` (the external entity).
#
# Table columns:
#   id          uuid primary key
#   source_id   string   – e.g. "cus_xyz" (Stripe customer)
#   source_type string   – e.g. "stripe", "github", "shopify"
#   event_type  string   – e.g. "payment.succeeded"
#   payload     jsonb    – raw webhook body
#   status      string   – pending | processed | failed
#   shard_key   string   – echoes the routing key (for debugging)
#   processed_at datetime
#   created_at  datetime
#   updated_at  datetime
#
class WebhookEvent < ApplicationRecord
  validates :source_id,   presence: true
  validates :source_type, presence: true
  validates :event_type,  presence: true
  validates :payload,     presence: true

  enum :status, { pending: "pending", processed: "processed", failed: "failed" }

  scope :recent, -> { order(created_at: :desc).limit(100) }
  scope :by_source, ->(src) { where(source_type: src) }
end
