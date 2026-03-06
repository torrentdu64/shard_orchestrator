Fetching https://github.com/basecamp/activerecord-tenanted.git
class CreateTenantRegistries < ActiveRecord::Migration[8.1]
  def change
    create_table :tenant_registries do |t|
      t.string  :slug,         null: false, index: { unique: true }
      t.string  :db_host
      t.integer :db_port,      default: 5432
      t.string  :db_name
      t.string  :status,       null: false, default: "provisioning"
      t.string  :k8s_resource
      t.timestamps
    end
  end
end
