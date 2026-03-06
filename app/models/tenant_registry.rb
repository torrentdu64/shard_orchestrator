class TenantRegistry < GlobalRecord
  validates :slug, presence: true,
                   uniqueness: true,
                   format: {
                     with: /\A[a-z0-9\-]+\z/,
                     message: "only lowercase letters, numbers, and hyphens"
                   }

  validates :status, inclusion: { in: %w[provisioning ready error destroying] }

  scope :ready, -> { where(status: "ready") }

  after_commit :register_shard,   on: :update, if: -> { status == "ready" }
  after_commit :deregister_shard, on: :destroy

  private

  def register_shard
    ShardRegistry.register(self)
  end

  def deregister_shard
    ShardRegistry.deregister(slug)
  end
end
