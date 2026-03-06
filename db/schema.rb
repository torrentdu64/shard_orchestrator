# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_03_06_170900) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "tenant_registries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "db_host"
    t.string "db_name"
    t.integer "db_port", default: 5432
    t.string "k8s_resource"
    t.string "slug", null: false
    t.string "status", default: "provisioning", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_tenant_registries_on_slug", unique: true
  end

  create_table "webhook_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "event_type", null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "processed_at"
    t.string "shard_key"
    t.string "source_id", null: false
    t.string "source_type", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_webhook_events_on_created_at"
    t.index ["payload"], name: "idx_webhook_payload_gin", using: :gin
    t.index ["source_id", "source_type"], name: "idx_webhook_source"
    t.index ["status"], name: "index_webhook_events_on_status"
  end
end
