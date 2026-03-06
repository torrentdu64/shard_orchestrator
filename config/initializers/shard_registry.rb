# config/initializers/shard_registry.rb
Rails.application.config.after_initialize do
  next unless GlobalRecord.connection.table_exists?(:tenant_registries)

  TenantRegistry.ready.find_each do |tenant|
    ShardRegistry.register(tenant)
  rescue => e
    Rails.logger.error "[ShardRegistry] failed to register #{tenant.slug}: #{e.message}"
  end
end
