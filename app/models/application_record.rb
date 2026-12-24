class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Lets TenantDatabase switch this class (and so every app model) to the
  # current tenant's database without switching the shared Solid Queue /
  # Solid Cache / Solid Cable databases. The connection pools themselves stay
  # ActiveRecord::Base's.
  self.connection_class = true
end
