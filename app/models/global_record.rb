Fetching https://github.com/basecamp/activerecord-tenanted.git
# Base class for non-tenanted models (tenant registry, billing, users)
class GlobalRecord < ActiveRecord::Base
  self.abstract_class = true
  connects_to database: { writing: :global, reading: :global }
end
