class CreateTenantService
  def initialize(slug)
    @slug = slug.downcase.strip
  end

  def call
    registry = TenantRegistry.create!(
      slug:    @slug,
      db_name: "shard_orchestrator_development_#{@slug.gsub('-', '_')}",
      db_host: "127.0.0.1",
      db_port: 5432,
      status:  "provisioning"
    )

    # In development: skip k8s, provision the DB directly and synchronously
    if Rails.env.development?
      provision_local!(registry)
    else
      TenantProvisioningJob.perform_later(@slug)
    end

    registry
  rescue ActiveRecord::RecordInvalid => e
    { error: e.message }
  end

  private
def provision_local!(registry)
  config = ShardRegistry.build_config_for_env(registry)
  ActiveRecord::Tasks::DatabaseTasks.create(config)

  ShardRegistry.register(registry)

  ApplicationRecord.with_tenant(registry.slug) do
    ActiveRecord::MigrationContext.new(
      Rails.root.join("db/migrate").to_s
    ).migrate
  end

  registry.update!(status: "ready")
end
end
