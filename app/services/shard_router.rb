# app/services/shard_router.rb
#
# ShardRouter: Determines which PostgreSQL shard to use for a given request.
#
# Strategy: Consistent hashing on a "shard_key" so the same entity
# always lands on the same shard — critical for webhooks / event streams.
#
# Shards: :default | :shard_1 | :shard_2
#
# Usage:
#   ShardRouter.resolve("customer_abc123")  # => :shard_1
#   ShardRouter.resolve(42)                 # => :default
#
class ShardRouter
  SHARDS = %i[default shard_1 shard_2].freeze

  # Resolve which shard owns this key.
  # key can be any scalar: string, integer, UUID.
  def self.resolve(key)
    return SHARDS.first if key.nil?

    # Zlib::crc32 gives a stable, fast 32-bit hash for any string.
    index = Zlib.crc32(key.to_s) % SHARDS.size
    SHARDS[index]
  end

  # Convenience: wrap a block inside the correct shard connection.
  def self.with_shard(key, &block)
    shard = resolve(key)
    ActiveRecord::Base.connected_to(shard: shard, role: :writing, &block)
  end

  # Return all shards — useful for fan-out reads (search across all shards).
  def self.all_shards
    SHARDS
  end

  # Return shard index + name for debugging / observability.
  def self.info(key)
    shard = resolve(key)
    { shard: shard, key: key, index: SHARDS.index(shard) }
  end
end
