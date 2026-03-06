Fetching https://github.com/basecamp/activerecord-tenanted.git
class TenantRegistry < GlobalRecord
  # Columns:
  #   slug:         string  (e.g. "acme-corp")  — used as the tenant ID
  #   db_host:      string  (k8s service DNS, e.g. "postgres-acme-corp.tenants.svc.cluster.local")
  #   db_port:      integer (default 5432)
  #   db_name:      string
  #   status:       string  ("provisioning" | "ready" | "error" | "destroying")
  #   k8s_resource: string  (name of the CloudNativePG Cluster resource)
  #   created_at:   datetime
  #   updated_at:   datetime

  validates :slug, presence: true, uniqueness: true,
                   format: { with: /\A[a-z0-9\-]+\z/, message: "only lowercase letters, numbers, hyphens" }

  scope :ready, -> { where(status: "ready") }
end
