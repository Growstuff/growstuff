# frozen_string_literal: true

# Temporary compatibility stub for legacy jobs. There is no animal table in
# the current schema. Use an existing table only for Active Record's metadata,
# never return its rows, and prohibit writes until the legacy links are migrated.
class DomesticatedAnimal < ApplicationRecord
  self.table_name = 'jobs'

  default_scope { none }

  def readonly?
    true
  end
end
