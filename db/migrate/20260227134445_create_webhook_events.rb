class CreateWebhookEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_events, id: :uuid do |t|
      t.string   :source_id,    null: false
      t.string   :source_type,  null: false
      t.string   :event_type,   null: false
      t.jsonb    :payload,      null: false, default: {}
      t.string   :status,       null: false, default: "pending"
      t.string   :shard_key                         # for observability
      t.datetime :processed_at

      t.timestamps
    end

    # Index for the most common query: "all events for entity X from source Y"
    add_index :webhook_events, %i[source_id source_type], name: "idx_webhook_source"
    add_index :webhook_events, :status
    add_index :webhook_events, :created_at

    # GIN index for searching inside the JSONB payload
    add_index :webhook_events, :payload, using: :gin, name: "idx_webhook_payload_gin"
  end
end
