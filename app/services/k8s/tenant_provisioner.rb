module K8s
  class TenantProvisioner
    NAMESPACE = "tenants".freeze

    def initialize(slug)
      @slug = slug
      @client_apps = Kubeclient::Client.new(
        "#{ENV['K8S_API_URL']}/apis/apps",
        "v1",
        auth_options: { bearer_token: File.read("/var/run/secrets/kubernetes.io/serviceaccount/token") },
        ssl_options:  { ca_file: "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt" }
      )
      @client_cnpg = Kubeclient::Client.new(
        "#{ENV['K8S_API_URL']}/apis/postgresql.cnpg.io",
        "v1",
        auth_options: { bearer_token: File.read("/var/run/secrets/kubernetes.io/serviceaccount/token") },
        ssl_options:  { ca_file: "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt" }
      )
    end

    def provision!
      apply_cnpg_cluster
      TenantRegistry.find_by!(slug: @slug).update!(
        k8s_resource: cluster_name
      )
    end

    def wait_until_ready!(timeout: 300)
      deadline = Time.now + timeout
      loop do
        cluster = @client_cnpg.get_cluster(cluster_name, NAMESPACE)
        ready   = cluster.dig(:status, :readyInstances).to_i
        return true if ready >= 1
        raise "Timeout waiting for tenant #{@slug}" if Time.now > deadline
        sleep 5
      end
    end

    def deprovision!
      @client_cnpg.delete_cluster(cluster_name, NAMESPACE)
      TenantRegistry.find_by!(slug: @slug).update!(status: "destroying")
    end

    private

    def cluster_name
      "postgres-#{@slug}"
    end

    def apply_cnpg_cluster
      manifest = cnpg_cluster_manifest
      begin
        @client_cnpg.get_cluster(cluster_name, NAMESPACE)
        # already exists — no-op
      rescue Kubeclient::ResourceNotFoundError
        @client_cnpg.create_cluster(manifest)
      end
    end

    def cnpg_cluster_manifest
      Kubeclient::Resource.new({
        apiVersion: "postgresql.cnpg.io/v1",
        kind:       "Cluster",
        metadata: {
          name:      cluster_name,
          namespace: NAMESPACE,
          labels: {
            "app.kubernetes.io/managed-by" => "shard-orchestrator",
            "tenant-slug"                  => @slug
          }
        },
        spec: {
          instances: 1,   # scale to 2 for HA tenants
          storage: {
            size: "10Gi"
          },
          bootstrap: {
            initdb: {
              database: "tenant_#{@slug.gsub('-', '_')}",
              owner:    ENV["TENANT_DB_USER"]
            }
          },
          superuserSecret: {
            name: "pg-superuser-secret"   # pre-existing k8s Secret
          }
        }
      })
    end
  end
end
