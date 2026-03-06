class TenantProvisioningJob < ApplicationJob
  queue_as :infrastructure

  def perform(slug)
    # This runs OUTSIDE tenant context — intentional
    K8s::TenantProvisioner.new(slug).provision!

    # Poll until Postgres pod is ready (up to 5 minutes)
    K8s::TenantProvisioner.new(slug).wait_until_ready!(timeout: 300)

    # Update registry with the resolved service DNS
    service_host = "postgres-#{slug}.tenants.svc.cluster.local"
    TenantRegistry.find_by!(slug: slug).update!(
      db_host: service_host,
      status:  "ready"
    )

    # Run migrations on the new tenant database
    ApplicationRecord.with_tenant(slug) do
      ActiveRecord::MigrationContext.new(
        Rails.root.join("db/migrate/tenant").to_s,
        ActiveRecord::SchemaMigration
      ).migrate
    end
  rescue => e
    TenantRegistry.find_by(slug: slug)&.update!(status: "error")
    raise  # re-raise so the job can retry
  end
end
