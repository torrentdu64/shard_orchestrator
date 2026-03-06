Fetching https://github.com/basecamp/activerecord-tenanted.git
class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class
  tenanted
  # All models share the same 3-shard topology.
  # connects_to shards: {
  #  default:  { writing: :primary,         reading: :primary },
  #  shard_1:  { writing: :primary_shard_1, reading: :primary_shard_1 },
  #  shard_2:  { writing: :primary_shard_2, reading: :primary_shard_2 }
  # }
end
