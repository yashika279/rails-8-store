# Rich text and uploaded files live in each tenant's database too, so they
# switch along with ApplicationRecord (see TenantDatabase).
ActiveSupport.on_load(:active_storage_record) { self.connection_class = true }
ActiveSupport.on_load(:action_text_record) { self.connection_class = true }
