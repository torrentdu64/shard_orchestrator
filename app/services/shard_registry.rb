# app/services/shard_registry.rb
module ShardRegistry
  MUTEX = Mutex.new

  def self.register(tenant)
    MUTEX.synchronize do
      config = build_config_for_env(tenant)

      db_config = ActiveRecord::DatabaseConfigurations::HashConfig.new(
        Rails.env,
        tenant.slug,
        config
      )

      # Must use "ActiveRecord::Base" as owner_name — that's what the pool manager keys on
      ApplicationRecord.connection_handler.establish_connection(
        db_config,
        owner_name: "ActiveRecord::Base",
        role:       :writing,
        shard:      tenant.slug.to_sym
      )

      Rails.logger.info "[ShardRegistry] registered shard=#{tenant.slug}"
    end
  end

  def self.deregister(slug)
    MUTEX.synchronize do
      ApplicationRecord.connection_handler.remove_connection_pool(
        "ActiveRecord::Base",
        role:  :writing,
        shard: slug.to_sym
      )
      Rails.logger.info "[ShardRegistry] deregistered shard=#{slug}"
    end
  end

  def self.build_config_for_env(tenant)
    if Rails.env.production?
      {
        adapter:  "postgresql",
        host:     tenant.db_host,
        port:     tenant.db_port || 5432,
        database: tenant.db_name,
        username: ENV.fetch("TENANT_DB_USER"),
        password: ENV.fetch("TENANT_DB_PASSWORD"),
        pool:     ENV.fetch("RAILS_MAX_THREADS") { 5 }.to_i
      }
    else
      {
        adapter:  "postgresql",
        host:     "127.0.0.1",
        port:     5432,
        username: "postgres",
        database: "shard_orchestrator_#{Rails.env}_#{tenant.slug.gsub('-', '_')}",
        pool:     ENV.fetch("RAILS_MAX_THREADS") { 5 }.to_i
      }
    end
  end
end
