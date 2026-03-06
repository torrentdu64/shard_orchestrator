# app/models/application_record.rb
class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  connects_to shards: {
    default: { writing: :primary, reading: :primary }
  }

  def self.with_tenant(slug, &block)
    raise ArgumentError, "slug cannot be blank" if slug.blank?
    ActiveRecord::Base.connected_to(shard: slug.to_sym, role: :writing, &block)
  end

  def self.current_tenant
    ActiveRecord::Base.current_shard == :default ? nil : ActiveRecord::Base.current_shard.to_s
  end

  def self.with_each_tenant(&block)
    TenantRegistry.ready.each do |tenant|
      with_tenant(tenant.slug, &block)
    end
  end
end
